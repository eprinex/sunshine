import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';

// State classes
class RealtimeSyncState {
  final Map<String, List<ActiveUser>> activeUsersByProject;
  final Map<String, DrawingChange> recentChanges;
  final bool isConnected;
  final String? currentProjectId;
  final String? currentDrawingId;
  final String? error;
  final DateTime? lastSyncTime;

  const RealtimeSyncState({
    this.activeUsersByProject = const {},
    this.recentChanges = const {},
    this.isConnected = false,
    this.currentProjectId,
    this.currentDrawingId,
    this.error,
    this.lastSyncTime,
  });

  RealtimeSyncState copyWith({
    Map<String, List<ActiveUser>>? activeUsersByProject,
    Map<String, DrawingChange>? recentChanges,
    bool? isConnected,
    String? currentProjectId,
    String? currentDrawingId,
    String? error,
    DateTime? lastSyncTime,
  }) {
    return RealtimeSyncState(
      activeUsersByProject: activeUsersByProject ?? this.activeUsersByProject,
      recentChanges: recentChanges ?? this.recentChanges,
      isConnected: isConnected ?? this.isConnected,
      currentProjectId: currentProjectId ?? this.currentProjectId,
      currentDrawingId: currentDrawingId ?? this.currentDrawingId,
      error: error ?? this.error,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
    );
  }

  // Helper getters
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

// Controller
class RealtimeSyncController extends Notifier<RealtimeSyncState> {
  late final FirebaseRealtimeService _realtimeService;
  late final FirebaseAuth _auth;
  
  // Subscriptions
  StreamSubscription<bool>? _connectionSubscription;
  final Map<String, StreamSubscription<List<ActiveUser>>> _activeUserSubscriptions = {};
  final Map<String, StreamSubscription<DrawingChange>> _drawingChangeSubscriptions = {};
  
  // Timers
  Timer? _presenceUpdateTimer;
  Timer? _syncHealthCheckTimer;

  @override
  RealtimeSyncState build() {
    _realtimeService = FirebaseRealtimeService();
    _auth = FirebaseAuth.instance;
    _initializeConnection();
    _startPresenceUpdates();
    _startSyncHealthCheck();
    ref.onDispose(() {
      _connectionSubscription?.cancel();
      _activeUserSubscriptions.values.forEach((sub) => sub.cancel());
      _drawingChangeSubscriptions.values.forEach((sub) => sub.cancel());
      _presenceUpdateTimer?.cancel();
      _syncHealthCheckTimer?.cancel();
    });
    return const RealtimeSyncState();
  }

  // ─── CONNECTION MANAGEMENT ──────────────────────────────────────────────────

  /// Firebase Realtime Database bağlantısını başlatır
  void _initializeConnection() {
    _connectionSubscription = _realtimeService.connectionState.listen(
      (isConnected) {
        state = state.copyWith(
          isConnected: isConnected,
          error: isConnected ? null : 'Bağlantı kesildi',
        );

        if (isConnected) {
          _onConnectionRestored();
        } else {
          _onConnectionLost();
        }
      },
      onError: (error) {
        state = state.copyWith(
          isConnected: false,
          error: 'Bağlantı hatası: ${error.toString()}',
        );
      },
    );
  }

  /// Bağlantı yeniden kurulduğunda çalışır
  void _onConnectionRestored() {
    // Mevcut proje varsa presence'ı güncelle
    if (state.currentProjectId != null) {
      _updatePresence();
    }
    
    // Aktif subscriptionları yeniden başlat
    _restartSubscriptions();
  }

  /// Bağlantı kesildiğinde çalışır
  void _onConnectionLost() {
    // Offline durumuna geç
    state = state.copyWith(
      activeUsersByProject: {},
      error: 'İnternet bağlantısı kesildi. Yeniden bağlanılıyor...',
    );
  }

  /// Subscriptionları yeniden başlatır
  void _restartSubscriptions() {
    if (state.currentProjectId != null) {
      _subscribeToActiveUsers(state.currentProjectId!);
    }
    
    if (state.currentDrawingId != null) {
      _subscribeToDrawingChanges(state.currentDrawingId!);
    }
  }

