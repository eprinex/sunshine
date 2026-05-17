import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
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
  final _rtdb = FirebaseDatabase.instance;
  final _folderService = TeamFolderService();
  StreamSubscription? _changesSub;
  StreamSubscription? _usersSub;
  StreamSubscription? _freezeSub;
  StreamSubscription? _connSub;

  @override
  TeamDrawState build() {
    ref.onDispose(() {
      _leaveProject();
    });
    return const TeamDrawState();
  }

  Future<void> joinProject({
    required String teamId,
    required String projectId,
    required TeamRole role,
  }) async {
    _leaveProject();

    state = state.copyWith(
      teamId: teamId,
      projectId: projectId,
      currentRole: role,
    );

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final basePath = 'teams/$teamId/drawings/$projectId';

    final presenceRef = _rtdb.ref('$basePath/activeUsers/${user.uid}');
    await presenceRef.set({
      'displayName': user.displayName ?? 'Bilinmeyen',
      'photoUrl': user.photoURL,
      'joinedAt': ServerValue.timestamp,
      'isDrawing': false,
    });
    presenceRef.onDisconnect().remove();

    _connSub = _rtdb.ref('.info/connected').onValue.listen((event) {
      final connected = event.snapshot.value as bool? ?? false;
      state = state.copyWith(isConnected: connected);
    });

    _usersSub = _rtdb.ref('$basePath/activeUsers').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data == null) {
        state = state.copyWith(activeUsers: []);
        return;
      }
      final map = Map<String, dynamic>.from(data as Map);
      final users = map.entries.map((e) {
        final v = Map<String, dynamic>.from(e.value);
        return ActiveUser(
          userId: e.key,
          displayName: v['displayName'] ?? '',
          photoUrl: v['photoUrl'],
          status: UserPresenceStatus.online,
          lastSeen: DateTime.fromMillisecondsSinceEpoch(
            v['joinedAt'] ?? DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }).toList();
      state = state.copyWith(activeUsers: users);
    });

    _freezeSub = _rtdb.ref('$basePath/frozen').onValue.listen((event) {
      final frozen = event.snapshot.value as bool? ?? false;
      state = state.copyWith(isFrozen: frozen);
    });

    _changesSub = _rtdb
        .ref('$basePath/liveChanges')
        .orderByChild('timestamp')
        .limitToLast(1)
        .onChildAdded
        .listen((event) {
      final data = event.snapshot.value;
      if (data == null) return;
      final changeMap = Map<String, dynamic>.from(data as Map);
      if (changeMap['userId'] == user.uid) return;
      final change = DrawingChange.fromMap(changeMap);
      _applyIncomingChange(change);
    });

    final annots = await _folderService.loadProjectAnnotations(teamId, projectId);
    if (annots.isNotEmpty) {
      _loadAnnotationsToController(annots);
    }
  }

  void _loadAnnotationsToController(List<Map<String, dynamic>> data) {
    final annotations = data.map((m) => Annotation.fromJson(m)).toList();
    final notifier = ref.read(annotateControllerProvider.notifier);
    for (final annotation in annotations) {
      notifier.addExternalAnnotation(annotation);
    }
  }

  void _applyIncomingChange(DrawingChange change) {
    final notifier = ref.read(annotateControllerProvider.notifier);
    final currentState = ref.read(annotateControllerProvider);
    switch (change.type) {
      case ChangeType.add:
        final annotation = Annotation.fromJson(change.data);
        if (currentState.annotations.any((a) => a.id == annotation.id)) return;
        notifier.addExternalAnnotation(annotation);
        break;
      case ChangeType.update:
        final updated = Annotation.fromJson(change.data);
        notifier.replaceAnnotation(updated);
        break;
      case ChangeType.delete:
        final id = change.data['id'] as String?;
        if (id != null) notifier.softDeleteAnnotation(id);
        break;
      case ChangeType.freeze:
      case ChangeType.unfreeze:
        break;
    }
  }

  Future<void> broadcastChange(ChangeType type, Map<String, dynamic> data) async {
    if (state.teamId == null || state.projectId == null) return;
    if (!state.canEdit) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final change = DrawingChange(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      drawingId: state.projectId ?? '',
      type: type,
      data: data,
      userId: user.uid,
      timestamp: DateTime.now(),
    );

    final path = 'teams/${state.teamId}/drawings/${state.projectId}/liveChanges';
    await _rtdb.ref(path).push().set(change.toMap());
  }

  Future<void> setDrawingStatus(bool isDrawing) async {
    if (state.teamId == null || state.projectId == null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final path =
        'teams/${state.teamId}/drawings/${state.projectId}/activeUsers/${user.uid}/isDrawing';
    await _rtdb.ref(path).set(isDrawing);
  }

  Future<void> toggleFreeze() async {
    if (!state.canFreeze) return;
    if (state.teamId == null || state.projectId == null) return;
    final path = 'teams/${state.teamId}/drawings/${state.projectId}/frozen';
    await _rtdb.ref(path).set(!state.isFrozen);
  }

  Future<void> saveAnnotations() async {
    if (state.teamId == null || state.projectId == null) return;
    if (!state.canEdit) return;
    final annotations = ref.read(annotateControllerProvider).annotations;
    final data = annotations.map((a) => a.toJson()).toList();
    await _folderService.saveProjectAnnotations(state.teamId!, state.projectId!, data);
  }

  void _leaveProject() {
    _changesSub?.cancel();
    _usersSub?.cancel();
    _freezeSub?.cancel();
    _connSub?.cancel();

    final user = FirebaseAuth.instance.currentUser;
    if (user != null && state.teamId != null && state.projectId != null) {
      final path =
          'teams/${state.teamId}/drawings/${state.projectId}/activeUsers/${user.uid}';
      _rtdb.ref(path).remove();
    }
  }
}

final teamDrawControllerProvider =
    NotifierProvider<TeamDrawController, TeamDrawState>(TeamDrawController.new);
