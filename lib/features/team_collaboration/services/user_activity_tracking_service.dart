import 'dart:async';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';

/// Kullanıcı aktivitelerini gerçek zamanlı takip eden service
/// Hangi kullanıcının hangi dosya/katmanda çalıştığını, cursor pozisyonunu ve aktivitelerini izler
class UserActivityTrackingService {
  static final UserActivityTrackingService _instance = UserActivityTrackingService._internal();
  factory UserActivityTrackingService() => _instance;
  UserActivityTrackingService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Activity tracking state
  String? _currentProjectId;
  String? _currentDrawingId;
  String? _currentFile;
  String? _currentLayer;
  Map<String, dynamic>? _lastCursorPosition;
  
  // Timers and subscriptions
  Timer? _activityUpdateTimer;
  Timer? _presenceHeartbeatTimer;
  final Map<String, StreamSubscription> _subscriptions = {};
  
  // Activity data
  final Map<String, List<ActiveUser>> _projectActiveUsers = {};
  final Map<String, List<ActiveUser>> _drawingActiveUsers = {};
  final Map<String, Map<String, dynamic>> _userCursors = {};
  
  // Stream controllers
  final StreamController<List<ActiveUser>> _projectUsersController = 
      StreamController<List<ActiveUser>>.broadcast();
  final StreamController<List<ActiveUser>> _drawingUsersController = 
      StreamController<List<ActiveUser>>.broadcast();
  final StreamController<Map<String, Map<String, dynamic>>> _cursorsController = 
      StreamController<Map<String, Map<String, dynamic>>>.broadcast();

  // Public streams
  Stream<List<ActiveUser>> get projectActiveUsers => _projectUsersController.stream;
  Stream<List<ActiveUser>> get drawingActiveUsers => _drawingUsersController.stream;
  Stream<Map<String, Map<String, dynamic>>> get userCursors => _cursorsController.stream;

  // Getters
  String? get currentProjectId => _currentProjectId;
  String? get currentDrawingId => _currentDrawingId;
  String? get currentFile => _currentFile;
  String? get currentLayer => _currentLayer;
  Map<String, dynamic>? get lastCursorPosition => _lastCursorPosition;

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// Activity tracking servisini başlatır
  Future<void> initialize() async {
    try {
      // Start presence heartbeat
      _startPresenceHeartbeat();
      
      // Start activity update timer
      _startActivityUpdateTimer();
      
      print('✅ User Activity Tracking Service initialized');
    } catch (e) {
      print('❌ User Activity Tracking Service initialization failed: $e');
      rethrow;
    }
  }

