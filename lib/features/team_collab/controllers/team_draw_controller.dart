import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/annotate/canvas_sheet_constants.dart';
import 'package:sunshine_life_hub/features/annotate/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/models/drawing_change.dart';
import 'package:sunshine_life_hub/features/annotate/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';

class TeamDrawState {
  final String? teamId;
  final String? projectId;
  final TeamRole? currentRole;
  final bool isFrozen;
  final List<ActiveUser> activeUsers;
  final bool isConnected;
  final String? error;

  const TeamDrawState({
    this.teamId,
    this.projectId,
    this.currentRole,
    this.isFrozen = false,
    this.activeUsers = const [],
    this.isConnected = false,
    this.error,
  });

  TeamDrawState copyWith({
    String? teamId,
    String? projectId,
    TeamRole? currentRole,
    bool? isFrozen,
    List<ActiveUser>? activeUsers,
    bool? isConnected,
    String? error,
    bool clearError = false,
  }) {
    return TeamDrawState(
      teamId: teamId ?? this.teamId,
      projectId: projectId ?? this.projectId,
      currentRole: currentRole ?? this.currentRole,
      isFrozen: isFrozen ?? this.isFrozen,
      activeUsers: activeUsers ?? this.activeUsers,
      isConnected: isConnected ?? this.isConnected,
      error: clearError ? null : (error ?? this.error),
    );
  }

  bool get canEdit {
    if (isFrozen) return false;
    if (currentRole == null) return false;
    return currentRole == TeamRole.captain || currentRole == TeamRole.senior;
  }

  bool get canFreeze => currentRole == TeamRole.captain;
  bool get isViewOnly => !canEdit;
}

class TeamDrawController extends Notifier<TeamDrawState> {
  final _folderService = TeamFolderService();
  StreamSubscription? _annAddedSub;
  StreamSubscription? _annChangedSub;
  StreamSubscription? _delAddedSub;
  StreamSubscription? _usersSub;
  StreamSubscription? _freezeSub;
  StreamSubscription? _connSub;
  bool _initialLoadDone = false;

  @override
  TeamDrawState build() {
    ref.onDispose(() {
      _leaveProject(resetState: false);
    });
    return const TeamDrawState();
  }

