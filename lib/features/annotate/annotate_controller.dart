import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/perspective_circle_geom.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/realtime_sync_controller.dart';
import 'package:sunshine_life_hub/features/annotate/models/drawing_change.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_draw_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/annotate/canvas_sheet_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:sunshine_life_hub/features/annotate/annotation_model.dart' show ArrowEndStyle;

enum DrawTool { 
  none, 
  freehand, 
  line, 
  rectangle, 
  circle, 
  triangle, 
  arrow, 
  dashedLine, 
  polygon,
  dimension,
  polyline,
  point,
  angle,
  text,
  counter,  // Sayaç işaretleri
  note,     // Metin kutusu
}

@immutable
class AnnotateState {
  final List<Annotation> annotations;
  final Annotation? inProgress;
  final DrawTool tool;
  final int colorValue;
  final double strokeWidth;
  final List<List<Annotation>> _undoStack;
  final List<List<Annotation>> _redoStack;
  final bool calibrating;
  final bool showGrid;
  final bool snapToGrid;
  final double? unitsPerPixel;
  final UnitType unit;
  final Offset pan;
  final double zoom;
  final int currentPageIndex; // Active PDF page (0 for single-page/image projects)
  final bool toolbarExpanded;
  final DrawTool? lastSelectedTool;
  final List<Offset>? calibPoints;
  final String? selectedAnnotationId;
  final Set<String> selectedAnnotationIds; // Multi-select
  final bool selectionMode; // Selection mode active
  
  // Counter management
  final Map<String, int> counterValues; // counterName -> next number
  final String? activeCounterName;
  final CounterSymbol? activeCounterSymbol;
  
  // Clipboard
  final List<Annotation>? clipboard;

  /// When true, circle tool draws perspective ellipses (XYZ / photo-matched).
  final bool perspectiveMode;
  /// True after major-axis drag; next drag sets ellipse tilt (minor axis).
  final bool awaitingPerspectiveTilt;

  const AnnotateState({
    this.annotations = const [],
    this.inProgress,
    this.tool = DrawTool.none,
    this.colorValue = 0xFFF59E0B,
    this.strokeWidth = 3.0,
    List<List<Annotation>> undoStack = const [],
    List<List<Annotation>> redoStack = const [],
    this.calibrating = false,
    this.showGrid = false,
    this.snapToGrid = false,
    this.unitsPerPixel,
    this.unit = UnitType.cm,
    this.pan = Offset.zero,
    this.zoom = 1.0,
    this.currentPageIndex = 0,
    this.toolbarExpanded = true,
    this.lastSelectedTool,
    this.calibPoints,
    this.selectedAnnotationId,
    this.selectedAnnotationIds = const {},
    this.selectionMode = false,
    this.counterValues = const {},
    this.activeCounterName,
    this.activeCounterSymbol,
    this.clipboard,
    this.perspectiveMode = false,
    this.awaitingPerspectiveTilt = false,
  }) : _undoStack = undoStack,
       _redoStack = redoStack;

  AnnotateState copyWith({
    List<Annotation>? annotations,
    Annotation? inProgress,
    DrawTool? tool,
    int? colorValue,
    double? strokeWidth,
    bool? calibrating,
    bool? showGrid,
    bool? snapToGrid,
    double? unitsPerPixel,
    UnitType? unit,
    Offset? pan,
    double? zoom,
    int? currentPageIndex,
    List<List<Annotation>>? undoStack,
    List<List<Annotation>>? redoStack,
    bool? toolbarExpanded,
    DrawTool? lastSelectedTool,
    List<Offset>? calibPoints,
    String? selectedAnnotationId,
    Set<String>? selectedAnnotationIds,
    bool? selectionMode,
    Map<String, int>? counterValues,
    String? activeCounterName,
    CounterSymbol? activeCounterSymbol,
    List<Annotation>? clipboard,
    bool? perspectiveMode,
    bool? awaitingPerspectiveTilt,
    bool clearSelection = false,
    bool clearInProgress = false,
    bool clearClipboard = false,
    bool clearUnitsPerPixel = false,
  }) {
    return AnnotateState(
      annotations: annotations ?? this.annotations,
      inProgress: clearInProgress ? null : (inProgress ?? this.inProgress),
      tool: tool ?? this.tool,
      colorValue: colorValue ?? this.colorValue,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      undoStack: undoStack ?? _undoStack,
      redoStack: redoStack ?? _redoStack,
      calibrating: calibrating ?? this.calibrating,
      showGrid: showGrid ?? this.showGrid,
      snapToGrid: snapToGrid ?? this.snapToGrid,
      unitsPerPixel: clearUnitsPerPixel ? null : (unitsPerPixel ?? this.unitsPerPixel),
      unit: unit ?? this.unit,
      pan: pan ?? this.pan,
      zoom: zoom ?? this.zoom,
      currentPageIndex: currentPageIndex ?? this.currentPageIndex,
      toolbarExpanded: toolbarExpanded ?? this.toolbarExpanded,
      lastSelectedTool: lastSelectedTool ?? this.lastSelectedTool,
      calibPoints: calibPoints ?? this.calibPoints,
      selectedAnnotationId: clearSelection ? null : (selectedAnnotationId ?? this.selectedAnnotationId),
      selectedAnnotationIds: clearSelection ? {} : (selectedAnnotationIds ?? this.selectedAnnotationIds),
      selectionMode: selectionMode ?? this.selectionMode,
      counterValues: counterValues ?? this.counterValues,
      activeCounterName: activeCounterName ?? this.activeCounterName,
      activeCounterSymbol: activeCounterSymbol ?? this.activeCounterSymbol,
      clipboard: clearClipboard ? null : (clipboard ?? this.clipboard),
      perspectiveMode: perspectiveMode ?? this.perspectiveMode,
      awaitingPerspectiveTilt:
          awaitingPerspectiveTilt ?? this.awaitingPerspectiveTilt,
    );
  }

  List<List<Annotation>> get undoStack => _undoStack;
  List<List<Annotation>> get redoStack => _redoStack;
  Color get selectedColor => Color(colorValue);
}

final annotateControllerProvider = NotifierProvider<AnnotateController, AnnotateState>(
  AnnotateController.new,
);