  // ─── PROJECT MANAGEMENT ─────────────────────────────────────────────────────

  /// Projeye katılır ve gerçek zamanlı senkronizasyonu başlatır
  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      // Önceki projeyi temizle
      if (state.currentProjectId != null && state.currentProjectId != projectId) {
        await leaveProject();
      }

      state = state.copyWith(currentProjectId: projectId, error: null);

      // Presence güncelle
      await _realtimeService.updateUserPresence(
        projectId,
        currentFile: currentFile,
        currentLayer: currentLayer,
      );

      // Aktif kullanıcıları dinle
      _subscribeToActiveUsers(projectId);

      state = state.copyWith(lastSyncTime: DateTime.now());

    } catch (e) {
      state = state.copyWith(
        error: 'Projeye katılım hatası: ${e.toString()}',
      );
    }
  }

  /// Projeden ayrılır
  Future<void> leaveProject() async {
    try {
      if (state.currentProjectId != null) {
        // Presence temizle
        await _realtimeService.clearUserPresence(state.currentProjectId!);
        
        // Subscriptionları iptal et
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
      state = state.copyWith(
        error: 'Projeden ayrılma hatası: ${e.toString()}',
      );
    }
  }

  /// Kullanıcı aktivitesini günceller
  Future<void> updateUserActivity({
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? cursorPosition,
  }) async {
    if (state.currentProjectId == null || !state.isConnected) return;

    try {
      await _realtimeService.updateUserPresence(
        state.currentProjectId!,
        currentFile: currentFile,
        currentLayer: currentLayer,
        cursorPosition: cursorPosition,
      );

      state = state.copyWith(lastSyncTime: DateTime.now());

    } catch (e) {
      state = state.copyWith(
        error: 'Aktivite güncellenirken hata: ${e.toString()}',
      );
    }
  }

  // ─── DRAWING SYNC ───────────────────────────────────────────────────────────

  /// Çizim değişikliklerini dinlemeye başlar
  void startWatchingDrawing(String drawingId) {
    if (state.currentDrawingId == drawingId) return;

    // Önceki çizimi temizle
    if (state.currentDrawingId != null) {
      _drawingChangeSubscriptions[state.currentDrawingId!]?.cancel();
      _drawingChangeSubscriptions.remove(state.currentDrawingId!);
    }

    state = state.copyWith(currentDrawingId: drawingId);
    _subscribeToDrawingChanges(drawingId);
  }

  /// Çizim değişikliği broadcast eder
  Future<void> broadcastDrawingChange(DrawingChange change) async {
    if (!state.isConnected) {
      state = state.copyWith(error: 'Bağlantı yok, değişiklik gönderilemedi');
      return;
    }

    try {
      await _realtimeService.broadcastDrawingChange(change);
      
      // Local state güncelle
      final updatedChanges = Map<String, DrawingChange>.from(state.recentChanges);
      updatedChanges[change.id] = change;
      
      state = state.copyWith(
        recentChanges: updatedChanges,
        lastSyncTime: DateTime.now(),
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Değişiklik gönderilirken hata: ${e.toString()}',
      );
    }
  }

  // ─── SUBSCRIPTIONS ──────────────────────────────────────────────────────────

  /// Aktif kullanıcıları dinler
  void _subscribeToActiveUsers(String projectId) {
    _activeUserSubscriptions[projectId]?.cancel();
    
    _activeUserSubscriptions[projectId] = _realtimeService
        .watchActiveUsers(projectId)
        .listen(
          (activeUsers) {
            final updatedActiveUsers = Map<String, List<ActiveUser>>.from(
              state.activeUsersByProject
            );
            updatedActiveUsers[projectId] = activeUsers;
            
            state = state.copyWith(
              activeUsersByProject: updatedActiveUsers,
              lastSyncTime: DateTime.now(),
            );
          },
          onError: (error) {
            state = state.copyWith(
              error: 'Aktif kullanıcılar dinlenirken hata: ${error.toString()}',
            );
          },
        );
  }

  /// Çizim değişikliklerini dinler
  void _subscribeToDrawingChanges(String drawingId) {
    _drawingChangeSubscriptions[drawingId]?.cancel();
    
    _drawingChangeSubscriptions[drawingId] = _realtimeService
        .watchDrawingChanges(drawingId)
        .listen(
          (change) {
            // Kendi değişikliklerini filtrele
            final currentUser = _auth.currentUser;
            if (currentUser != null && change.userId == currentUser.uid) {
              return;
            }

            final updatedChanges = Map<String, DrawingChange>.from(state.recentChanges);
            updatedChanges[change.id] = change;
            
            state = state.copyWith(
              recentChanges: updatedChanges,
              lastSyncTime: DateTime.now(),
            );
          },
          onError: (error) {
            state = state.copyWith(
              error: 'Çizim değişiklikleri dinlenirken hata: ${error.toString()}',
            );
          },
        );
  }

  // ─── PRESENCE MANAGEMENT ────────────────────────────────────────────────────

  /// Periyodik presence güncellemelerini başlatır
  void _startPresenceUpdates() {
    _presenceUpdateTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _updatePresence(),
    );
  }

  /// Presence'ı günceller
  void _updatePresence() {
    if (state.currentProjectId != null && state.isConnected) {
      _realtimeService.updateUserPresence(state.currentProjectId!);
    }
  }

  // ─── HEALTH CHECK ───────────────────────────────────────────────────────────

  /// Senkronizasyon sağlık kontrolünü başlatır
  void _startSyncHealthCheck() {
    _syncHealthCheckTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _performHealthCheck(),
    );
  }

  /// Sağlık kontrolü yapar
  void _performHealthCheck() {
    final now = DateTime.now();
    
    // Son senkronizasyon zamanını kontrol et
    if (state.lastSyncTime != null) {
      final timeSinceLastSync = now.difference(state.lastSyncTime!);
      
      if (timeSinceLastSync.inMinutes > 5 && state.isConnected) {
        // 5 dakikadan fazla senkronizasyon yoksa uyarı ver
        state = state.copyWith(
          error: 'Senkronizasyon gecikmesi tespit edildi',
        );
        
        // Yeniden bağlanmayı dene
        _restartSubscriptions();
      }
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Hata temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Manuel yeniden bağlanma
  Future<void> reconnect() async {
    try {
      await _realtimeService.goOffline();
      await Future.delayed(const Duration(seconds: 1));
      await _realtimeService.goOnline();
      
      state = state.copyWith(error: null);
    } catch (e) {
      state = state.copyWith(
        error: 'Yeniden bağlanma hatası: ${e.toString()}',
      );
    }
  }

  /// Senkronizasyon istatistikleri
  Map<String, dynamic> getSyncStats() {
    return {
      'isConnected': state.isConnected,
      'currentProjectId': state.currentProjectId,
      'activeUserCount': state.currentProjectId != null 
          ? getActiveUserCount(state.currentProjectId!) 
          : 0,
      'recentChangeCount': state.recentChanges.length,
      'lastSyncTime': state.lastSyncTime,
      'hasError': state.error != null,
    };
  }

  /// Belirli bir projede aktif kullanıcı sayısını döndürür
  int getActiveUserCount(String projectId) {
    return state.getActiveUserCount(projectId);
  }

  /// Belirli bir projede online kullanıcıları döndürür
  List<ActiveUser> getOnlineUsers(String projectId) {
    return state.getOnlineUsers(projectId);
  }
}

// Providers
final realtimeSyncControllerProvider = 
    NotifierProvider<RealtimeSyncController, RealtimeSyncState>(RealtimeSyncController.new);

// Helper providers
final connectionStatusProvider = Provider<bool>((ref) {
  return ref.watch(realtimeSyncControllerProvider).isConnected;
});

final currentProjectActiveUsersProvider = Provider<List<ActiveUser>>((ref) {
  final state = ref.watch(realtimeSyncControllerProvider);
  if (state.currentProjectId == null) return [];
  return state.getActiveUsers(state.currentProjectId!);
});

final syncStatsProvider = Provider<Map<String, dynamic>>((ref) {
  return ref.read(realtimeSyncControllerProvider.notifier).getSyncStats();
});