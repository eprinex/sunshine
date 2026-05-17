import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:sunshine_life_hub/features/annotate/models/drawing_change.dart';
import 'package:sunshine_life_hub/features/annotate/models/active_user.dart';
import 'package:sunshine_life_hub/features/annotate/services/firebase_realtime_service.dart';

class RealtimeSyncState {
  final Map<String, List<ActiveUser>> activeUsersByProject;
  final Map<String, DrawingChange> recentChanges;
  final bool isConnected;
  final int latency;
  final String? currentProjectId;
  final String? currentDrawingId;
  final String? error;
  final DateTime? lastSyncTime;

  const RealtimeSyncState({
    this.activeUsersByProject = const {},
    this.recentChanges = const {},
    this.isConnected = false,
    this.latency = 0,
    this.currentProjectId,
    this.currentDrawingId,
    this.error,
    this.lastSyncTime,
  });

  RealtimeSyncState copyWith({
    Map<String, List<ActiveUser>>? activeUsersByProject,
    Map<String, DrawingChange>? recentChanges,
    bool? isConnected,
    int? latency,
    String? currentProjectId,
    String? currentDrawingId,
    String? error,
    DateTime? lastSyncTime,
  }) {
    return RealtimeSyncState(
      activeUsersByProject: activeUsersByProject ?? this.activeUsersByProject,
      recentChanges: recentChanges ?? this.recentChanges,
      isConnected: isConnected ?? this.isConnected,
      latency: latency ?? this.latency,
      currentProjectId: currentProjectId ?? this.currentProjectId,
      currentDrawingId: currentDrawingId ?? this.currentDrawingId,
      error: error ?? this.error,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
    );
  }

  List<ActiveUser> getActiveUsers(String projectId) {
    return activeUsersByProject[projectId] ?? [];
  }

  int getActiveUserCount(String projectId) {
    return getActiveUsers(projectId).length;
  }

  List<ActiveUser> getOnlineUsers(String projectId) {
    return getActiveUsers(projectId)
        .where((user) => user.status == UserPresenceStatus.online)
        .toList();
  }
}

class RealtimeSyncController extends Notifier<RealtimeSyncState> {
  late final FirebaseRealtimeService _realtimeService;
  late final FirebaseAuth _auth;

  StreamSubscription? _connectionSubscription;
  final Map<String, StreamSubscription<List<ActiveUser>>> _activeUserSubscriptions = {};
  final Map<String, StreamSubscription<DrawingChange>> _drawingChangeSubscriptions = {};
  Timer? _presenceUpdateTimer;

  @override
  RealtimeSyncState build() {
    _realtimeService = FirebaseRealtimeService();
    _auth = FirebaseAuth.instance;
    _initializeDirectConnection();
    _startPresenceUpdates();
    ref.onDispose(() {
      _connectionSubscription?.cancel();
      for (final sub in _activeUserSubscriptions.values) { sub.cancel(); }
      for (final sub in _drawingChangeSubscriptions.values) { sub.cancel(); }
      _presenceUpdateTimer?.cancel();
    });
    return const RealtimeSyncState();
  }

  void _initializeDirectConnection() {
    _connectionSubscription?.cancel();
    _connectionSubscription = FirebaseDatabase.instance
        .ref('.info/connected')
        .onValue
        .listen(
          (event) {
            final connected = event.snapshot.value as bool? ?? false;
            state = state.copyWith(
              isConnected: connected,
              error: connected ? null : state.error,
              lastSyncTime: DateTime.now(),
            );
            if (connected) _onConnectionRestored();
          },
          onError: (error) {
            state = state.copyWith(
              isConnected: false,
              error: 'Bağlantı hatası: ${error.toString()}',
            );
          },
        );
  }

  void _onConnectionRestored() {
    if (state.currentProjectId != null) _updatePresence();
    _restartSubscriptions();
  }