  Future<void> joinProject({
    required String teamId,
    required String projectId,
    required TeamRole role,
  }) async {
    _leaveProject(resetState: false);
    _initialLoadDone = false;

    state = state.copyWith(
      teamId: teamId,
      projectId: projectId,
      currentRole: role,
    );

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final rtdb = firebaseRtdb;
    final activeUsersPath =
        RealtimeDbPaths.teamDrawingActiveUsers(teamId, projectId);
    final annotationsPath =
        RealtimeDbPaths.teamDrawingAnnotations(teamId, projectId);
    final deletionsPath =
        RealtimeDbPaths.teamDrawingDeletions(teamId, projectId);
    final frozenPath = RealtimeDbPaths.teamDrawingFrozen(teamId, projectId);
    final legacyLiveChangesPath =
        RealtimeDbPaths.teamDrawingLiveChanges(teamId, projectId);

    // One-time cleanup: legacy append-only liveChanges path is obsolete and
    // can hold thousands of stale entries from older clients, causing ANR.
    unawaited(rtdb.ref(legacyLiveChangesPath).remove());

    // Presence
    final presenceRef = rtdb.ref('$activeUsersPath/${user.uid}');
    await presenceRef.set({
      'displayName': user.displayName ?? 'Bilinmeyen',
      'photoUrl': user.photoURL,
      'joinedAt': ServerValue.timestamp,
      'isDrawing': false,
    });
    presenceRef.onDisconnect().remove();

    _connSub = rtdb.ref('.info/connected').onValue.listen((event) {
      final connected = event.snapshot.value as bool? ?? false;
      state = state.copyWith(isConnected: connected);
    });

    _usersSub = rtdb.ref(activeUsersPath).onValue.listen((event) {
      final data = event.snapshot.value;
      if (data == null) {
        state = state.copyWith(activeUsers: []);
        return;
      }
      final map = _deepConvert(data as Map);
      final users = map.entries.map((e) {
        final v = e.value is Map
            ? Map<String, dynamic>.from(e.value as Map)
            : <String, dynamic>{};
        return ActiveUser(
          userId: e.key,
          displayName: v['displayName']?.toString() ?? '',
          photoUrl: v['photoUrl']?.toString(),
          status: UserPresenceStatus.online,
          lastSeen: DateTime.fromMillisecondsSinceEpoch(
            (v['joinedAt'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }).toList();
      state = state.copyWith(activeUsers: users);
    });

    _freezeSub = rtdb.ref(frozenPath).onValue.listen((event) {
      final frozen = event.snapshot.value as bool? ?? false;
      state = state.copyWith(isFrozen: frozen);
    });

    // ---- INITIAL ANNOTATION LOAD ----
    // 1) Pull persisted annotations from Firestore
    final firestoreAnnots =
        await _folderService.loadProjectAnnotations(teamId, projectId);
    final byId = <String, Annotation>{};
    for (final m in firestoreAnnots) {
      try {
        final a = Annotation.fromJson(Map<String, dynamic>.from(m));
        byId[a.id] = a;
      } catch (_) {}
    }

    // 2) Overlay in-flight RTDB annotation snapshots (latest state per id)
    try {
      final annSnap = await rtdb.ref(annotationsPath).get();
      if (annSnap.value is Map) {
        final entries = _deepConvert(annSnap.value as Map);
        for (final entry in entries.entries) {
          if (entry.value is! Map) continue;
          final m = Map<String, dynamic>.from(entry.value as Map);
          m.removeWhere((k, _) => k.startsWith('_'));
          try {
            final a = Annotation.fromJson(m);
            byId[a.id] = a;
          } catch (_) {}
        }
      }
    } catch (_) {}

    // 3) Apply deletions
    try {
      final delSnap = await rtdb.ref(deletionsPath).get();
      if (delSnap.value is Map) {
        final delMap = _deepConvert(delSnap.value as Map);
        for (final id in delMap.keys) {
          final existing = byId[id];
          if (existing != null && existing.deletedAt == null) {
            byId[id] = existing.copyWith(deletedAt: DateTime.now());
          }
        }
      }
    } catch (_) {}

    final initialAnnotations =
        _migrateLegacyTeamCanvasCoords(byId.values.toList());
    ref
        .read(annotateControllerProvider.notifier)
        .setExternalAnnotations(initialAnnotations);

    _initialLoadDone = true;

    // ---- LISTEN FOR LIVE CHANGES (per-annotation overwrite) ----
    final annRef = rtdb.ref(annotationsPath);
    _annAddedSub = annRef.onChildAdded.listen((event) {
      if (!_initialLoadDone) return; // ignore initial replay
      _applyAnnotationSnapshot(event.snapshot.key, event.snapshot.value);
    });
    _annChangedSub = annRef.onChildChanged.listen((event) {
      _applyAnnotationSnapshot(event.snapshot.key, event.snapshot.value);
    });

    final delRef = rtdb.ref(deletionsPath);
    _delAddedSub = delRef.onChildAdded.listen((event) {
      final id = event.snapshot.key;
      if (id == null) return;
      _applyDeletion(id);
    });
  }

  void _applyAnnotationSnapshot(String? id, Object? value) {
    if (id == null || value is! Map) return;
    final raw = _deepConvert(value);
    final senderId = raw['_userId']?.toString();
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (senderId != null && senderId == currentUid) return; // skip echo
    raw.removeWhere((k, _) => k.startsWith('_'));
    try {
      final annotation = Annotation.fromJson(raw);
      final notifier = ref.read(annotateControllerProvider.notifier);
      final state = ref.read(annotateControllerProvider);
      if (state.annotations.any((a) => a.id == annotation.id)) {
        notifier.replaceAnnotation(annotation);
      } else {
        notifier.addExternalAnnotation(annotation);
      }
    } catch (_) {}
  }

  void _applyDeletion(String annotationId) {
    final notifier = ref.read(annotateControllerProvider.notifier);
    final state = ref.read(annotateControllerProvider);
    final target = state.annotations
        .where((a) => a.id == annotationId && a.deletedAt == null)
        .firstOrNull;
    if (target == null) return;
    notifier.softDeleteAnnotation(annotationId, broadcast: false);
  }

  /// Broadcast an annotation change. For ADD/UPDATE we use a per-annotation
  /// path that gets overwritten (no append-only growth). For DELETE we write
  /// to a deletions node.
  Future<void> broadcastChange(
      ChangeType type, Map<String, dynamic> data) async {
    if (state.teamId == null || state.projectId == null) return;
    if (!state.canEdit) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final teamId = state.teamId!;
    final projectId = state.projectId!;
    final rtdb = firebaseRtdb;

    switch (type) {
      case ChangeType.add:
      case ChangeType.update:
        final id = data['id']?.toString();
        if (id == null || id.isEmpty) return;
        final payload = Map<String, dynamic>.from(data);
        payload['_userId'] = user.uid;
        payload['_ts'] = ServerValue.timestamp;
        await rtdb
            .ref('${RealtimeDbPaths.teamDrawingAnnotations(teamId, projectId)}/$id')
            .set(payload);
        break;
      case ChangeType.delete:
        final id = data['id']?.toString();
        if (id == null || id.isEmpty) return;
        await rtdb
            .ref('${RealtimeDbPaths.teamDrawingDeletions(teamId, projectId)}/$id')
            .set({
          'userId': user.uid,
          'ts': ServerValue.timestamp,
        });
        break;
      case ChangeType.freeze:
      case ChangeType.unfreeze:
        break;
    }
  }

  Future<void> setDrawingStatus(bool isDrawing) async {
    if (state.teamId == null || state.projectId == null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final path =
        '${RealtimeDbPaths.teamDrawingActiveUsers(state.teamId!, state.projectId!)}/${user.uid}/isDrawing';
    await firebaseRtdb.ref(path).set(isDrawing);
  }

  Future<void> toggleFreeze() async {
    if (!state.canFreeze) return;
    if (state.teamId == null || state.projectId == null) return;
    final path =
        RealtimeDbPaths.teamDrawingFrozen(state.teamId!, state.projectId!);
    await firebaseRtdb.ref(path).set(!state.isFrozen);
  }

  Future<void> saveAnnotations() async {
    if (state.teamId == null || state.projectId == null) return;
    if (!state.canEdit) return;
    final annotations = ref.read(annotateControllerProvider).annotations;
    final data = annotations.map((a) => a.toJson()).toList();
    await _folderService.saveProjectAnnotations(
        state.teamId!, state.projectId!, data);
  }

  void leaveProject() {
    _leaveProject();
  }

  void _leaveProject({bool resetState = true}) {
    _annAddedSub?.cancel();
    _annChangedSub?.cancel();
    _delAddedSub?.cancel();
    _usersSub?.cancel();
    _freezeSub?.cancel();
    _connSub?.cancel();
    _annAddedSub = null;
    _annChangedSub = null;
    _delAddedSub = null;
    _usersSub = null;
    _freezeSub = null;
    _connSub = null;
    _initialLoadDone = false;

    final user = FirebaseAuth.instance.currentUser;
    if (user != null && state.teamId != null && state.projectId != null) {
      final path =
          '${RealtimeDbPaths.teamDrawingActiveUsers(state.teamId!, state.projectId!)}/${user.uid}';
      firebaseRtdb.ref(path).remove();
    }

    if (resetState) {
      state = const TeamDrawState();
    }
  }

  static Map<String, dynamic> _deepConvert(Map src) {
    return src.map((k, v) {
      if (v is Map) return MapEntry(k.toString(), _deepConvert(v));
      if (v is List) return MapEntry(k.toString(), _deepConvertList(v));
      return MapEntry(k.toString(), v);
    });
  }

  static List<dynamic> _deepConvertList(List src) {
    return src.map((v) {
      if (v is Map) return _deepConvert(v);
      if (v is List) return _deepConvertList(v);
      return v;
    }).toList();
  }
}

List<Annotation> _migrateLegacyTeamCanvasCoords(List<Annotation> list) {
  if (list.isEmpty) return list;
  var maxC = 0.0;
  for (final a in list) {
    for (final p in a.points) {
      maxC = math.max(maxC, math.max(p.dx.abs(), p.dy.abs()));
    }
  }
  if (maxC <= kTeamCanvasSheetSize * 1.01) return list;
  final s = kTeamCanvasSheetSize / maxC;
  return list
      .map(
        (a) => a.copyWith(
          points: a.points.map((p) => Offset(p.dx * s, p.dy * s)).toList(),
        ),
      )
      .toList();
}

final teamDrawControllerProvider =
    NotifierProvider<TeamDrawController, TeamDrawState>(TeamDrawController.new);