class AnnotateController extends Notifier<AnnotateState> {
  final AnnotationStorageService _storage = AnnotationStorageService();
  ProjectItem? _currentProject;
  bool _localPersistenceEnabled = true;
  bool _editLocked = false;
  // Per-page calibration (units-per-pixel) so scale does not leak across pages.
  final Map<int, double?> _unitsPerPixelByPage = {};
  Timer? _autoSaveDebounce;
  bool _isSaving = false;
  bool _saveQueued = false;
  DateTime? _lastPointBroadcastAt;
  Timer? _pointBroadcastSettleTimer;

  @override
  AnnotateState build() {
    ref.onDispose(() {
      final pendingSave = _autoSaveDebounce?.isActive ?? false;
      _autoSaveDebounce?.cancel();
      if (pendingSave) {
        unawaited(_flushAutoSave());
      }
      _pointBroadcastSettleTimer?.cancel();
    });
    ref.listen(realtimeSyncControllerProvider, (prev, next) {
      if (prev == null) return;
      final prevChanges = prev.recentChanges;
      final nextChanges = next.recentChanges;
      for (final entry in nextChanges.entries) {
        if (!prevChanges.containsKey(entry.key)) {
          _applyIncomingChange(entry.value);
        }
      }
    });
    _loadUnitPreference();
    return const AnnotateState();
  }

