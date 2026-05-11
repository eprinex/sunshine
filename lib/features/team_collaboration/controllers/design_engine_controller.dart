import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_element.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_data_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/team_collaboration/providers/firebase_data_provider.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/undo_history_controller.dart';

/// Design Engine State
class DesignEngineState {
  final DrawingModel? currentDrawing;
  final DrawingTool selectedTool;
  final DrawingStyle currentStyle;
  final String? selectedLayerId;
  final List<DrawingElement> selectedElements;
  final Map<String, DrawingElement> elements;
  final CameraSettings cameraSettings;
  final bool isCanvasFrozen;
  final String? frozenBy;
  final bool isLoading;
  final String? error;
  final DateTime? lastUpdated;

  const DesignEngineState({
    this.currentDrawing,
    this.selectedTool = DrawingTool.select,
    this.currentStyle = const DrawingStyle(),
    this.selectedLayerId,
    this.selectedElements = const [],
    this.elements = const {},
    this.cameraSettings = const CameraSettings(),
    this.isCanvasFrozen = false,
    this.frozenBy,
    this.isLoading = false,
    this.error,
    this.lastUpdated,
  });

  DesignEngineState copyWith({
    DrawingModel? currentDrawing,
    DrawingTool? selectedTool,
    DrawingStyle? currentStyle,
    String? selectedLayerId,
    List<DrawingElement>? selectedElements,
    Map<String, DrawingElement>? elements,
    CameraSettings? cameraSettings,
    bool? isCanvasFrozen,
    String? frozenBy,
    bool? isLoading,
    String? error,
    DateTime? lastUpdated,
  }) {
    return DesignEngineState(
      currentDrawing: currentDrawing ?? this.currentDrawing,
      selectedTool: selectedTool ?? this.selectedTool,
      currentStyle: currentStyle ?? this.currentStyle,
      selectedLayerId: selectedLayerId ?? this.selectedLayerId,
      selectedElements: selectedElements ?? this.selectedElements,
      elements: elements ?? this.elements,
      cameraSettings: cameraSettings ?? this.cameraSettings,
      isCanvasFrozen: isCanvasFrozen ?? this.isCanvasFrozen,
      frozenBy: frozenBy ?? this.frozenBy,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  // Helper getters
  bool get hasSelection => selectedElements.isNotEmpty;
  bool get canEdit => !isCanvasFrozen && currentDrawing != null;
  bool get canUndo => false; // UndoHistoryController manages this
  bool get canRedo => false; // UndoHistoryController manages this
  Layer? get currentLayer => currentDrawing?.layers
      .where((layer) => layer.id == selectedLayerId)
      .firstOrNull;
  List<Layer> get layers => currentDrawing?.layers.toList() ?? [];
  List<DrawingElement> get visibleElements => elements.values
      .where((element) => element.visible)
      .toList();
}

/// Design Engine Controller
class DesignEngineController extends Notifier<DesignEngineState> {
  late final FirebaseRealtimeService _realtimeService;
  late final FirebaseDataService _dataService;
  late final FirebaseAuth _auth;
  final Uuid _uuid = const Uuid();

  // Stream subscriptions
  StreamSubscription<DrawingChange>? _changesSubscription;
  Timer? _autoSaveTimer;

  @override
  DesignEngineState build() {
    _realtimeService = ref.watch(firebaseRealtimeServiceProvider);
    _dataService = ref.watch(firebaseDataServiceProvider);
    _auth = FirebaseAuth.instance;
    _setupAutoSave();
    ref.onDispose(() {
      _changesSubscription?.cancel();
      _autoSaveTimer?.cancel();
    });
    return const DesignEngineState();
  }

  // ─── DRAWING MANAGEMENT ────────────────────────────────────────────────────

  /// Çizimi yükler — yoksa otomatik oluşturur (create-or-load)
  Future<void> loadDrawing(String projectId) async {
    try {
      state = state.copyWith(isLoading: true, error: null);

      final user = _auth.currentUser;
      final firestore = _dataService.firestore;

      // 1. Bu projeye ait mevcut çizimi ara
      final existingQuery = await firestore
          .collection('drawings')
          .where('projectId', isEqualTo: projectId)
          .limit(1)
          .get();

      late String drawingId;
      late DrawingModel drawing;

      if (existingQuery.docs.isNotEmpty) {
        // Mevcut çizimi kullan
        final doc = existingQuery.docs.first;
        drawingId = doc.id;
        drawing = DrawingModel.fromFirestore(doc);
      } else {
        // Çizim yok — otomatik oluştur
        final now = DateTime.now();
        final newId = _uuid.v4();
        final defaultLayer = Layer(
          id: _uuid.v4(),
          name: 'Katman 1',
          visible: true,
          locked: false,
        );

        final newDrawing = DrawingModel(
          id: newId,
          projectId: projectId,
          name: 'Proje Çizimi',
          createdBy: user?.uid ?? 'unknown',
          type: DrawingType.twoDimensional,
          elements: const {},
          layers: [defaultLayer],
          createdAt: now,
          lastModified: now,
          lastModifiedBy: user?.uid ?? 'unknown',
          version: 1,
        );

        await firestore
            .collection('drawings')
            .doc(newId)
            .set(newDrawing.toFirestore());

        drawingId = newId;
        drawing = newDrawing;
      }

      // 2. Elementleri yükle
      final elementsQuery = await firestore
          .collection('drawings')
          .doc(drawingId)
          .collection('elements')
          .get();

      final elements = <String, DrawingElement>{};
      for (final doc in elementsQuery.docs) {
        final element = DrawingElement.fromMap({
          'id': doc.id,
          ...doc.data(),
        });
        elements[element.id] = element;
      }

      // 3. Gerçek zamanlı değişiklikleri dinle
      await _startListeningToChanges(drawingId);

      state = state.copyWith(
        currentDrawing: drawing,
        elements: elements,
        isCanvasFrozen: drawing.isFrozen,
        frozenBy: drawing.frozenBy,
        selectedLayerId: drawing.layers.isNotEmpty ? drawing.layers.first.id : null,
        cameraSettings: drawing.cameraSettings ?? const CameraSettings(),
        isLoading: false,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Çizim yükleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Gerçek zamanlı değişiklikleri dinlemeye başlar
  Future<void> _startListeningToChanges(String drawingId) async {
    _changesSubscription?.cancel();
    
    _changesSubscription = _realtimeService
        .watchDrawingChanges(drawingId)
        .listen(
          (change) => _handleIncomingChanges(change),
          onError: (error) {
            state = state.copyWith(
              error: 'Gerçek zamanlı değişiklik hatası: ${error.toString()}',
              lastUpdated: DateTime.now(),
            );
          },
        );
  }

  /// Gelen değişiklikleri işler
  void _handleIncomingChanges(DrawingChange change) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final updatedElements = Map<String, DrawingElement>.from(state.elements);
    bool hasChanges = false;

    // Kendi değişikliklerini atla
    if (change.userId == currentUser.uid) return;


    switch (change.type) {
      case ChangeType.add:
        final element = DrawingElement.fromMap(change.data);
        updatedElements[element.id] = element;
        hasChanges = true;
        break;

      case ChangeType.update:
        final elementId = change.data['id'] as String?;
        if (elementId != null && updatedElements.containsKey(elementId)) {
          final existingElement = updatedElements[elementId]!;
          final updatedElement = DrawingElement.fromMap({
            ...existingElement.toMap(),
            ...change.data,
          });
          updatedElements[elementId] = updatedElement;
          hasChanges = true;
        }
        break;

      case ChangeType.delete:
        final elementId = change.data['id'] as String?;
        if (elementId != null && updatedElements.containsKey(elementId)) {
          updatedElements.remove(elementId);
          hasChanges = true;
        }
        break;

      case ChangeType.freeze:
        state = state.copyWith(
          isCanvasFrozen: true,
          frozenBy: change.userId,
          lastUpdated: DateTime.now(),
        );
        break;

      case ChangeType.unfreeze:
        state = state.copyWith(
          isCanvasFrozen: false,
          frozenBy: null,
          lastUpdated: DateTime.now(),
        );
        break;
    }

    if (hasChanges) {
      state = state.copyWith(
        elements: updatedElements,
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── CANVAS CONTROL ────────────────────────────────────────────────────────

  /// Canvas'ı dondurur (sadece Team_Captain)
  Future<void> freezeCanvas() async {
    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      // Team_Captain kontrolü yapılacak (team service'den)
      
      final change = DrawingChange(
        id: _uuid.v4(),
        drawingId: state.currentDrawing!.id,
        userId: user.uid,
        type: ChangeType.freeze,
        data: {'timestamp': DateTime.now().millisecondsSinceEpoch},
        timestamp: DateTime.now(),
      );

      await _realtimeService.broadcastDrawingChange(change);
      ref.read(undoHistoryControllerProvider.notifier).saveChange(change);

      // Firestore'da da güncelle
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .update({
        'isFrozen': true,
        'frozenBy': user.uid,
        'frozenAt': DateTime.now(),
      });

      state = state.copyWith(
        isCanvasFrozen: true,
        frozenBy: user.uid,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Canvas dondurma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Canvas dondurmayı kaldırır (sadece Team_Captain)
  Future<void> unfreezeCanvas() async {
    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      final change = DrawingChange(
        id: _uuid.v4(),
        drawingId: state.currentDrawing!.id,
        userId: user.uid,
        type: ChangeType.unfreeze,
        data: {'timestamp': DateTime.now().millisecondsSinceEpoch},
        timestamp: DateTime.now(),
      );

      await _realtimeService.broadcastDrawingChange(change);
      ref.read(undoHistoryControllerProvider.notifier).saveChange(change);

      // Firestore'da da güncelle
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .update({
        'isFrozen': false,
        'frozenBy': null,
        'frozenAt': null,
      });

      state = state.copyWith(
        isCanvasFrozen: false,
        frozenBy: null,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Canvas dondurmayı kaldırma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── DRAWING TOOLS ─────────────────────────────────────────────────────────

  /// Çizim aracını değiştirir
  void selectTool(DrawingTool tool) {
    state = state.copyWith(
      selectedTool: tool,
      selectedElements: [], // Araç değiştiğinde seçimi temizle
      lastUpdated: DateTime.now(),
    );
  }

  /// Çizim stilini günceller
  void updateDrawingStyle(DrawingStyle style) {
    state = state.copyWith(
      currentStyle: style,
      lastUpdated: DateTime.now(),
    );
  }

  /// Çizim stilini günceller (alias for updateDrawingStyle)
  void updateStyle(DrawingStyle style) => updateDrawingStyle(style);

  /// Katman seçer
  void selectLayer(String layerId) {
    state = state.copyWith(
      selectedLayerId: layerId,
      selectedElements: [],
      lastUpdated: DateTime.now(),
    );
  }

  /// Yeni katman ekler
  void addLayer(String name) {
    if (state.currentDrawing == null) return;
    final newLayer = Layer(
      id: const Uuid().v4(),
      name: name,
      visible: true,
      locked: false,
    );
    final updatedLayers = List<Layer>.from(state.currentDrawing!.layers)..add(newLayer);
    state = state.copyWith(
      currentDrawing: state.currentDrawing!.copyWith(layers: updatedLayers),
      selectedLayerId: newLayer.id,
      lastUpdated: DateTime.now(),
    );
  }

  /// Katman görünürlüğünü değiştirir
  void toggleLayerVisibility(String layerId, bool visible) {
    if (state.currentDrawing == null) return;
    final updatedLayers = state.currentDrawing!.layers.map((l) {
      return l.id == layerId
          ? Layer(id: l.id, name: l.name, visible: visible, locked: l.locked)
          : l;
    }).toList();
    state = state.copyWith(
      currentDrawing: state.currentDrawing!.copyWith(layers: updatedLayers),
      lastUpdated: DateTime.now(),
    );
  }

  // ─── ELEMENT OPERATIONS ────────────────────────────────────────────────────

  /// Yeni element ekler
  Future<void> addElement(DrawingElement element) async {
    if (!state.canEdit) return;

    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      // Yerel state'i güncelle
      final updatedElements = Map<String, DrawingElement>.from(state.elements);
      updatedElements[element.id] = element;

      state = state.copyWith(
        elements: updatedElements,
        lastUpdated: DateTime.now(),
      );

      // Gerçek zamanlı değişikliği yayınla
      final change = DrawingChange(
        id: _uuid.v4(),
        drawingId: state.currentDrawing!.id,
        userId: user.uid,
        type: ChangeType.add,
        data: element.toMap(),
        timestamp: DateTime.now(),
      );

      await _realtimeService.broadcastDrawingChange(change);
      ref.read(undoHistoryControllerProvider.notifier).saveChange(change);

      // Firestore'a kaydet (async)
      _saveElementToFirestore(element);

    } catch (e) {
      state = state.copyWith(
        error: 'Element ekleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Element günceller
  Future<void> updateElement(String elementId, Map<String, dynamic> updates) async {
    if (!state.canEdit || !state.elements.containsKey(elementId)) return;

    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      final existingElement = state.elements[elementId]!;
      final updatedElement = DrawingElement.fromMap({
        ...existingElement.toMap(),
        ...updates,
      });

      // Yerel state'i güncelle
      final updatedElements = Map<String, DrawingElement>.from(state.elements);
      updatedElements[elementId] = updatedElement;

      state = state.copyWith(
        elements: updatedElements,
        lastUpdated: DateTime.now(),
      );

      // Gerçek zamanlı değişikliği yayınla
      final change = DrawingChange(
        id: _uuid.v4(),
        drawingId: state.currentDrawing!.id,
        userId: user.uid,
        type: ChangeType.update,
        data: {'id': elementId, ...updates},
        timestamp: DateTime.now(),
      );

      await _realtimeService.broadcastDrawingChange(change);
      ref.read(undoHistoryControllerProvider.notifier).saveChange(change);

      // Firestore'a kaydet (async)
      _saveElementToFirestore(updatedElement);

    } catch (e) {
      state = state.copyWith(
        error: 'Element güncelleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Element siler
  Future<void> deleteElement(String elementId) async {
    if (!state.canEdit || !state.elements.containsKey(elementId)) return;

    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      // Yerel state'i güncelle
      final updatedElements = Map<String, DrawingElement>.from(state.elements);
      updatedElements.remove(elementId);

      // Seçimden de kaldır
      final updatedSelection = state.selectedElements
          .where((element) => element.id != elementId)
          .toList();

      state = state.copyWith(
        elements: updatedElements,
        selectedElements: updatedSelection,
        lastUpdated: DateTime.now(),
      );

      // Gerçek zamanlı değişikliği yayınla
      final change = DrawingChange(
        id: _uuid.v4(),
        drawingId: state.currentDrawing!.id,
        userId: user.uid,
        type: ChangeType.delete,
        data: {'id': elementId},
        timestamp: DateTime.now(),
      );

      await _realtimeService.broadcastDrawingChange(change);
      ref.read(undoHistoryControllerProvider.notifier).saveChange(change);

      // Firestore'dan sil (async)
      _deleteElementFromFirestore(elementId);

    } catch (e) {
      state = state.copyWith(
        error: 'Element silme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── SELECTION MANAGEMENT ──────────────────────────────────────────────────

  /// Element seçer
  void selectElement(String elementId) {
    final element = state.elements[elementId];
    if (element == null) return;

    state = state.copyWith(
      selectedElements: [element],
      lastUpdated: DateTime.now(),
    );
  }

  /// Çoklu element seçimi
  void selectElements(List<String> elementIds) {
    final selectedElements = elementIds
        .map((id) => state.elements[id])
        .where((element) => element != null)
        .cast<DrawingElement>()
        .toList();

    state = state.copyWith(
      selectedElements: selectedElements,
      lastUpdated: DateTime.now(),
    );
  }

  /// Seçimi temizler
  void clearSelection() {
    state = state.copyWith(
      selectedElements: [],
      lastUpdated: DateTime.now(),
    );
  }

  // ─── CAMERA CONTROLS ───────────────────────────────────────────────────────

  /// Kamera pozisyonunu günceller
  void updateCameraSettings(CameraSettings settings) {
    state = state.copyWith(
      cameraSettings: settings,
      lastUpdated: DateTime.now(),
    );
  }

  /// Zoom yapar
  void zoom(double factor, Offset center) {
    final newZoom = (state.cameraSettings.zoom * factor).clamp(0.1, 10.0);
    final newSettings = CameraSettings(
      x: state.cameraSettings.x,
      y: state.cameraSettings.y,
      z: state.cameraSettings.z,
      rotationX: state.cameraSettings.rotationX,
      rotationY: state.cameraSettings.rotationY,
      rotationZ: state.cameraSettings.rotationZ,
      zoom: newZoom,
    );

    updateCameraSettings(newSettings);
  }

  /// Pan yapar
  void pan(Offset delta) {
    final newSettings = CameraSettings(
      x: state.cameraSettings.x + delta.dx,
      y: state.cameraSettings.y + delta.dy,
      z: state.cameraSettings.z,
      rotationX: state.cameraSettings.rotationX,
      rotationY: state.cameraSettings.rotationY,
      rotationZ: state.cameraSettings.rotationZ,
      zoom: state.cameraSettings.zoom,
    );

    updateCameraSettings(newSettings);
  }

  // ─── PERSISTENCE ───────────────────────────────────────────────────────────

  /// Otomatik kaydetmeyi kurar
  void _setupAutoSave() {
    _autoSaveTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _autoSave(),
    );
  }

  /// Otomatik kaydetme
  Future<void> _autoSave() async {
    if (state.currentDrawing == null) return;

    try {
      // Kamera ayarlarını kaydet
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .update({
        'cameraSettings': state.cameraSettings.toMap(),
        'lastModified': DateTime.now(),
      });

    } catch (e) {
      print('Otomatik kaydetme hatası: $e');
    }
  }

  /// Element'i Firestore'a kaydeder
  Future<void> _saveElementToFirestore(DrawingElement element) async {
    try {
      if (state.currentDrawing == null) return;

      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .collection('elements')
          .doc(element.id)
          .set(element.toMap());

    } catch (e) {
      print('Element Firestore kaydetme hatası: $e');
    }
  }

  /// Element'i Firestore'dan siler
  Future<void> _deleteElementFromFirestore(String elementId) async {
    try {
      if (state.currentDrawing == null) return;

      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .collection('elements')
          .doc(elementId)
          .delete();

    } catch (e) {
      print('Element Firestore silme hatası: $e');
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'currentDrawingId': state.currentDrawing?.id,
      'selectedTool': state.selectedTool.name,
      'elementCount': state.elements.length,
      'selectedElementCount': state.selectedElements.length,
      'isCanvasFrozen': state.isCanvasFrozen,
      'frozenBy': state.frozenBy,
      'cameraZoom': state.cameraSettings.zoom,
      'isLoading': state.isLoading,
      'error': state.error,
      'lastUpdated': state.lastUpdated?.toIso8601String(),
    };
  }
}

// Providers
final designEngineControllerProvider = 
    NotifierProvider<DesignEngineController, DesignEngineState>(DesignEngineController.new);

// Helper providers
final currentDrawingProvider = Provider<DrawingModel?>((ref) {
  return ref.watch(designEngineControllerProvider).currentDrawing;
});

final selectedToolProvider = Provider<DrawingTool>((ref) {
  return ref.watch(designEngineControllerProvider).selectedTool;
});

final canEditProvider = Provider<bool>((ref) {
  return ref.watch(designEngineControllerProvider).canEdit;
});

final selectedElementsProvider = Provider<List<DrawingElement>>((ref) {
  return ref.watch(designEngineControllerProvider).selectedElements;
});

final visibleElementsProvider = Provider<List<DrawingElement>>((ref) {
  return ref.watch(designEngineControllerProvider).visibleElements;
});

final cameraSettingsProvider = Provider<CameraSettings>((ref) {
  return ref.watch(designEngineControllerProvider).cameraSettings;
});