  void _restartSubscriptions() {
    if (state.currentProjectId != null) {
      _subscribeToActiveUsers(state.currentProjectId!);
    }
    if (state.currentDrawingId != null) {
      _subscribeToDrawingChanges(state.currentDrawingId!);
    }
  }

  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      if (state.currentProjectId != null && state.currentProjectId != projectId) {
        await leaveProject();
      }
      state = state.copyWith(currentProjectId: projectId, error: null);
      await _realtimeService.updateUserPresence(
        projectId,
        currentFile: currentFile,
        currentLayer: currentLayer,
      );
      _subscribeToActiveUsers(projectId);
      state = state.copyWith(lastSyncTime: DateTime.now());
    } catch (e) {
      state = state.copyWith(error: 'Projeye katılım hatası: ${e.toString()}');
    }
  }

  Future<void> leaveProject() async {
    try {
      if (state.currentProjectId != null) {
        await _realtimeService.clearUserPresence(state.currentProjectId!);
        _activeUserSubscriptions[state.currentProjectId!]?.cancel();
        _activeUserSubscriptions.remove(state.currentProjectId!);
      }
      state = state.copyWith(
        currentProjectId: null,
        currentDrawingId: null,
        activeUsersByProject: {},
        recentChanges: {},
      );
    } catch (e) {
      state = state.copyWith(error: 'Projeden ayrılma hatası: ${e.toString()}');
    }
  }

  void startWatchingDrawing(String drawingId) {
    if (state.currentDrawingId == drawingId) return;
    if (state.currentDrawingId != null) {
      _drawingChangeSubscriptions[state.currentDrawingId!]?.cancel();
      _drawingChangeSubscriptions.remove(state.currentDrawingId!);
    }
    state = state.copyWith(currentDrawingId: drawingId);
    _subscribeToDrawingChanges(drawingId);
  }

  Future<void> broadcastDrawingChange(Map<String, dynamic> changeData) async {
    if (!state.isConnected) return;
    try {
      final change = DrawingChange.fromJson(changeData);
      await _realtimeService.broadcastDrawingChange(change);
      state = state.copyWith(lastSyncTime: DateTime.now());
    } catch (_) {}
  }

  void _subscribeToActiveUsers(String projectId) {
    _activeUserSubscriptions[projectId]?.cancel();
    _activeUserSubscriptions[projectId] = _realtimeService
        .watchActiveUsers(projectId)
        .listen(
          (activeUsers) {
            final updatedActiveUsers = Map<String, List<ActiveUser>>.from(state.activeUsersByProject);
            updatedActiveUsers[projectId] = activeUsers;
            state = state.copyWith(
              activeUsersByProject: updatedActiveUsers,
              lastSyncTime: DateTime.now(),
            );
          },
        );
  }

  void _subscribeToDrawingChanges(String drawingId) {
    _drawingChangeSubscriptions[drawingId]?.cancel();
    _drawingChangeSubscriptions[drawingId] = _realtimeService
        .watchDrawingChanges(drawingId)
        .listen(
          (change) {
            final currentUser = _auth.currentUser;
            if (currentUser != null && change.userId == currentUser.uid) return;
            final updatedChanges = Map<String, DrawingChange>.from(state.recentChanges);
            updatedChanges[change.id] = change;
            state = state.copyWith(
              recentChanges: updatedChanges,
              lastSyncTime: DateTime.now(),
            );
          },
        );
  }

  void _startPresenceUpdates() {
    _presenceUpdateTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _updatePresence(),
    );
  }

  void _updatePresence() {
    if (state.currentProjectId != null && state.isConnected) {
      _realtimeService.updateUserPresence(state.currentProjectId!);
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  Future<void> reconnect() async {
    try {
      await _realtimeService.goOffline();
      await Future.delayed(const Duration(seconds: 1));
      await _realtimeService.goOnline();
      state = state.copyWith(error: null);
    } catch (e) {
      state = state.copyWith(error: 'Yeniden bağlanma hatası: ${e.toString()}');
    }
  }
}

final realtimeSyncControllerProvider =
    NotifierProvider<RealtimeSyncController, RealtimeSyncState>(RealtimeSyncController.new);

final connectionStatusProvider = Provider<bool>((ref) {
  return ref.watch(realtimeSyncControllerProvider).isConnected;
});