  void _broadcastChange(ChangeType type, Map<String, dynamic> data) {
    if (_currentProject == null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final teamDraw = ref.read(teamDrawControllerProvider);
    if (teamDraw.teamId != null && teamDraw.projectId != null) {
      ref.read(teamDrawControllerProvider.notifier).broadcastChange(type, data);
      return;
    }

    final change = DrawingChange(
      id: const Uuid().v4(),
      drawingId: _currentProject!.id,
      userId: user.uid,
      type: type,
      data: data,
      timestamp: DateTime.now(),
    );
    try {
      ref.read(realtimeSyncControllerProvider.notifier).broadcastDrawingChange(change.toMap());
    } catch (_) {}
  }

  void _applyIncomingChange(DrawingChange change) {
    final teamDraw = ref.read(teamDrawControllerProvider);
    if (teamDraw.teamId != null) return;

    switch (change.type) {
      case ChangeType.add:
        final annotation = Annotation.fromJson(change.data);
        if (state.annotations.any((a) => a.id == annotation.id)) return;
        state = state.copyWith(annotations: [...state.annotations, annotation]);
        break;
      case ChangeType.update:
        final updatedAnnotation = Annotation.fromJson(change.data);
        final newAnnotations = state.annotations.map((a) {
          if (a.id == updatedAnnotation.id) return updatedAnnotation;
          return a;
        }).toList();
        state = state.copyWith(annotations: newAnnotations);
        break;
      case ChangeType.delete:
        final deletedId = change.data['id'] as String?;
        if (deletedId == null) return;
        final newAnnotations = state.annotations.map((a) {
          if (a.id == deletedId) return a.copyWith(deletedAt: DateTime.now());
          return a;
        }).toList();
        state = state.copyWith(annotations: newAnnotations);
        break;
      case ChangeType.freeze:
      case ChangeType.unfreeze:
        break;
    }
    _autoSave();
  }

  Future<void> _loadUnitPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final unitString = prefs.getString('pref_unit') ?? 'cm';
      final unit = UnitTypeX.fromLabel(unitString);
      
      // Update state with loaded unit preference
      state = state.copyWith(unit: unit);
    } catch (e) {
      debugPrint('Error loading unit preference: $e');
      // Keep default unit if loading fails
    }
  }

  /// Reload unit preference from SharedPreferences
  /// Call this when returning from settings screen
  Future<void> reloadUnitPreference() async {
    await _loadUnitPreference();
  }

  bool get editLocked => _editLocked;

  Future<void> setEditLocked(bool locked) async {
    _editLocked = locked;
    if (_currentProject != null && _localPersistenceEnabled) {
      await _storage.saveProject(
        _currentProject!,
        state.annotations,
        editLocked: locked,
      );
    }
  }

  void setProject(ProjectItem project,
      {bool loadLocal = true, bool teamSharedCanvas = false}) {
    _currentProject = project;
    _localPersistenceEnabled = loadLocal;
    _unitsPerPixelByPage.clear();
    final initialZoom = teamSharedCanvas && project.type == ProjectType.canvas
        ? 1.0
        : (project.type == ProjectType.canvas ? 3.0 : 1.0);
    final firstPage = project.type == ProjectType.pdf
        ? (project.effectivePdfPages.isNotEmpty
            ? project.effectivePdfPages.first
            : 0)
        : 0;
    // Reset pan and zoom when switching projects so the canvas/image is always visible
    state = state.copyWith(
      annotations: const [],
      inProgress: null,
      undoStack: const [],
      redoStack: const [],
      pan: Offset.zero,
      zoom: initialZoom,
      currentPageIndex: firstPage,
      clearUnitsPerPixel: true,
      selectedAnnotationIds: const {},
      clearSelection: true,
      clearInProgress: true,
    );
    if (loadLocal) {
      _loadProject();
    }
  }

  void fitTeamCanvasToViewport(Size viewport, {double margin = 20}) {
    const sheetW = 1000.0;
    const sheetH = 1000.0;
    final mw = viewport.width - margin * 2;
    final mh = viewport.height - margin * 2;
    if (mw <= 0 || mh <= 0) return;
    final z = (mw / sheetW < mh / sheetH ? mw / sheetW : mh / sheetH)
        .clamp(0.0001, 50.0);
    final panX = (viewport.width - sheetW * z) / 2;
    final panY = (viewport.height - sheetH * z) / 2;
    state = state.copyWith(pan: Offset(panX, panY), zoom: z);
  }

  /// Fit the full 30000x30000 canvas into the viewport
  void fitFullCanvasToViewport(Size viewport, {double margin = 20}) {
    final sheetW = kTeamCanvasSheetSize;
    final sheetH = kTeamCanvasSheetSize;
    final mw = viewport.width - margin * 2;
    final mh = viewport.height - margin * 2;
    if (mw <= 0 || mh <= 0) return;
    final z = (mw / sheetW < mh / sheetH ? mw / sheetW : mh / sheetH);
    final panX = (viewport.width - sheetW * z) / 2;
    final panY = (viewport.height - sheetH * z) / 2;
    state = state.copyWith(pan: Offset(panX, panY), zoom: z);
  }

  /// Resize note box
  void resizeNote(String id, {double? width, double? height}) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;
    final ann = state.annotations[index];
    final updated = ann.copyWith(
      boxWidth: width ?? ann.boxWidth,
      boxHeight: height ?? ann.boxHeight,
    );
    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
  }

  Future<void> _loadProject() async {
    if (_currentProject == null) return;
    final data = await _storage.loadProject(_currentProject!.id);
    if (data != null) {
      _editLocked = data.editLocked;
      // Build undo stack so each annotation can be undone individually
      final undoStack = <List<Annotation>>[];
      for (int i = 0; i < data.annotations.length; i++) {
        undoStack.add(data.annotations.sublist(0, i));
      }
      state = state.copyWith(
        annotations: data.annotations,
        undoStack: undoStack,
        redoStack: const [],
      );
    } else {
      _editLocked = false;
      state = state.copyWith(
        annotations: const [],
        undoStack: const [],
        redoStack: const [],
      );
    }
  }

  void _autoSave() {
    if (_currentProject == null) return;
    if (!_localPersistenceEnabled) return;

    // Debounce frequent updates (e.g. drag/move) to avoid UI freezes.
    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(const Duration(milliseconds: 350), () {
      _flushAutoSave();
    });
  }

  Future<void> _flushAutoSave() async {
    if (_currentProject == null) return;

    if (_isSaving) {
      _saveQueued = true;
      return;
    }

    _isSaving = true;
    try {
      await _storage.saveProject(
        _currentProject!,
        state.annotations,
        editLocked: _editLocked,
      );
    } finally {
      _isSaving = false;
      if (_saveQueued) {
        _saveQueued = false;
        _autoSave();
      }
    }
  }

  void selectTool(DrawTool tool) {
    if (tool != DrawTool.circle) _perspectiveMinorPhase = false;
    if (tool != DrawTool.rectangle && tool != DrawTool.triangle) {
      _perspectiveShapeOrigin = null;
    }
    state = state.copyWith(
      tool: tool,
      lastSelectedTool: tool != DrawTool.none ? tool : state.lastSelectedTool,
      awaitingPerspectiveTilt:
          tool == DrawTool.circle ? state.awaitingPerspectiveTilt : false,
    );
  }

  void setPerspectiveMode(bool enabled) {
    _perspectiveMinorPhase = false;
    _perspectiveShapeOrigin = null;
    state = state.copyWith(
      perspectiveMode: enabled,
      awaitingPerspectiveTilt: false,
    );
  }

  void togglePerspectiveMode() {
    setPerspectiveMode(!state.perspectiveMode);
  }

  /// After major-axis drag, wait for minor-axis (tilt) drag before committing.
  bool _perspectiveMinorPhase = false;

  /// Fixed drag origin for perspective rectangle / triangle creation.
  Offset? _perspectiveShapeOrigin;
  
  void toggleToolbar() {
    state = state.copyWith(toolbarExpanded: !state.toolbarExpanded);
  }
  
  void collapseToolbar() {
    state = state.copyWith(toolbarExpanded: false);
  }
  
  void expandToolbar() {
    state = state.copyWith(toolbarExpanded: true);
  }
  
  void toggleGrid() {
    state = state.copyWith(showGrid: !state.showGrid);
  }

  void toggleSnapToGrid() {
    state = state.copyWith(snapToGrid: !state.snapToGrid);
  }
  
  void selectLastTool() {
    if (state.lastSelectedTool != null) {
      selectTool(state.lastSelectedTool!);
    }
  }
  
  void toggleSelectionMode() {
    state = state.copyWith(
      selectionMode: !state.selectionMode,
      tool: !state.selectionMode ? DrawTool.none : state.tool,
      clearSelection: true,
    );
  }
  
  // Store subtype selections for current annotation
  TriangleSubtype? _pendingTriangleSubtype;
  QuadrilateralSubtype? _pendingQuadSubtype;
  PolygonSubtype? _pendingPolygonSubtype;
  
  void setTriangleSubtype(TriangleSubtype subtype) {
    _pendingTriangleSubtype = subtype;
  }
  
  void setQuadrilateralSubtype(QuadrilateralSubtype subtype) {
    _pendingQuadSubtype = subtype;
  }
  
  void setPolygonSubtype(PolygonSubtype subtype) {
    _pendingPolygonSubtype = subtype;
  }
  
  // Counter management
  void setActiveCounter(String name, CounterSymbol symbol, int colorValue) {
    state = state.copyWith(
      activeCounterName: name,
      activeCounterSymbol: symbol,
      tool: DrawTool.counter,
      colorValue: colorValue,
    );
  }
  
  int getNextCounterNumber(String counterName) {
    return (state.counterValues[counterName] ?? 0) + 1;
  }
  
  void incrementCounter(String counterName) {
    final newValues = Map<String, int>.from(state.counterValues);
    newValues[counterName] = (newValues[counterName] ?? 0) + 1;
    state = state.copyWith(counterValues: newValues);
  }

  void setColor(int colorValue) {
    state = state.copyWith(colorValue: colorValue);
  }

  void setStrokeWidth(double w) {
    state = state.copyWith(strokeWidth: w);
  }

  void pushUndoSnapshot() => _pushUndoSnapshot();

  void _pushUndoSnapshot() {
    final newUndo = [...state.undoStack, List<Annotation>.of(state.annotations)];
    state = state.copyWith(undoStack: newUndo, redoStack: const []);
  }

  // Calibration flow
  void beginCalibration() {
    state = state.copyWith(
      calibrating: true,
      tool: DrawTool.line,
      calibPoints: null,
    );
  }

  void resetCalibration() {
    state = state.copyWith(calibrating: false, unitsPerPixel: null, calibPoints: null);
  }

  /// Switch to another PDF page. Annotations stay in one list and are filtered
  /// by [AnnotateState.currentPageIndex]; calibration is kept per page.
  void setCurrentPage(int pageIndex) {
    if (pageIndex == state.currentPageIndex) return;
    // Persist the calibration of the page we are leaving.
    _unitsPerPixelByPage[state.currentPageIndex] = state.unitsPerPixel;
    final next = _unitsPerPixelByPage[pageIndex];
    state = state.copyWith(
      currentPageIndex: pageIndex,
      unitsPerPixel: next,
      clearUnitsPerPixel: next == null,
      pan: Offset.zero,
      zoom: 1.0,
      calibrating: false,
      calibPoints: null,
      clearInProgress: true,
      clearSelection: true,
    );
  }

  void finalizeCalibration({required double lengthInUnits, required UnitType unit}) {
    final pts = state.calibPoints;
    if (pts == null || pts.length < 2) return;
    final dx = pts[1].dx - pts[0].dx;
    final dy = pts[1].dy - pts[0].dy;
    final px = math.sqrt(dx * dx + dy * dy);
    if (px == 0) return;
    final upx = lengthInUnits / px; // units per pixel
    state = state.copyWith(unitsPerPixel: upx, unit: unit, calibrating: false);
  }

  void startStroke(Offset pos) {
    if (state.tool == DrawTool.none) return;

    // Perspective circle phase 2: keep existing inProgress, next drag sets tilt.
    if (_perspectiveMinorPhase &&
        state.inProgress != null &&
        state.inProgress!.perspectiveCircle) {
      return;
    }
    
    // Auto-collapse toolbar when drawing starts
    if (state.toolbarExpanded) {
      state = state.copyWith(toolbarExpanded: false);
    }
    
    final id = const Uuid().v4();
    
    AnnotationType getAnnotationType(DrawTool tool) {
      switch (tool) {
        case DrawTool.freehand: return AnnotationType.freehand;
        case DrawTool.line: return AnnotationType.line;
        case DrawTool.rectangle: return AnnotationType.rectangle;
        case DrawTool.circle: return AnnotationType.circle;
        case DrawTool.triangle: return AnnotationType.triangle;
        case DrawTool.arrow: return AnnotationType.arrow;
        case DrawTool.dashedLine: return AnnotationType.dashedLine;
        case DrawTool.polygon: return AnnotationType.polygon;
        case DrawTool.dimension: return AnnotationType.dimension;
        case DrawTool.polyline: return AnnotationType.polyline;
        case DrawTool.point: return AnnotationType.point;
        case DrawTool.angle: return AnnotationType.angle;
        case DrawTool.text: return AnnotationType.text;
        case DrawTool.counter: return AnnotationType.counter;
        case DrawTool.note: return AnnotationType.note;
        case DrawTool.none: return AnnotationType.line;
      }
    }
    
    switch (state.tool) {
      case DrawTool.freehand:
      case DrawTool.polygon:
      case DrawTool.polyline:
        state = state.copyWith(
          inProgress: Annotation(
            id: id,
            type: getAnnotationType(state.tool),
            points: [pos],
            colorValue: state.colorValue,
            strokeWidth: state.strokeWidth,
            polygonSubtype: state.tool == DrawTool.polygon ? _pendingPolygonSubtype : null,
            pageIndex: state.currentPageIndex,
          ),
        );
        break;
      case DrawTool.circle:
        if (state.perspectiveMode) {
          state = state.copyWith(
            inProgress: Annotation(
              id: id,
              type: AnnotationType.circle,
              points: [pos, pos, pos],
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth,
              perspectiveCircle: true,
              showCircumference: true,
              showRadius: true,
              unit: state.unit,
              pageIndex: state.currentPageIndex,
            ),
          );
          _perspectiveMinorPhase = false;
        } else {
          state = state.copyWith(
            inProgress: Annotation(
              id: id,
              type: AnnotationType.circle,
              points: [pos, pos],
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth,
              showCircumference: true,
              unit: state.unit,
              pageIndex: state.currentPageIndex,
            ),
          );
        }
        break;
      case DrawTool.rectangle:
        if (state.perspectiveMode) {
          _perspectiveShapeOrigin = pos;
          state = state.copyWith(
            inProgress: Annotation(
              id: id,
              type: AnnotationType.rectangle,
              points: perspectiveRectCorners(pos, pos),
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth,
              perspectiveCircle: true,
              quadrilateralSubtype: _pendingQuadSubtype,
              pageIndex: state.currentPageIndex,
            ),
          );
        } else {
          _perspectiveShapeOrigin = null;
          state = state.copyWith(
            inProgress: Annotation(
              id: id,
              type: AnnotationType.rectangle,
              points: [pos, pos],
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth,
              quadrilateralSubtype: _pendingQuadSubtype,
              pageIndex: state.currentPageIndex,
            ),
          );
        }
        break;
      case DrawTool.line:
      case DrawTool.arrow:
      case DrawTool.dashedLine:
      case DrawTool.dimension:
        state = state.copyWith(
          inProgress: Annotation(
            id: id,
            type: getAnnotationType(state.tool),
            points: [pos, pos],
            colorValue: state.colorValue,
            strokeWidth: state.strokeWidth,
            pageIndex: state.currentPageIndex,
          ),
        );
        break;
      case DrawTool.triangle:
        _perspectiveShapeOrigin =
            state.perspectiveMode ? pos : null;
        state = state.copyWith(
          inProgress: Annotation(
            id: id,
            type: AnnotationType.triangle,
            points: [pos, pos, pos],
            colorValue: state.colorValue,
            strokeWidth: state.strokeWidth,
            perspectiveCircle: state.perspectiveMode,
            triangleSubtype: _pendingTriangleSubtype,
            pageIndex: state.currentPageIndex,
          ),
        );
        break;
      case DrawTool.angle:
        // Angle tool: start with vertex + two overlapping rays
        state = state.copyWith(
          inProgress: Annotation(
            id: id,
            type: AnnotationType.angle,
            points: [pos, pos, pos],  // [ray1End, vertex, ray2End]
            colorValue: state.colorValue,
            strokeWidth: state.strokeWidth,
          ),
        );
        break;
      case DrawTool.point:
        // Point is instant - create and complete immediately
        state = state.copyWith(
          annotations: [
            ...state.annotations,
            Annotation(
              id: id,
              type: AnnotationType.point,
              points: [pos],
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth * 2,
              pageIndex: state.currentPageIndex,
            ),
          ],
        );
        _autoSave();
        break;
      case DrawTool.text:
        // Text is placed at tap; initially empty label shown as placeholder
        state = state.copyWith(
          annotations: [
            ...state.annotations,
            Annotation(
              id: id,
              type: AnnotationType.text,
              points: [pos],
              colorValue: state.colorValue,
              strokeWidth: state.strokeWidth, // used as font size factor
              name: 'Metin',
              showHandles: false,
              pageIndex: state.currentPageIndex,
            ),
          ],
          clearInProgress: true,
        );
        _autoSave();
        break;
      case DrawTool.counter:
        // Counter is instant - place and auto-increment
        if (state.activeCounterName != null && state.activeCounterSymbol != null) {
          final counterNum = getNextCounterNumber(state.activeCounterName!);
          state = state.copyWith(
            annotations: [
              ...state.annotations,
              Annotation(
                id: id,
                type: AnnotationType.counter,
                points: [pos],
                colorValue: state.colorValue,
                strokeWidth: 2.0,
                counterName: state.activeCounterName,
                counterSymbol: state.activeCounterSymbol,
                counterNumber: counterNum,
                showHandles: false,
                pageIndex: state.currentPageIndex,
              ),
            ],
          );
          incrementCounter(state.activeCounterName!);
          _autoSave();
        }
        break;
      case DrawTool.note:
        // Note: drag from anchor, box placed at drop point
        // points[0] = anchor (drag start), points[1] = current drag end (line tip = box position)
        state = state.copyWith(
          inProgress: Annotation(
            id: id,
            type: AnnotationType.note,
            points: [pos, pos],  // start with anchor == tip
            colorValue: state.colorValue,
            strokeWidth: 2.0,
            name: 'click to enter text',
            isResizable: true,
            boxWidth: 200.0,
            boxHeight: 80.0,
          ),
        );
        break;
      case DrawTool.none:
        break;
    }
  }

  void updateStroke(Offset pos) {
    final ip = state.inProgress;
    if (ip == null) return;
    
    switch (ip.type) {
      case AnnotationType.freehand:
      case AnnotationType.polygon:
      case AnnotationType.polyline:
        final updated = ip.copyWith(points: [...ip.points, pos]);
        state = state.copyWith(inProgress: updated);
        break;
        
      case AnnotationType.line:
      case AnnotationType.arrow:
      case AnnotationType.dashedLine:
      case AnnotationType.dimension:
        final updatedPoints = [...ip.points];
        if (updatedPoints.length < 2) {
          updatedPoints.add(pos);
        } else {
          updatedPoints[1] = pos;
        }
        state = state.copyWith(inProgress: ip.copyWith(points: updatedPoints));
        break;

      case AnnotationType.rectangle:
        if (ip.perspectiveCircle) {
          final origin = _perspectiveShapeOrigin ??
              (ip.points.isNotEmpty ? ip.points[0] : pos);
          state = state.copyWith(
            inProgress: ip.copyWith(
              points: perspectiveRectCorners(origin, pos),
            ),
          );
        } else {
          final updatedPoints = [...ip.points];
          if (updatedPoints.length < 2) {
            updatedPoints.add(pos);
          } else {
            updatedPoints[1] = pos;
          }
          state = state.copyWith(inProgress: ip.copyWith(points: updatedPoints));
        }
        break;

      case AnnotationType.circle:
        if (ip.perspectiveCircle) {
          final center = ip.points.isNotEmpty ? ip.points[0] : pos;
          if (_perspectiveMinorPhase) {
            final majorEnd = ip.points.length > 1 ? ip.points[1] : center;
            state = state.copyWith(
              inProgress: ip.copyWith(
                points: PerspectiveCircleGeom.withMinor(center, majorEnd, pos),
              ),
            );
          } else {
            state = state.copyWith(
              inProgress: ip.copyWith(
                points: PerspectiveCircleGeom.fromCenterAndMajor(center, pos),
              ),
            );
          }
        } else {
          final updatedPoints = [...ip.points];
          if (updatedPoints.length < 2) {
            updatedPoints.add(pos);
          } else {
            updatedPoints[1] = pos;
          }
          state = state.copyWith(inProgress: ip.copyWith(points: updatedPoints));
        }
        break;
        
      case AnnotationType.triangle:
        if (ip.perspectiveCircle) {
          // Drag from origin: base expands horizontally, apex follows finger.
          final origin = _perspectiveShapeOrigin ??
              (ip.points.isNotEmpty ? ip.points[0] : pos);
          final baseHalf = (pos.dx - origin.dx).abs().clamp(8.0, 5000.0);
          final p1 = Offset(origin.dx - baseHalf, origin.dy);
          final p2 = Offset(origin.dx + baseHalf, origin.dy);
          state = state.copyWith(
            inProgress: ip.copyWith(points: [p1, p2, pos]),
          );
        } else {
          final origin = ip.points.isNotEmpty ? ip.points[0] : pos;
          final triPts = [...ip.points];
          if (triPts.length < 3) {
            while (triPts.length < 3) {
              triPts.add(pos);
            }
          }
          triPts[1] = Offset(pos.dx, origin.dy);
          triPts[2] = pos;
          state = state.copyWith(inProgress: ip.copyWith(points: triPts));
        }
        break;

      case AnnotationType.angle:
        // points layout: [ray1End, vertex(fixed), ray2End]
        // While drawing, vertex is the start point, ray2 follows finger
        final anglePts = [...ip.points];
        if (anglePts.length >= 3) {
          // ray1End: stays at initial start to show first arm
          // vertex: ip.points[0] (the original tap = elbow)
          // ray2End: follows finger
          anglePts[0] = ip.points[0];  // keep ray1 pinned at start (will be moved by handle later)
          anglePts[1] = ip.points[0];  // vertex = original tap
          anglePts[2] = pos;           // ray2 follows drag
        }
        state = state.copyWith(inProgress: ip.copyWith(points: anglePts));
        break;
        
      case AnnotationType.point:
        // Point doesn't need update
        break;
        
      case AnnotationType.text:
        // Text doesn't need update during stroke
        break;
      
      case AnnotationType.counter:
        // Counter is instant - no update needed
        break;
      
      case AnnotationType.note:
        // Note: points[0] = anchor, points[1] = box tip (follows drag)
        final updatedPoints = [...ip.points];
        if (updatedPoints.isEmpty) {
          updatedPoints.add(pos);
          updatedPoints.add(pos);
        } else if (updatedPoints.length < 2) {
          updatedPoints.add(pos);
        } else {
          updatedPoints[1] = pos;
        }
        state = state.copyWith(inProgress: ip.copyWith(points: updatedPoints));
        break;
    }
  }

  void addExternalAnnotation(Annotation annotation) {
    _pushUndoSnapshot();
    state = state.copyWith(
      annotations: [...state.annotations, annotation],
    );
    _autoSave();
  }

  void setExternalAnnotations(List<Annotation> annotations) {
    final undoStack = <List<Annotation>>[];
    for (int i = 0; i < annotations.length; i++) {
      undoStack.add(annotations.sublist(0, i));
    }
    state = state.copyWith(
      annotations: annotations,
      undoStack: undoStack,
      redoStack: const [],
      clearInProgress: true,
      clearSelection: true,
    );
  }

  void replaceAnnotation(Annotation updated) {
    final newAnnotations = state.annotations.map((a) {
      if (a.id == updated.id) return updated;
      return a;
    }).toList();
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
  }

  void endStroke() {
    final ip = state.inProgress;
    if (ip == null) return;
    if (state.calibrating && ip.type == AnnotationType.line && ip.points.length >= 2) {
      // Capture calibration reference instead of adding annotation
      state = state.copyWith(calibPoints: ip.points, clearInProgress: true);
      return;
    }
    if (ip.points.length < 2 && ip.type == AnnotationType.freehand) {
      // ignore taps with no movement
      state = state.copyWith(clearInProgress: true);
      return;
    }

    // Perspective circle: first release = major done → wait for tilt (minor) drag.
    if (ip.perspectiveCircle && ip.type == AnnotationType.circle && !_perspectiveMinorPhase) {
      final geom = PerspectiveCircleGeom.fromPoints(ip.points);
      if (geom.majorRadius < 4) {
        state = state.copyWith(clearInProgress: true);
        return;
      }
      _perspectiveMinorPhase = true;
      state = state.copyWith(awaitingPerspectiveTilt: true);
      return;
    }
    _perspectiveMinorPhase = false;
    _perspectiveShapeOrigin = null;

    _pushUndoSnapshot();
    final committed = ip.copyWith(pageIndex: state.currentPageIndex);
    state = state.copyWith(
      annotations: [...state.annotations, committed],
      clearInProgress: true,
      tool: DrawTool.none,
      toolbarExpanded: false,
      awaitingPerspectiveTilt: false,
    );
    _autoSave();
    _broadcastChange(ChangeType.add, committed.toJson());
  }

  void cancelStroke() {
    _perspectiveMinorPhase = false;
    _perspectiveShapeOrigin = null;
    state = state.copyWith(
      clearInProgress: true,
      awaitingPerspectiveTilt: false,
    );
  }

  void undo() {
    if (state.undoStack.isEmpty) return;
    final prev = List<List<Annotation>>.of(state.undoStack);
    final snapshot = prev.removeLast();
    final newRedo = [...state.redoStack, List<Annotation>.of(state.annotations)];
    state = state.copyWith(
      annotations: snapshot,
      undoStack: prev,
      redoStack: newRedo,
      clearInProgress: true,
    );
    _autoSave();
  }

  void redo() {
    if (state.redoStack.isEmpty) return;
    final prevRedo = List<List<Annotation>>.of(state.redoStack);
    final snapshot = prevRedo.removeLast();
    final newUndo = [...state.undoStack, List<Annotation>.of(state.annotations)];
    state = state.copyWith(
      annotations: snapshot,
      undoStack: newUndo,
      redoStack: prevRedo,
      clearInProgress: true,
    );
    _autoSave();
  }

  void clear() {
    _pushUndoSnapshot();
    state = state.copyWith(annotations: const [], clearInProgress: true);
    _autoSave();
  }

  void updateAnnotationLabel(Annotation annotation, String label) {
    final index = state.annotations.indexOf(annotation);
    if (index == -1) return;
    
    final updated = annotation.copyWith(label: label);
    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
  }

  void updateAnnotation({
    required String id,
    String? name,
    String? description,
    String? label,
    UnitType? unit,
    int? colorValue,
    double? strokeWidth,
    bool? showHandles,
    LabelPlacement? labelPlacement,
    double? rotation,
    int? labelColor,
    double? labelFontSize,
    double? labelBoxOpacity,
    int? labelBoxColor,
    double? labelBoxPadding,
    bool? labelSeparate,
    LabelPlacement? measurementPlacement,
    ArrowEndStyle? arrowStartStyle,
    ArrowEndStyle? arrowEndStyle,
    TriangleSubtype? triangleSubtype,
    QuadrilateralSubtype? quadrilateralSubtype,
    PolygonSubtype? polygonSubtype,
    double? angle1Measurement,
    double? angle2Measurement,
    double? angle3Measurement,
    double? side1Measurement,
    double? side2Measurement,
    double? side3Measurement,
    double? side4Measurement,
    double? radiusMeasurement,
    double? diameterMeasurement,
    bool? showRadius,
    bool? showCircumference,
    bool? showArea,
    bool recordUndo = true,
    bool persist = true,
    bool broadcast = true,
  }) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;

    if (recordUndo) _pushUndoSnapshot();

    final annotation = state.annotations[index];
    final updated = annotation.copyWith(
      name: name,
      description: description,
      label: label,
      unit: unit,
      colorValue: colorValue,
      strokeWidth: strokeWidth,
      showHandles: showHandles,
      labelPlacement: labelPlacement,
      rotation: rotation,
      labelColor: labelColor,
      labelFontSize: labelFontSize,
      labelBoxOpacity: labelBoxOpacity,
      labelBoxColor: labelBoxColor,
      labelBoxPadding: labelBoxPadding,
      labelSeparate: labelSeparate,
      measurementPlacement: measurementPlacement,
      arrowStartStyle: arrowStartStyle,
      arrowEndStyle: arrowEndStyle,
      triangleSubtype: triangleSubtype,
      quadrilateralSubtype: quadrilateralSubtype,
      polygonSubtype: polygonSubtype,
      angle1Measurement: angle1Measurement,
      angle2Measurement: angle2Measurement,
      angle3Measurement: angle3Measurement,
      side1Measurement: side1Measurement,
      side2Measurement: side2Measurement,
      side3Measurement: side3Measurement,
      side4Measurement: side4Measurement,
      radiusMeasurement: radiusMeasurement,
      diameterMeasurement: diameterMeasurement,
      showRadius: showRadius,
      showCircumference: showCircumference,
      showArea: showArea,
    );

    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    state = state.copyWith(annotations: newAnnotations);
    if (persist) _autoSave();
    if (broadcast) _broadcastChange(ChangeType.update, updated.toJson());
  }

  void setZoom(double z) {
    state = state.copyWith(zoom: z.clamp(0.0001, 50.0));
  }

  void setPan(Offset p) {
    state = state.copyWith(pan: p);
  }

  void selectAnnotation(String? id) {
    // Keep each annotation's showHandles preference; only toggle selection.
    // Handles render only when selected && showHandles (see InteractivePainter).
    final newAnnotations = state.annotations
        .map((a) => a.copyWith(selected: a.id == id))
        .toList();
    state = state.copyWith(annotations: newAnnotations, selectedAnnotationId: id);
  }

  void deselectAll() {
    final newAnnotations =
        state.annotations.map((a) => a.copyWith(selected: false)).toList();
    state = state.copyWith(annotations: newAnnotations, selectedAnnotationId: null);
  }

  void moveAnnotation(String id, Offset delta) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;
    
    final annotation = state.annotations[index];
    final newPoints = annotation.points.map((p) => p + delta).toList();
    final updated = annotation.copyWith(points: newPoints);
    
    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
    _throttledBroadcastPointUpdate(updated);
  }

  void updateAnnotationPoint(String id, int pointIndex, Offset newPos) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;
    
    final annotation = state.annotations[index];
    if (pointIndex < 0 || pointIndex >= annotation.points.length) return;
    
    final newPoints = [...annotation.points];
    newPoints[pointIndex] = newPos;
    final updated = annotation.copyWith(points: newPoints);
    
    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
    _throttledBroadcastPointUpdate(updated);
  }

  void updateAnnotationPoints(String id, List<Offset> newPoints) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;
    final updated = state.annotations[index].copyWith(points: newPoints);
    final newAnnotations = [...state.annotations];
    newAnnotations[index] = updated;
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
    _throttledBroadcastPointUpdate(updated);
  }

  // Throttle live drag broadcasts: send at most every 50 ms while dragging,
  // and always send a final settle broadcast 120 ms after the last update.
  void _throttledBroadcastPointUpdate(Annotation updated) {
    final now = DateTime.now();
    if (_lastPointBroadcastAt == null ||
        now.difference(_lastPointBroadcastAt!).inMilliseconds >= 50) {
      _lastPointBroadcastAt = now;
      _broadcastChange(ChangeType.update, updated.toJson());
    }
    _pointBroadcastSettleTimer?.cancel();
    _pointBroadcastSettleTimer = Timer(const Duration(milliseconds: 120), () {
      _lastPointBroadcastAt = DateTime.now();
      // Re-resolve latest annotation in case more updates landed.
      final latest = state.annotations.firstWhere(
        (a) => a.id == updated.id,
        orElse: () => updated,
      );
      _broadcastChange(ChangeType.update, latest.toJson());
    });
  }

  void deleteAnnotation(String id) {
    // Use soft delete instead of permanent delete
    softDeleteAnnotation(id);
  }

  void updateLastAnnotation(Annotation updated) {
    final newAnnotations = [...state.annotations];
    if (newAnnotations.isEmpty) return;
    newAnnotations[newAnnotations.length - 1] = updated;
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
  }

  // Selection methods
  void toggleAnnotationSelection(String id) {
    final newSelection = Set<String>.from(state.selectedAnnotationIds);
    if (newSelection.contains(id)) {
      newSelection.remove(id);
    } else {
      newSelection.add(id);
    }
    state = state.copyWith(selectedAnnotationIds: newSelection);
  }
  
  void selectAll() {
    final allIds = state.annotations
        .where((a) =>
            a.deletedAt == null && a.pageIndex == state.currentPageIndex)
        .map((a) => a.id)
        .toSet();
    state = state.copyWith(selectedAnnotationIds: allIds);
  }
  
  void clearSelection() {
    state = state.copyWith(selectedAnnotationIds: {}, selectionMode: false);
  }
  
  // Delete selected annotations
  void deleteSelected() {
    if (state.selectedAnnotationIds.isEmpty) return;
    
    _pushUndoSnapshot();
    final now = DateTime.now();
    final updated = state.annotations.map((a) {
      if (state.selectedAnnotationIds.contains(a.id)) {
        return a.copyWith(deletedAt: now);
      }
      return a;
    }).toList();
    
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationIds: {},
      selectionMode: false,
    );
    _autoSave();
  }
  
  // Lock/Unlock
  void toggleLock(String id) {
    _pushUndoSnapshot();
    Annotation? updatedAnnotation;
    final updated = state.annotations.map((a) {
      if (a.id == id) {
        updatedAnnotation = a.copyWith(locked: !a.locked);
        return updatedAnnotation!;
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    if (updatedAnnotation != null) {
      _broadcastChange(ChangeType.update, updatedAnnotation!.toJson());
    }
    _autoSave();
  }
  
  void lockSelected() {
    if (state.selectedAnnotationIds.isEmpty) return;
    
    _pushUndoSnapshot();
    final updatedAnnotations = <Annotation>[];
    final updated = state.annotations.map((a) {
      if (state.selectedAnnotationIds.contains(a.id)) {
        final newA = a.copyWith(locked: true);
        updatedAnnotations.add(newA);
        return newA;
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    for (final newA in updatedAnnotations) {
      _broadcastChange(ChangeType.update, newA.toJson());
    }
    _autoSave();
  }
  
  void unlockSelected() {
    if (state.selectedAnnotationIds.isEmpty) return;
    
    _pushUndoSnapshot();
    final updatedAnnotations = <Annotation>[];
    final updated = state.annotations.map((a) {
      if (state.selectedAnnotationIds.contains(a.id)) {
        final newA = a.copyWith(locked: false);
        updatedAnnotations.add(newA);
        return newA;
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    for (final newA in updatedAnnotations) {
      _broadcastChange(ChangeType.update, newA.toJson());
    }
    _autoSave();
  }
  
  // Copy/Paste
  void copySelected() {
    if (state.selectedAnnotationIds.isEmpty) return;
    
    final selected = state.annotations
        .where((a) => state.selectedAnnotationIds.contains(a.id))
        .toList();
    state = state.copyWith(clipboard: selected);
  }
  
  void paste() {
    if (state.clipboard == null || state.clipboard!.isEmpty) return;
    
    _pushUndoSnapshot();
    final newAnnotations = state.clipboard!.map((a) {
      // Offset pasted annotations slightly
      final offsetPoints = a.points.map((p) => p + const Offset(20, 20)).toList();
      return a.copyWith(
        id: const Uuid().v4(),
        points: offsetPoints,
        pageIndex: state.currentPageIndex,
      );
    }).toList();
    
    state = state.copyWith(
      annotations: [...state.annotations, ...newAnnotations],
    );
    _autoSave();
  }
  
  // Change color of selected
  void changeSelectedColor(int colorValue) {
    if (state.selectedAnnotationIds.isEmpty) return;
    
    _pushUndoSnapshot();
    final updated = state.annotations.map((a) {
      if (state.selectedAnnotationIds.contains(a.id)) {
        return a.copyWith(colorValue: colorValue);
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    _autoSave();
  }
  
  // Rename annotation
  void renameAnnotation(String id, String name) {
    _pushUndoSnapshot();
    final updated = state.annotations.map((a) {
      if (a.id == id) {
        return a.copyWith(name: name);
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    _autoSave();
  }
  
  // Copy single annotation
  void copyAnnotation(String id) {
    final annotation = state.annotations.firstWhere(
      (a) => a.id == id,
      orElse: () => state.annotations.first,
    );
    state = state.copyWith(clipboard: [annotation]);
  }
  
  // Soft delete annotation (mark as deleted)
  void softDeleteAnnotation(String id, {bool broadcast = true}) {
    _pushUndoSnapshot();
    final updated = state.annotations.map((a) {
      if (a.id == id) {
        return a.copyWith(deletedAt: DateTime.now());
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    _autoSave();
    if (broadcast) {
      _broadcastChange(ChangeType.delete, {'id': id});
    }
  }
  
  // Restore soft-deleted annotation
  void restoreAnnotation(String id) {
    _pushUndoSnapshot();
    final updated = state.annotations.map((a) {
      if (a.id == id) {
        return a.copyWith(deletedAt: null);
      }
      return a;
    }).toList();
    state = state.copyWith(annotations: updated);
    _autoSave();
  }
  
  // Get deleted annotations
  List<Annotation> getDeletedAnnotations() {
    return state.annotations.where((a) => a.deletedAt != null).toList();
  }
  
  // Get active (non-deleted) annotations
  List<Annotation> getActiveAnnotations() {
    return state.annotations.where((a) => a.deletedAt == null).toList();
  }
  
  // Permanently delete annotation
  void permanentlyDeleteAnnotation(String id) {
    _pushUndoSnapshot();
    final updated = state.annotations.where((a) => a.id != id).toList();
    state = state.copyWith(annotations: updated);
    _autoSave();
  }

  /// Rotate annotation by [deltaAngle] radians around its geometric center.
  void rotateAnnotation(String id, double deltaAngle) {
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;
    final annotation = state.annotations[index];
    if (annotation.points.isEmpty) return;

    // Compute geometric center
    double sumX = 0, sumY = 0;
    for (final p in annotation.points) {
      sumX += p.dx;
      sumY += p.dy;
    }
    final cx = sumX / annotation.points.length;
    final cy = sumY / annotation.points.length;
    final center = Offset(cx, cy);

    final cosA = math.cos(deltaAngle);
    final sinA = math.sin(deltaAngle);

    final newPoints = annotation.points.map((p) {
      final dx = p.dx - center.dx;
      final dy = p.dy - center.dy;
      return Offset(
        center.dx + dx * cosA - dy * sinA,
        center.dy + dx * sinA + dy * cosA,
      );
    }).toList();

    final newAnnotations = [...state.annotations];
    newAnnotations[index] = annotation.copyWith(points: newPoints);
    state = state.copyWith(annotations: newAnnotations);
    _autoSave();
  }

  // Add Note Branch (Mind-map)
  void addNoteBranch(String parentId) {
    final index = state.annotations.indexWhere((a) => a.id == parentId);
    if (index == -1) return;
    
    final parent = state.annotations[index];
    final parentEnd = parent.points.length >= 2 ? parent.points.last : parent.points[0];
    
    // Position the new branch below the parent
    final childStart = Offset(parentEnd.dx, parentEnd.dy + 60);
    final childEnd = Offset(parentEnd.dx + 100, parentEnd.dy + 60); // draw line to right
    
    final id = const Uuid().v4();
    final childNote = Annotation(
      id: id,
      type: AnnotationType.note,
      points: [childStart, childEnd],
      colorValue: parent.colorValue,
      strokeWidth: parent.strokeWidth,
      name: 'click to enter text',
      isResizable: true,
      parentId: parentId,
    );
    
    _pushUndoSnapshot();
    state = state.copyWith(annotations: [...state.annotations, childNote]);
    _autoSave();
    _broadcastChange(ChangeType.add, childNote.toJson());
  }
  
  // Remove Last Note Branch
  void removeLastNoteBranch(String parentId) {
    final children = state.annotations.where((a) => a.parentId == parentId).toList();
    if (children.isEmpty) return;
    
    final lastChild = children.last;
    permanentlyDeleteAnnotation(lastChild.id);
  }
}
