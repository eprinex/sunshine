import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/user_activity_tracking_service.dart';

// State classes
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

  // Helper getters
  int get projectActiveUserCount => projectActiveUsers.length;
  int get drawingActiveUserCount => drawingActiveUsers.length;
  
  List<ActiveUser> get activeUsers => projectActiveUsers; // Compatibility
  Map<String, Map<String, dynamic>> get activeCursors => userCursors; // Compatibility
  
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

// Controller
class UserActivityController extends Notifier<UserActivityState> {
  late final UserActivityTrackingService _trackingService;
  late final FirebaseAuth _auth;
  
  // Stream subscriptions
  StreamSubscription<List<ActiveUser>>? _projectUsersSubscription;
  StreamSubscription<List<ActiveUser>>? _drawingUsersSubscription;
  StreamSubscription<Map<String, Map<String, dynamic>>>? _cursorsSubscription;

  @override
  UserActivityState build() {
    _trackingService = ref.watch(userActivityTrackingServiceProvider);
    _auth = FirebaseAuth.instance;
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

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// Servisi initialize eder
  Future<void> _initializeService() async {
    try {
      await _trackingService.initialize();
      state = state.copyWith(
        isTracking: true,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Activity tracking başlatılamadı: ${e.toString()}',
        isTracking: false,
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Stream listener'ları kurar
  void _setupStreamListeners() {
    // Project active users stream
    _projectUsersSubscription = _trackingService.projectActiveUsers.listen(
      (users) {
        state = state.copyWith(
          projectActiveUsers: users,
          lastUpdated: DateTime.now(),
        );
      },
      onError: (error) {
        state = state.copyWith(
          error: 'Proje kullanıcıları dinleme hatası: ${error.toString()}',
          lastUpdated: DateTime.now(),
        );
      },
    );

    // Drawing active users stream
    _drawingUsersSubscription = _trackingService.drawingActiveUsers.listen(
      (users) {
        state = state.copyWith(
          drawingActiveUsers: users,
          lastUpdated: DateTime.now(),
        );
      },
      onError: (error) {
        state = state.copyWith(
          error: 'Çizim kullanıcıları dinleme hatası: ${error.toString()}',
          lastUpdated: DateTime.now(),
        );
      },
    );

    // User cursors stream
    _cursorsSubscription = _trackingService.userCursors.listen(
      (cursors) {
        state = state.copyWith(
          userCursors: cursors,
          lastUpdated: DateTime.now(),
        );
      },
      onError: (error) {
        state = state.copyWith(
          error: 'Cursor dinleme hatası: ${error.toString()}',
          lastUpdated: DateTime.now(),
        );
      },
    );
  }

  // ─── PROJECT ACTIVITY ──────────────────────────────────────────────────────

  /// Projeye katılır ve activity tracking başlatır
  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      state = state.copyWith(error: null);

      await _trackingService.joinProject(
        projectId,
        currentFile: currentFile,
        currentLayer: currentLayer,
      );

      state = state.copyWith(
        currentProjectId: projectId,
        currentFile: currentFile,
        currentLayer: currentLayer,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Projeye katılım hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Projeden ayrılır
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
      state = state.copyWith(
        error: 'Projeden ayrılma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── DRAWING ACTIVITY ──────────────────────────────────────────────────────

  /// Presence tracking başlatır
  Future<void> startPresenceTracking(String drawingId) async {
    try {
      await startDrawingActivity(drawingId);
    } catch (e) {
      state = state.copyWith(
        error: 'Presence tracking başlatma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Çizim aktivitesini başlatır
  Future<void> startDrawingActivity(String drawingId, {
    String? layerId,
  }) async {
    try {
      state = state.copyWith(error: null);

      await _trackingService.startDrawingActivity(
        drawingId,
        layerId: layerId,
      );

      state = state.copyWith(
        currentDrawingId: drawingId,
        currentLayer: layerId,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Çizim aktivitesi başlatma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Çizim aktivitesini durdurur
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
      state = state.copyWith(
        error: 'Çizim aktivitesi durdurma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── ACTIVITY UPDATES ──────────────────────────────────────────────────────

  /// Mevcut dosya aktivitesini günceller
  Future<void> updateCurrentFile(String? fileName) async {
    try {
      await _trackingService.updateCurrentActivity(currentFile: fileName);

      state = state.copyWith(
        currentFile: fileName,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Dosya aktivitesi güncelleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Mevcut katman aktivitesini günceller
  Future<void> updateCurrentLayer(String? layerId) async {
    try {
      await _trackingService.updateCurrentActivity(currentLayer: layerId);

      state = state.copyWith(
        currentLayer: layerId,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Katman aktivitesi güncelleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Cursor pozisyonunu günceller
  Future<void> updateCursorPosition(Map<String, dynamic> position) async {
    try {
      await _trackingService.updateCursorPosition(position);

      state = state.copyWith(
        lastCursorPosition: position,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Cursor pozisyon güncelleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Genel aktivite güncellemesi
  Future<void> updateActivity({
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? cursorPosition,
  }) async {
    try {
      // Update tracking service
      await _trackingService.updateCurrentActivity(
        currentFile: currentFile,
        currentLayer: currentLayer,
      );

      // Update cursor if provided
      if (cursorPosition != null) {
        await _trackingService.updateCursorPosition(cursorPosition);
      }

      // Update state
      state = state.copyWith(
        currentFile: currentFile ?? state.currentFile,
        currentLayer: currentLayer ?? state.currentLayer,
        lastCursorPosition: cursorPosition ?? state.lastCursorPosition,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Aktivite güncelleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── QUERY METHODS ──────────────────────────────────────────────────────────

  /// Belirli bir dosyada çalışan kullanıcıları getirir
  List<ActiveUser> getUsersWorkingOnFile(String fileName) {
    return state.onlineProjectUsers
        .where((user) => user.currentFile == fileName)
        .toList();
  }

  /// Belirli bir katmanda çalışan kullanıcıları getirir
  List<ActiveUser> getUsersWorkingOnLayer(String layerId) {
    return state.onlineDrawingUsers
        .where((user) => user.currentLayer == layerId)
        .toList();
  }

  /// Kullanıcının mevcut aktivitesini getirir
  Map<String, dynamic> getCurrentUserActivity() {
    return _trackingService.getCurrentUserActivity();
  }

  /// Proje aktivite özetini getirir
  Map<String, dynamic> getProjectActivitySummary() {
    if (state.currentProjectId == null) return {};
    return _trackingService.getProjectActivitySummary(state.currentProjectId!);
  }

  /// Belirli bir kullanıcının aktivitesini getirir
  Map<String, dynamic>? getUserActivity(String userId) {
    if (state.currentProjectId == null) return null;
    return _trackingService.getUserActivity(userId, state.currentProjectId!);
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Bağlantı durumunu kontrol eder
  Future<bool> checkConnection() async {
    return await _trackingService.checkConnection();
  }

  /// Activity tracking istatistiklerini getirir
  Map<String, dynamic> getActivityStats() {
    return _trackingService.getActivityStats();
  }

  /// Servisi yeniden başlatır
  Future<void> restart() async {
    try {
      // Dispose current service
      _trackingService.dispose();
      
      // Reinitialize
      await _initializeService();
      
      // Rejoin current project if any
      if (state.currentProjectId != null) {
        await joinProject(
          state.currentProjectId!,
          currentFile: state.currentFile,
          currentLayer: state.currentLayer,
        );
      }

      // Restart drawing activity if any
      if (state.currentDrawingId != null) {
        await startDrawingActivity(
          state.currentDrawingId!,
          layerId: state.currentLayer,
        );
      }

    } catch (e) {
      state = state.copyWith(
        error: 'Servis yeniden başlatma hatası: ${e.toString()}',
        isTracking: false,
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'state': {
        'currentProjectId': state.currentProjectId,
        'currentDrawingId': state.currentDrawingId,
        'currentFile': state.currentFile,
        'currentLayer': state.currentLayer,
        'hasLastCursorPosition': state.lastCursorPosition != null,
        'projectActiveUserCount': state.projectActiveUserCount,
        'drawingActiveUserCount': state.drawingActiveUserCount,
        'isTracking': state.isTracking,
        'error': state.error,
        'lastUpdated': state.lastUpdated?.toIso8601String(),
      },
      'service': _trackingService.getActivityStats(),
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}

// Providers
final userActivityTrackingServiceProvider = Provider<UserActivityTrackingService>((ref) {
  return UserActivityTrackingService();
});

final userActivityControllerProvider = 
    NotifierProvider<UserActivityController, UserActivityState>(UserActivityController.new);

// Helper providers
final currentProjectActiveUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).projectActiveUsers;
});

final currentDrawingActiveUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).drawingActiveUsers;
});

final onlineProjectUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).onlineProjectUsers;
});

final onlineDrawingUsersProvider = Provider<List<ActiveUser>>((ref) {
  return ref.watch(userActivityControllerProvider).onlineDrawingUsers;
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

final activityTrackingStatusProvider = Provider<bool>((ref) {
  return ref.watch(userActivityControllerProvider).isTracking;
});

final currentUserActivityProvider = Provider<Map<String, dynamic>>((ref) {
  return ref.read(userActivityControllerProvider.notifier).getCurrentUserActivity();
});

final projectActivitySummaryProvider = Provider<Map<String, dynamic>>((ref) {
  return ref.read(userActivityControllerProvider.notifier).getProjectActivitySummary();
});