  /// Presence heartbeat'i başlatır
  void _startPresenceHeartbeat() {
    _presenceHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _updatePresenceHeartbeat(),
    );
  }

  /// Activity update timer'ını başlatır
  void _startActivityUpdateTimer() {
    _activityUpdateTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _updateCurrentActivity(),
    );
  }

  // ─── PROJECT ACTIVITY TRACKING ─────────────────────────────────────────────

  /// Projeye katılır ve activity tracking'i başlatır
  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      // Leave previous project if any
      if (_currentProjectId != null && _currentProjectId != projectId) {
        await leaveProject();
      }

      _currentProjectId = projectId;
      _currentFile = currentFile;
      _currentLayer = currentLayer;

      // Update presence in project
      await _updateProjectPresence();
      
      // Start listening to project active users
      await _startListeningToProjectUsers(projectId);
      
      print('📍 Projeye katıldı: $projectId');
    } catch (e) {
      print('❌ Projeye katılım hatası: $e');
      rethrow;
    }
  }

  /// Projeden ayrılır
  Future<void> leaveProject() async {
    try {
      if (_currentProjectId == null) return;

      final user = _auth.currentUser;
      if (user == null) return;

      // Clear presence from project
      final presenceRef = _database.ref(
        RealtimeDbPaths.projectActiveUsers(_currentProjectId!)
      ).child(user.uid);
      
      await presenceRef.remove();

      // Stop listening to project users
      _stopListeningToProjectUsers(_currentProjectId!);

      _currentProjectId = null;
      _currentFile = null;
      _currentLayer = null;
      
      print('📍 Projeden ayrıldı');
    } catch (e) {
      print('❌ Projeden ayrılma hatası: $e');
    }
  }

  /// Proje presence'ını günceller
  Future<void> _updateProjectPresence() async {
    try {
      if (_currentProjectId == null) return;
      
      final user = _auth.currentUser;
      if (user == null) return;

      final presenceRef = _database.ref(
        RealtimeDbPaths.projectActiveUsers(_currentProjectId!)
      ).child(user.uid);

      final presenceData = RealtimeDbStructures.projectActiveUser(
        displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        photoUrl: user.photoURL,
        status: UserPresenceStatus.online.name,
        lastSeen: ServerValue.timestamp as int,
        currentFile: _currentFile,
        currentLayer: _currentLayer,
        cursorPosition: _lastCursorPosition,
        projectId: _currentProjectId!,
      );

      await presenceRef.set(presenceData);
      
      // Set disconnect handler
      await presenceRef.onDisconnect().remove();
      
    } catch (e) {
      print('❌ Proje presence güncelleme hatası: $e');
    }
  }

  /// Proje kullanıcılarını dinlemeye başlar
  Future<void> _startListeningToProjectUsers(String projectId) async {
    try {
      final usersRef = _database.ref(
        RealtimeDbPaths.projectActiveUsers(projectId)
      );

      final subscription = usersRef.onValue.listen(
        (event) {
          final data = event.snapshot.value;
          final activeUsers = <ActiveUser>[];

          if (data != null && data is Map) {
            for (final entry in data.entries) {
              try {
                final userId = entry.key.toString();
                final userData = Map<dynamic, dynamic>.from(entry.value);
                final activeUser = ActiveUser.fromRealtimeDb(userId, userData);
                activeUsers.add(activeUser);
              } catch (e) {
                print('❌ Aktif kullanıcı parse hatası: $e');
              }
            }
          }

          // Sort by last seen (most recent first)
          activeUsers.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
          
          _projectActiveUsers[projectId] = activeUsers;
          _projectUsersController.add(activeUsers);
        },
        onError: (error) {
          print('❌ Proje kullanıcıları dinleme hatası: $error');
        },
      );

      _subscriptions['project_users_$projectId'] = subscription;
    } catch (e) {
      print('❌ Proje kullanıcıları dinleme başlatma hatası: $e');
    }
  }

  /// Proje kullanıcılarını dinlemeyi durdurur
  void _stopListeningToProjectUsers(String projectId) {
    final subscriptionKey = 'project_users_$projectId';
    _subscriptions[subscriptionKey]?.cancel();
    _subscriptions.remove(subscriptionKey);
    _projectActiveUsers.remove(projectId);
  }

  // ─── DRAWING ACTIVITY TRACKING ─────────────────────────────────────────────

  /// Çizim aktivitesini başlatır
  Future<void> startDrawingActivity(String drawingId, {
    String? layerId,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      // Leave previous drawing if any
      if (_currentDrawingId != null && _currentDrawingId != drawingId) {
        await stopDrawingActivity();
      }

      _currentDrawingId = drawingId;
      _currentLayer = layerId;

      // Update presence in drawing
      await _updateDrawingPresence();
      
      // Start listening to drawing active users
      await _startListeningToDrawingUsers(drawingId);
      
      // Start listening to cursor positions
      await _startListeningToCursors(drawingId);
      
      print('🎨 Çizim aktivitesi başlatıldı: $drawingId');
    } catch (e) {
      print('❌ Çizim aktivitesi başlatma hatası: $e');
      rethrow;
    }
  }

  /// Çizim aktivitesini durdurur
  Future<void> stopDrawingActivity() async {
    try {
      if (_currentDrawingId == null) return;

      final user = _auth.currentUser;
      if (user == null) return;

      // Clear presence from drawing
      final presenceRef = _database.ref(
        RealtimeDbPaths.drawingActiveUsers(_currentDrawingId!)
      ).child(user.uid);
      
      await presenceRef.remove();

      // Clear cursor position
      final cursorRef = _database.ref(
        RealtimeDbPaths.drawingCursors(_currentDrawingId!)
      ).child(user.uid);
      
      await cursorRef.remove();

      // Stop listening
      _stopListeningToDrawingUsers(_currentDrawingId!);
      _stopListeningToCursors(_currentDrawingId!);

      _currentDrawingId = null;
      _currentLayer = null;
      
      print('🎨 Çizim aktivitesi durduruldu');
    } catch (e) {
      print('❌ Çizim aktivitesi durdurma hatası: $e');
    }
  }

  /// Çizim presence'ını günceller
  Future<void> _updateDrawingPresence() async {
    try {
      if (_currentDrawingId == null) return;
      
      final user = _auth.currentUser;
      if (user == null) return;

      final presenceRef = _database.ref(
        RealtimeDbPaths.drawingActiveUsers(_currentDrawingId!)
      ).child(user.uid);

      final presenceData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.online.name,
        'lastSeen': ServerValue.timestamp,
        'currentLayer': _currentLayer,
        'drawingId': _currentDrawingId,
      };

      await presenceRef.set(presenceData);
      
      // Set disconnect handler
      await presenceRef.onDisconnect().remove();
      
    } catch (e) {
      print('❌ Çizim presence güncelleme hatası: $e');
    }
  }

  /// Çizim kullanıcılarını dinlemeye başlar
  Future<void> _startListeningToDrawingUsers(String drawingId) async {
    try {
      final usersRef = _database.ref(
        RealtimeDbPaths.drawingActiveUsers(drawingId)
      );

      final subscription = usersRef.onValue.listen(
        (event) {
          final data = event.snapshot.value;
          final activeUsers = <ActiveUser>[];

          if (data != null && data is Map) {
            for (final entry in data.entries) {
              try {
                final userId = entry.key.toString();
                final userData = Map<dynamic, dynamic>.from(entry.value);
                final activeUser = ActiveUser.fromRealtimeDb(userId, userData);
                activeUsers.add(activeUser);
              } catch (e) {
                print('❌ Çizim aktif kullanıcı parse hatası: $e');
              }
            }
          }

          // Sort by last seen (most recent first)
          activeUsers.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
          
          _drawingActiveUsers[drawingId] = activeUsers;
          _drawingUsersController.add(activeUsers);
        },
        onError: (error) {
          print('❌ Çizim kullanıcıları dinleme hatası: $error');
        },
      );

      _subscriptions['drawing_users_$drawingId'] = subscription;
    } catch (e) {
      print('❌ Çizim kullanıcıları dinleme başlatma hatası: $e');
    }
  }

  /// Çizim kullanıcılarını dinlemeyi durdurur
  void _stopListeningToDrawingUsers(String drawingId) {
    final subscriptionKey = 'drawing_users_$drawingId';
    _subscriptions[subscriptionKey]?.cancel();
    _subscriptions.remove(subscriptionKey);
    _drawingActiveUsers.remove(drawingId);
  }

  // ─── CURSOR TRACKING ───────────────────────────────────────────────────────

  /// Cursor pozisyonunu günceller
  Future<void> updateCursorPosition(Map<String, dynamic> position) async {
    try {
      if (_currentDrawingId == null) return;
      
      final user = _auth.currentUser;
      if (user == null) return;

      _lastCursorPosition = position;

      final cursorRef = _database.ref(
        RealtimeDbPaths.drawingCursors(_currentDrawingId!)
      ).child(user.uid);

      final cursorData = {
        'userId': user.uid,
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'position': position,
        'timestamp': ServerValue.timestamp,
        'layerId': _currentLayer,
      };

      await cursorRef.set(cursorData);
      
      // Set disconnect handler
      await cursorRef.onDisconnect().remove();
      
    } catch (e) {
      print('❌ Cursor pozisyon güncelleme hatası: $e');
    }
  }

  /// Cursor pozisyonlarını dinlemeye başlar
  Future<void> _startListeningToCursors(String drawingId) async {
    try {
      final cursorsRef = _database.ref(
        RealtimeDbPaths.drawingCursors(drawingId)
      );

      final subscription = cursorsRef.onValue.listen(
        (event) {
          final data = event.snapshot.value;
          final cursors = <String, Map<String, dynamic>>{};

          if (data != null && data is Map) {
            for (final entry in data.entries) {
              try {
                final userId = entry.key.toString();
                final cursorData = Map<String, dynamic>.from(entry.value);
                cursors[userId] = cursorData;
              } catch (e) {
                print('❌ Cursor parse hatası: $e');
              }
            }
          }

          _userCursors[drawingId] = cursors;
          _cursorsController.add({drawingId: cursors});
        },
        onError: (error) {
          print('❌ Cursor dinleme hatası: $error');
        },
      );

      _subscriptions['cursors_$drawingId'] = subscription;
    } catch (e) {
      print('❌ Cursor dinleme başlatma hatası: $e');
    }
  }

  /// Cursor dinlemeyi durdurur
  void _stopListeningToCursors(String drawingId) {
    final subscriptionKey = 'cursors_$drawingId';
    _subscriptions[subscriptionKey]?.cancel();
    _subscriptions.remove(subscriptionKey);
    _userCursors.remove(drawingId);
  }

  // ─── ACTIVITY UPDATES ──────────────────────────────────────────────────────

  /// Mevcut dosya/katman aktivitesini günceller
  Future<void> updateCurrentActivity({
    String? currentFile,
    String? currentLayer,
  }) async {
    try {
      bool needsUpdate = false;

      if (currentFile != null && currentFile != _currentFile) {
        _currentFile = currentFile;
        needsUpdate = true;
      }

      if (currentLayer != null && currentLayer != _currentLayer) {
        _currentLayer = currentLayer;
        needsUpdate = true;
      }

      if (needsUpdate) {
        // Update project presence
        if (_currentProjectId != null) {
          await _updateProjectPresence();
        }

        // Update drawing presence
        if (_currentDrawingId != null) {
          await _updateDrawingPresence();
        }
      }
    } catch (e) {
      print('❌ Aktivite güncelleme hatası: $e');
    }
  }

  /// Periyodik aktivite güncellemesi
  void _updateCurrentActivity() {
    if (_currentProjectId != null || _currentDrawingId != null) {
      updateCurrentActivity();
    }
  }

  /// Presence heartbeat günceller
  void _updatePresenceHeartbeat() {
    if (_currentProjectId != null) {
      _updateProjectPresence();
    }
    if (_currentDrawingId != null) {
      _updateDrawingPresence();
    }
  }

  // ─── ACTIVITY QUERIES ──────────────────────────────────────────────────────

  /// Proje aktif kullanıcılarını getirir
  List<ActiveUser> getProjectActiveUsers(String projectId) {
    return _projectActiveUsers[projectId] ?? [];
  }

  /// Çizim aktif kullanıcılarını getirir
  List<ActiveUser> getDrawingActiveUsers(String drawingId) {
    return _drawingActiveUsers[drawingId] ?? [];
  }

  /// Çizim cursor pozisyonlarını getirir
  Map<String, dynamic> getDrawingCursors(String drawingId) {
    return _userCursors[drawingId] ?? {};
  }

  /// Kullanıcının mevcut aktivitesini getirir
  Map<String, dynamic> getCurrentUserActivity() {
    final user = _auth.currentUser;
    return {
      'userId': user?.uid,
      'displayName': user?.displayName,
      'currentProjectId': _currentProjectId,
      'currentDrawingId': _currentDrawingId,
      'currentFile': _currentFile,
      'currentLayer': _currentLayer,
      'lastCursorPosition': _lastCursorPosition,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  /// Belirli bir kullanıcının aktivitesini getirir
  Map<String, dynamic>? getUserActivity(String userId, String projectId) {
    final activeUsers = getProjectActiveUsers(projectId);
    final user = activeUsers.where((u) => u.userId == userId).firstOrNull;
    
    if (user == null) return null;

    return {
      'userId': user.userId,
      'displayName': user.displayName,
      'status': user.status.name,
      'currentFile': user.currentFile,
      'currentLayer': user.currentLayer,
      'cursorPosition': user.cursorPosition,
      'lastSeen': user.lastSeen.toIso8601String(),
    };
  }

  /// Proje aktivite özetini getirir
  Map<String, dynamic> getProjectActivitySummary(String projectId) {
    final activeUsers = getProjectActiveUsers(projectId);
    final onlineUsers = activeUsers.where((u) => u.status == UserPresenceStatus.online).toList();
    
    // Group by current file
    final fileActivity = <String, List<ActiveUser>>{};
    for (final user in onlineUsers) {
      if (user.currentFile != null) {
        fileActivity.putIfAbsent(user.currentFile!, () => []).add(user);
      }
    }

    // Group by current layer
    final layerActivity = <String, List<ActiveUser>>{};
    for (final user in onlineUsers) {
      if (user.currentLayer != null) {
        layerActivity.putIfAbsent(user.currentLayer!, () => []).add(user);
      }
    }

    return {
      'projectId': projectId,
      'totalUsers': activeUsers.length,
      'onlineUsers': onlineUsers.length,
      'fileActivity': fileActivity.map((file, users) => MapEntry(
        file, 
        users.map((u) => {
          'userId': u.userId,
          'displayName': u.displayName,
        }).toList()
      )),
      'layerActivity': layerActivity.map((layer, users) => MapEntry(
        layer, 
        users.map((u) => {
          'userId': u.userId,
          'displayName': u.displayName,
        }).toList()
      )),
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Servisi dispose eder
  void dispose() {
    _activityUpdateTimer?.cancel();
    _presenceHeartbeatTimer?.cancel();
    
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();

    _projectUsersController.close();
    _drawingUsersController.close();
    _cursorsController.close();

    _projectActiveUsers.clear();
    _drawingActiveUsers.clear();
    _userCursors.clear();

    _currentProjectId = null;
    _currentDrawingId = null;
    _currentFile = null;
    _currentLayer = null;
    _lastCursorPosition = null;
  }

  /// Bağlantı durumunu kontrol eder
  Future<bool> checkConnection() async {
    try {
      final connectedRef = _database.ref('.info/connected');
      final snapshot = await connectedRef.get();
      return snapshot.value as bool? ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Activity tracking istatistiklerini getirir
  Map<String, dynamic> getActivityStats() {
    return {
      'currentProjectId': _currentProjectId,
      'currentDrawingId': _currentDrawingId,
      'currentFile': _currentFile,
      'currentLayer': _currentLayer,
      'hasLastCursorPosition': _lastCursorPosition != null,
      'activeSubscriptions': _subscriptions.length,
      'trackedProjects': _projectActiveUsers.length,
      'trackedDrawings': _drawingActiveUsers.length,
      'trackedCursors': _userCursors.length,
      'isTimersActive': _activityUpdateTimer?.isActive == true && _presenceHeartbeatTimer?.isActive == true,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}