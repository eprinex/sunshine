import 'dart:async' show StreamSubscription, unawaited;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/annotate/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_scene_object.dart';

class Canvas3dState {
  final String? teamId;
  final String? projectId;
  final List<Canvas3dSceneObject> objects;
  final String? selectedId;
  final bool isConnected;
  final bool canEdit;

  const Canvas3dState({
    this.teamId,
    this.projectId,
    this.objects = const [],
    this.selectedId,
    this.isConnected = false,
    this.canEdit = true,
  });

  Canvas3dState copyWith({
    String? teamId,
    String? projectId,
    List<Canvas3dSceneObject>? objects,
    String? selectedId,
    bool? isConnected,
    bool? canEdit,
    bool clearSelection = false,
  }) {
    return Canvas3dState(
      teamId: teamId ?? this.teamId,
      projectId: projectId ?? this.projectId,
      objects: objects ?? this.objects,
      selectedId: clearSelection ? null : (selectedId ?? this.selectedId),
      isConnected: isConnected ?? this.isConnected,
      canEdit: canEdit ?? this.canEdit,
    );
  }

  Canvas3dSceneObject? get selected {
    if (selectedId == null) return null;
    for (final o in objects) {
      if (o.id == selectedId) return o;
    }
    return null;
  }
}

class Canvas3dController extends Notifier<Canvas3dState> {
  final _uuid = const Uuid();
  StreamSubscription? _addedSub;
  StreamSubscription? _changedSub;
  StreamSubscription? _removedSub;
  StreamSubscription? _connSub;
  String? _draggingId;

  @override
  Canvas3dState build() {
    ref.onDispose(_disposeListeners);
    return const Canvas3dState();
  }

  void _disposeListeners() {
    _addedSub?.cancel();
    _changedSub?.cancel();
    _removedSub?.cancel();
    _connSub?.cancel();
  }

  Future<void> join({
    required String teamId,
    required String projectId,
    required bool canEdit,
  }) async {
    _disposeListeners();
    state = Canvas3dState(teamId: teamId, projectId: projectId, canEdit: canEdit);

    final path = RealtimeDbPaths.teamDrawingObjects3d(teamId, projectId);
    final ref = firebaseRtdb.ref(path);

    final snap = await ref.get();
    if (snap.exists && snap.value is Map) {
      final map = _deepConvert(snap.value as Map);
      final list = map.values
          .map((v) => Canvas3dSceneObject.fromMap(Map<String, dynamic>.from(v as Map)))
          .toList();
      state = state.copyWith(objects: list);
    }

    _addedSub = ref.onChildAdded.listen((e) {
      final obj = Canvas3dSceneObject.fromMap(_deepConvertMap(e.snapshot.value));
      if (_draggingId == obj.id) return;
      final list = [...state.objects.where((o) => o.id != obj.id), obj];
      state = state.copyWith(objects: list);
    });

    _changedSub = ref.onChildChanged.listen((e) {
      final obj = Canvas3dSceneObject.fromMap(_deepConvertMap(e.snapshot.value));
      if (_draggingId == obj.id) return;
      final list = state.objects.map((o) => o.id == obj.id ? obj : o).toList();
      state = state.copyWith(objects: list);
    });

    _removedSub = ref.onChildRemoved.listen((e) {
      final id = e.snapshot.key;
      if (id == null) return;
      state = state.copyWith(
        objects: state.objects.where((o) => o.id != id).toList(),
        clearSelection: state.selectedId == id,
      );
    });

    _connSub = firebaseRtdb.ref(RealtimeDbPaths.connectionInfo).onValue.listen((e) {
      state = state.copyWith(isConnected: e.snapshot.value == true);
    });
  }

  void leave() {
    _disposeListeners();
    _draggingId = null;
    state = const Canvas3dState();
  }

  Future<void> addObject(String templateId, {double cx = 500, double cy = 500}) async {
    if (!state.canEdit || state.teamId == null || state.projectId == null) return;
    final obj = Canvas3dSceneObject.create(
      id: _uuid.v4(),
      templateId: templateId,
      centerX: cx,
      centerY: cy,
    );
    await _push(obj);
    state = state.copyWith(objects: [...state.objects, obj], selectedId: obj.id);
  }

  void beginDrag(String id) => _draggingId = id;

  void endDrag() {
    final id = _draggingId;
    _draggingId = null;
    if (id == null) return;
    final obj = state.objects.where((o) => o.id == id).firstOrNull;
    if (obj != null) unawaited(_push(obj));
  }

  void patchObject(Canvas3dSceneObject obj) {
    final list = state.objects.map((o) => o.id == obj.id ? obj : o).toList();
    state = state.copyWith(objects: list);
  }

  Future<void> updateObject(Canvas3dSceneObject obj) async {
    if (!state.canEdit || state.teamId == null || state.projectId == null) return;
    patchObject(obj);
    await _push(obj);
  }

  Future<void> deleteSelected() async {
    final id = state.selectedId;
    if (id == null || state.teamId == null || state.projectId == null) return;
    final path = RealtimeDbPaths.teamDrawingObjects3d(state.teamId!, state.projectId!);
    await firebaseRtdb.ref('$path/$id').remove();
    state = state.copyWith(
      objects: state.objects.where((o) => o.id != id).toList(),
      clearSelection: true,
    );
  }

  void select(String? id) => state = state.copyWith(selectedId: id, clearSelection: id == null);

  Future<void> _push(Canvas3dSceneObject obj) async {
    final path = RealtimeDbPaths.teamDrawingObjects3d(state.teamId!, state.projectId!);
    await firebaseRtdb.ref('$path/${obj.id}').set(obj.toMap());
  }

  Map<String, dynamic> _deepConvertMap(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(_deepConvert(value));
    return {};
  }

  Map<String, dynamic> _deepConvert(Map map) {
    return map.map((k, v) {
      if (v is Map) return MapEntry(k.toString(), _deepConvert(v));
      return MapEntry(k.toString(), v);
    });
  }
}

final canvas3dControllerProvider =
    NotifierProvider<Canvas3dController, Canvas3dState>(Canvas3dController.new);
