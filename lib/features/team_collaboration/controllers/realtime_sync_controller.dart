import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_element.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';

// State classes
class RealtimeSyncState {
  final Map<String, List<ActiveUser>> activeUsersByProject;
  final Map<String, DrawingChange> recentChanges;
  final List<DrawingElement> pendingElements; // Realtime intermediate elements
  final bool isConnected;
  final int latency; // ms
  final double fps; // frames per second
  final String? currentProjectId;
  final String? currentDrawingId;
  final String? error;
  final DateTime? lastSyncTime;

  const RealtimeSyncState({
    this.activeUsersByProject = const {},
    this.recentChanges = const {},
    this.pendingElements = const [],
    this.isConnected = false,
    this.latency = 0,
    this.fps = 60.0,
    this.currentProjectId,
    this.currentDrawingId,
    this.error,
    this.lastSyncTime,
  });

  RealtimeSyncState copyWith({
    Map<String, List<ActiveUser>>? activeUsersByProject,
    Map<String, DrawingChange>? recentChanges,
    List<DrawingElement>? pendingElements,
    bool? isConnected,
    int? latency,
    double? fps,
    String? currentProjectId,
    String? currentDrawingId,
    String? error,
    DateTime? lastSyncTime,
  }) {
    return RealtimeSyncState(
      activeUsersByProject: activeUsersByProject ?? this.activeUsersByProject,
      recentChanges: recentChanges ?? this.recentChanges,
      pendingElements: pendingElements ?? this.pendingElements,
      isConnected: isConnected ?? this.isConnected,
      latency: latency ?? this.latency,
      fps: fps ?? this.fps,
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
  StreamSubscription? _connectionSubscription;
  final Map<String, StreamSubscription<List<ActiveUser>>> _activeUserSubscriptions = {};
  final Map<String, StreamSubscription<DrawingChange>> _drawingChangeSubscriptions = {};
  
  // Timers
  Timer? _presenceUpdateTimer;

  @override
  RealtimeSyncState build() {
    _realtimeService = FirebaseRealtimeService();
    _auth = FirebaseAuth.instance;
    
    // Initialize connection monitoring directly via Firebase Database
    _initializeDirectConnection();
    _startPresenceUpdates();
    
    ref.onDispose(() {
      _connectionSubscription?.cancel();
      _activeUserSubscriptions.values.forEach((sub) => sub.cancel());
      _drawingChangeSubscriptions.values.forEach((sub) => sub.cancel());
      _presenceUpdateTimer?.cancel();
    });
    return const RealtimeSyncState();
  }

  // ─── CONNECTION MANAGEMENT ──────────────────────────────────────────────────

  /// Firebase Realtime Database bağlantısını doğrudan izler
  void _initializeDirectConnection() {
    _connectionSubscription?.cancel();
    
    // .info/connected referansını doğrudan dinle
    _connectionSubscription = FirebaseDatabase.instance
        .ref('.info/connected')
        .onValue
        .listen(
          (event) {
            final connected = event.snapshot.value as bool? ?? false;
            print('🔌 Firebase bağlantı durumu: ${connected ? "BAĞLI" : "BAĞLANTI YOK"}');
            
            state = state.copyWith(
              isConnected: connected,
              error: connected ? null : state.error,
              lastSyncTime: DateTime.now(),
            );

            if (connected) {
              _onConnectionRestored();
            }
          },
          onError: (error) {
            print('❌ Bağlantı dinleme hatası: $error');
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
      // Sessiz hata — presence güncellemesi kritik değil
      print('⚠️ Aktivite güncellenirken hata: $e');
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
  Future<void> broadcastDrawingChange(Map<String, dynamic> changeData) async {
    if (!state.isConnected) {
      print('⚠️ Bağlantı yok, broadcast atlanıyor');
      return;
    }

    try {
      final change = DrawingChange.fromJson(changeData);
      await _realtimeService.broadcastDrawingChange(change);
      
      state = state.copyWith(
        lastSyncTime: DateTime.now(),
      );

    } catch (e) {
      print('⚠️ Broadcast hatası (tolere edildi): $e');
    }
  }

  /// Realtime sync başlatır
  Future<void> startRealtimeSync(String drawingId) async {
    try {
      state = state.copyWith(currentDrawingId: drawingId);
      _subscribeToDrawingChanges(drawingId);
      
      // Performance monitoring başlat
      _startPerformanceMonitoring();
      
    } catch (e) {
      state = state.copyWith(
        error: 'Realtime sync başlatma hatası: ${e.toString()}',
      );
    }
  }

  /// Performance monitoring başlatır
  void _startPerformanceMonitoring() {
    Timer.periodic(const Duration(seconds: 1), (timer) {
      // Check if controller is still active
      try {
        if (state == null) {
          timer.cancel();
          return;
        }
      } catch (e) {
        timer.cancel();
        return;
      }
      
      // FPS ve latency hesapla (basit implementasyon)
      final now = DateTime.now();
      final latency = state.lastSyncTime != null 
          ? now.difference(state.lastSyncTime!).inMilliseconds
          : 0;
      
      state = state.copyWith(
        latency: latency.clamp(0, 1000),
        fps: state.isConnected ? 60.0 : 0.0,
      );
    });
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
            print('⚠️ Aktif kullanıcılar dinlenirken hata: $error');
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
            print('⚠️ Çizim değişiklikleri dinlenirken hata: $error');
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