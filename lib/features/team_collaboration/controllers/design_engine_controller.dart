import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_element.dart';

import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_data_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/providers/firebase_data_provider.dart';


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
  final bool isSaving;
  final bool hasUnsavedChanges;
  final String? error;
  final String? successMessage;
  final DateTime? lastUpdated;
  final DateTime? lastSavedAt;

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
    this.isSaving = false,
    this.hasUnsavedChanges = false,
    this.error,
    this.successMessage,
    this.lastUpdated,
    this.lastSavedAt,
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
    bool? isSaving,
    bool? hasUnsavedChanges,
    String? error,
    String? successMessage,
    DateTime? lastUpdated,
    DateTime? lastSavedAt,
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
      isSaving: isSaving ?? this.isSaving,
      hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
      error: error ?? this.error,
      successMessage: successMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      lastSavedAt: lastSavedAt ?? this.lastSavedAt,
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
  StreamSubscription? _elementsSubscription;

  @override
  DesignEngineState build() {
    _realtimeService = ref.watch(firebaseRealtimeServiceProvider);
    _dataService = ref.watch(firebaseDataServiceProvider);
    _auth = FirebaseAuth.instance;
    ref.onDispose(() {
      _elementsSubscription?.cancel();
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
        print('📐 Mevcut çizim yüklendi: $drawingId');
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
        print('📐 Yeni çizim oluşturuldu: $drawingId');
      }

      // 2. Elementleri yükle
      final elementsQuery = await firestore
          .collection('drawings')
          .doc(drawingId)
          .collection('elements')
          .get();

      final elements = <String, DrawingElement>{};
      for (final doc in elementsQuery.docs) {
        try {
          final element = DrawingElement.fromMap({
            'id': doc.id,
            ...doc.data(),
          });
          elements[element.id] = element;
        } catch (e) {
          print('⚠️ Element parse hatası (${doc.id}): $e');
        }
      }

      print('📐 ${elements.length} element yüklendi');

      // 3. Firestore snapshot listener kur (diğer kullanıcılardan gelen değişiklikler için)
      _startListeningToFirestoreElements(drawingId);

      state = state.copyWith(
        currentDrawing: drawing,
        elements: elements,
        isCanvasFrozen: drawing.isFrozen,
        frozenBy: drawing.frozenBy,
        selectedLayerId: drawing.layers.isNotEmpty ? drawing.layers.first.id : null,
        cameraSettings: drawing.cameraSettings ?? const CameraSettings(),
        isLoading: false,
        hasUnsavedChanges: false,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      print('❌ Çizim yükleme hatası: $e');
      state = state.copyWith(
        isLoading: false,
        error: 'Çizim yükleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Firestore'daki elements koleksiyonunu dinler (diğer kullanıcıların değişiklikleri için)
  void _startListeningToFirestoreElements(String drawingId) {
    _elementsSubscription?.cancel();

    _elementsSubscription = _dataService.firestore
        .collection('drawings')
        .doc(drawingId)
        .collection('elements')
        .snapshots()
        .listen(
          (snapshot) {
            final currentUser = _auth.currentUser;
            if (currentUser == null) return;

            final newElements = <String, DrawingElement>{};
            for (final doc in snapshot.docs) {
              try {
                final element = DrawingElement.fromMap({
                  'id': doc.id,
                  ...doc.data(),
                });
                newElements[element.id] = element;
              } catch (e) {
                print('⚠️ Element parse hatası: $e');
              }
            }

            // Sadece diğer kullanıcılardan gelen değişiklikleri uygula
            // (Kendi eklediğimiz elementler zaten local state'te var)
            final hasExternalChanges = newElements.length != state.elements.length ||
                newElements.keys.any((key) => !state.elements.containsKey(key));

            if (hasExternalChanges) {
              state = state.copyWith(
                elements: newElements,
                lastUpdated: DateTime.now(),
              );
              print('🔄 ${newElements.length} element senkronize edildi');
            }
          },
          onError: (error) {
            print('❌ Firestore elements dinleme hatası: $error');
          },
        );
  }

  // ─── CANVAS CONTROL ────────────────────────────────────────────────────────

  /// Canvas'ı dondurur (sadece Team_Captain)
  Future<void> freezeCanvas() async {
    try {
      final user = _auth.currentUser;
      if (user == null || state.currentDrawing == null) return;

      // Firestore'da güncelle
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .update({
        'isFrozen': true,
        'frozenBy': user.uid,
        'frozenAt': FieldValue.serverTimestamp(),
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
    
    // Update local state immediately
    state = state.copyWith(
      currentDrawing: state.currentDrawing!.copyWith(layers: updatedLayers),
      selectedLayerId: newLayer.id,
      hasUnsavedChanges: true,
      lastUpdated: DateTime.now(),
    );
    
    // Save to Firestore
    _saveLayersToFirestore(updatedLayers);
    
    print('✅ Yeni katman eklendi: ${newLayer.name} (${newLayer.id})');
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
    _saveLayersToFirestore(updatedLayers);
  }

  Future<void> _saveLayersToFirestore(List<Layer> layers) async {
    try {
      if (state.currentDrawing == null) return;
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .update({
        'layers': layers.map((l) => l.toMap()).toList(),
        'lastModified': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('⚠️ Katman kaydetme hatası: $e');
    }
  }

  // ─── ELEMENT OPERATIONS ────────────────────────────────────────────────────

  /// Yeni element ekler (lokal + Firestore'a hemen kaydet)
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
        hasUnsavedChanges: true,
        lastUpdated: DateTime.now(),
      );

      // HEMEN Firestore'a kaydet (fire-and-forget değil, await ile)
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .collection('elements')
          .doc(element.id)
          .set(element.toMap());

      print('✅ Element kaydedildi: ${element.id}');

    } catch (e) {
      print('❌ Element ekleme hatası: $e');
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
        hasUnsavedChanges: true,
        lastUpdated: DateTime.now(),
      );

      // Firestore'a kaydet
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .collection('elements')
          .doc(elementId)
          .set(updatedElement.toMap());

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
        hasUnsavedChanges: true,
        lastUpdated: DateTime.now(),
      );

      // Firestore'dan sil
      await _dataService.firestore
          .collection('drawings')
          .doc(state.currentDrawing!.id)
          .collection('elements')
          .doc(elementId)
          .delete();

      print('🗑️ Element silindi: $elementId');

    } catch (e) {
      state = state.copyWith(
        error: 'Element silme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── KAYDET & YAYIMLA ──────────────────────────────────────────────────────

  /// Tüm değişiklikleri Firestore'a kaydeder ve diğer kullanıcılara yayımlar
  Future<void> saveAndPublish() async {
    if (state.currentDrawing == null) return;

    state = state.copyWith(isSaving: true, error: null);

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      final drawingId = state.currentDrawing!.id;
      final firestore = _dataService.firestore;
      final batch = firestore.batch();

      // 1. Tüm elementleri batch olarak kaydet
      for (final element in state.elements.values) {
        final docRef = firestore
            .collection('drawings')
            .doc(drawingId)
            .collection('elements')
            .doc(element.id);
        batch.set(docRef, element.toMap());
      }

      // 2. Drawing metadata güncelle
      final drawingRef = firestore.collection('drawings').doc(drawingId);
      batch.update(drawingRef, {
        'lastModified': FieldValue.serverTimestamp(),
        'lastModifiedBy': user.uid,
        'layers': state.currentDrawing!.layers.map((l) => l.toMap()).toList(),
        'cameraSettings': state.cameraSettings.toMap(),
        'version': FieldValue.increment(1),
      });

      // 3. Batch commit (timeout ile)
      await batch.commit().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException('Firestore kaydetme zaman aşımı'),
      );

      // 4. Realtime Database'e broadcast gönder (opsiyonel, hata tolere edilir)
      try {
        final change = DrawingChange(
          id: _uuid.v4(),
          drawingId: drawingId,
          userId: user.uid,
          type: ChangeType.update,
          data: {
            'action': 'publish',
            'elementCount': state.elements.length,
            'timestamp': DateTime.now().millisecondsSinceEpoch,
          },
          timestamp: DateTime.now(),
        );
        // Timeout ekleyerek sonsuz beklemenin önüne geçiyoruz
        await _realtimeService.broadcastDrawingChange(change).timeout(
          const Duration(seconds: 2),
        );
      } catch (e) {
        print('⚠️ Realtime broadcast başarısız (önemsiz): $e');
      }

      state = state.copyWith(
        isSaving: false,
        hasUnsavedChanges: false,
        successMessage: '✅ Çizim kaydedildi ve yayımlandı!',
        lastSavedAt: DateTime.now(),
        lastUpdated: DateTime.now(),
      );

      print('✅ Çizim kaydedildi ve yayımlandı! (${state.elements.length} element)');

    } catch (e) {
      print('❌ Kaydet ve yayımla hatası: $e');
      state = state.copyWith(
        isSaving: false,
        error: 'Kaydetme hatası: ${e.toString()}',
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

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Başarı mesajını temizler
  void clearSuccessMessage() {
    state = state.copyWith(successMessage: null);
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
      'isSaving': state.isSaving,
      'hasUnsavedChanges': state.hasUnsavedChanges,
      'error': state.error,
      'lastUpdated': state.lastUpdated?.toIso8601String(),
      'lastSavedAt': state.lastSavedAt?.toIso8601String(),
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