import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/models/active_user.dart';
import 'package:sunshine_life_hub/features/annotate/services/user_activity_tracking_service.dart';

class UserActivityState {
  final String? currentProjectId;
  final String? currentDrawingId;
  final String? currentFile;
  final String? currentLayer;
  final Map<String, dynamic>? lastCursorPosition;
  final List<ActiveUser> projectActiveUsers;
  final List<ActiveUser> drawingActiveUsers;
  final Map<String, Map<String, dynamic>> userCursors;
  final bool isTracking;
  final String? error;
  final DateTime? lastUpdated;

  const UserActivityState({
    this.currentProjectId,
    this.currentDrawingId,
    this.currentFile,
    this.currentLayer,
    this.lastCursorPosition,
    this.projectActiveUsers = const [],
    this.drawingActiveUsers = const [],
    this.userCursors = const {},
    this.isTracking = false,
    this.error,
    this.lastUpdated,
  });

  UserActivityState copyWith({
    String? currentProjectId,
    String? currentDrawingId,
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? lastCursorPosition,
    List<ActiveUser>? projectActiveUsers,
    List<ActiveUser>? drawingActiveUsers,
    Map<String, Map<String, dynamic>>? userCursors,
    bool? isTracking,
    String? error,
    DateTime? lastUpdated,
  }) {
    return UserActivityState(
      currentProjectId: currentProjectId ?? this.currentProjectId,
      currentDrawingId: currentDrawingId ?? this.currentDrawingId,
      currentFile: currentFile ?? this.currentFile,
      currentLayer: currentLayer ?? this.currentLayer,
      lastCursorPosition: lastCursorPosition ?? this.lastCursorPosition,
      projectActiveUsers: projectActiveUsers ?? this.projectActiveUsers,
      drawingActiveUsers: drawingActiveUsers ?? this.drawingActiveUsers,
      userCursors: userCursors ?? this.userCursors,
      isTracking: isTracking ?? this.isTracking,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  int get projectActiveUserCount => projectActiveUsers.length;
  int get drawingActiveUserCount => drawingActiveUsers.length;

  List<ActiveUser> get onlineProjectUsers => projectActiveUsers
      .where((user) => user.status == UserPresenceStatus.online)
      .toList();

  List<ActiveUser> get onlineDrawingUsers => drawingActiveUsers
      .where((user) => user.status == UserPresenceStatus.online)
      .toList();

  Map<String, List<ActiveUser>> get usersByFile {
    final result = <String, List<ActiveUser>>{};
    for (final user in onlineProjectUsers) {
      if (user.currentFile != null) {
        result.putIfAbsent(user.currentFile!, () => []).add(user);
      }
    }
    return result;
  }

  Map<String, List<ActiveUser>> get usersByLayer {
    final result = <String, List<ActiveUser>>{};
    for (final user in onlineDrawingUsers) {
      if (user.currentLayer != null) {
        result.putIfAbsent(user.currentLayer!, () => []).add(user);
      }
    }
    return result;
  }
}

class UserActivityController extends Notifier<UserActivityState> {
  late final UserActivityTrackingService _trackingService;

  StreamSubscription<List<ActiveUser>>? _projectUsersSubscription;
  StreamSubscription<List<ActiveUser>>? _drawingUsersSubscription;
  StreamSubscription<Map<String, Map<String, dynamic>>>? _cursorsSubscription;

  @override
  UserActivityState build() {
    _trackingService = ref.watch(userActivityTrackingServiceProvider);
    Future.microtask(() {
      _initializeService();
      _setupStreamListeners();
    });
    ref.onDispose(() {
      _projectUsersSubscription?.cancel();
      _drawingUsersSubscription?.cancel();
      _cursorsSubscription?.cancel();
      _trackingService.dispose();
    });
    return const UserActivityState();
  }

  Future<void> _initializeService() async {
    try {
      await _trackingService.initialize();
      state = state.copyWith(isTracking: true, lastUpdated: DateTime.now());
    } catch (e) {
      state = state.copyWith(
        error: 'Activity tracking başlatılamadı: ${e.toString()}',
        isTracking: false,
        lastUpdated: DateTime.now(),
      );
    }
  }

  void _setupStreamListeners() {
    _projectUsersSubscription = _trackingService.projectActiveUsers.listen(
      (users) {
        state = state.copyWith(projectActiveUsers: users, lastUpdated: DateTime.now());
      },
    );
    _drawingUsersSubscription = _trackingService.drawingActiveUsers.listen(
      (users) {
        state = state.copyWith(drawingActiveUsers: users, lastUpdated: DateTime.now());
      },
    );
    _cursorsSubscription = _trackingService.userCursors.listen(
      (cursors) {
        state = state.copyWith(userCursors: cursors, lastUpdated: DateTime.now());
      },
    );
  }

  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      state = state.copyWith(error: null);
      await _trackingService.joinProject(projectId, currentFile: currentFile, currentLayer: currentLayer);
      state = state.copyWith(
        currentProjectId: projectId,
        currentFile: currentFile,
        currentLayer: currentLayer,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(error: 'Projeye katılım hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> leaveProject() async {
    try {
      await _trackingService.leaveProject();
      state = state.copyWith(
        currentProjectId: null,
        currentFile: null,
        currentLayer: null,
        projectActiveUsers: [],
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(error: 'Projeden ayrılma hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> startDrawingActivity(String drawingId, {String? layerId}) async {
    try {
      state = state.copyWith(error: null);
      await _trackingService.startDrawingActivity(drawingId, layerId: layerId);
      state = state.copyWith(
        currentDrawingId: drawingId,
        currentLayer: layerId,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(error: 'Çizim aktivitesi başlatma hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> stopDrawingActivity() async {
    try {
      await _trackingService.stopDrawingActivity();
      state = state.copyWith(
        currentDrawingId: null,
        currentLayer: null,
        drawingActiveUsers: [],
        userCursors: {},
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(error: 'Çizim aktivitesi durdurma hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> updateCursorPosition(Map<String, dynamic> position) async {
    try {
      await _trackingService.updateCursorPosition(position);
      state = state.copyWith(lastCursorPosition: position, lastUpdated: DateTime.now());
    } catch (_) {}
  }

  Map<String, dynamic> getCurrentUserActivity() {
    return _trackingService.getCurrentUserActivity();
  }

  Map<String, dynamic> getProjectActivitySummary() {
    if (state.currentProjectId == null) return {};
    return _trackingService.getProjectActivitySummary(state.currentProjectId!);
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}

final userActivityTrackingServiceProvider = Provider<UserActivityTrackingService>((ref) {
  return UserActivityTrackingService();
});

final userActivityControllerProvider =
    NotifierProvider<UserActivityController, UserActivityState>(UserActivityController.new);

final annotateProjectActiveUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).projectActiveUsers;
});

final annotateOnlineProjectUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).onlineProjectUsers;
});

final usersByFileProvider = Provider<Map<String, List<ActiveUser>>>((ref) {
  return ref.watch(userActivityControllerProvider).usersByFile;
});

final usersByLayerProvider = Provider<Map<String, List<ActiveUser>>>((ref) {
  return ref.watch(userActivityControllerProvider).usersByLayer;
});

final userCursorsProvider = Provider<Map<String, Map<String, dynamic>>>((ref) {
  return ref.watch(userActivityControllerProvider).userCursors;
});
