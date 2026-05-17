import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/annotate/models/active_user.dart';
import 'package:sunshine_life_hub/features/annotate/config/firebase_schema.dart';

class UserActivityTrackingService {
  static final UserActivityTrackingService _instance = UserActivityTrackingService._internal();
  factory UserActivityTrackingService() => _instance;
  UserActivityTrackingService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _currentProjectId;
  String? _currentDrawingId;
  String? _currentFile;
  String? _currentLayer;
  Map<String, dynamic>? _lastCursorPosition;

  Timer? _activityUpdateTimer;
  Timer? _presenceHeartbeatTimer;
  final Map<String, StreamSubscription> _subscriptions = {};

  final Map<String, List<ActiveUser>> _projectActiveUsers = {};
  final Map<String, List<ActiveUser>> _drawingActiveUsers = {};
  final Map<String, Map<String, dynamic>> _userCursors = {};

  final StreamController<List<ActiveUser>> _projectUsersController =
      StreamController<List<ActiveUser>>.broadcast();
  final StreamController<List<ActiveUser>> _drawingUsersController =
      StreamController<List<ActiveUser>>.broadcast();
  final StreamController<Map<String, Map<String, dynamic>>> _cursorsController =
      StreamController<Map<String, Map<String, dynamic>>>.broadcast();

  Stream<List<ActiveUser>> get projectActiveUsers => _projectUsersController.stream;
  Stream<List<ActiveUser>> get drawingActiveUsers => _drawingUsersController.stream;
  Stream<Map<String, Map<String, dynamic>>> get userCursors => _cursorsController.stream;

  Future<void> initialize() async {
    _startPresenceHeartbeat();
    _startActivityUpdateTimer();
  }

  void _startPresenceHeartbeat() {
    _presenceHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _updatePresenceHeartbeat(),
    );
  }

  void _startActivityUpdateTimer() {
    _activityUpdateTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _updateCurrentActivity(),
    );
  }

  Future<void> joinProject(String projectId, {
    String? currentFile,
    String? currentLayer,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
    if (_currentProjectId != null && _currentProjectId != projectId) {
      await leaveProject();
    }
    _currentProjectId = projectId;
    _currentFile = currentFile;
    _currentLayer = currentLayer;
    await _updateProjectPresence();
    await _startListeningToProjectUsers(projectId);
  }

  Future<void> leaveProject() async {
    if (_currentProjectId == null) return;
    final user = _auth.currentUser;
    if (user == null) return;
    final presenceRef = _database.ref(
      RealtimeDbPaths.projectActiveUsers(_currentProjectId!),
    ).child(user.uid);
    await presenceRef.remove();
    _stopListeningToProjectUsers(_currentProjectId!);
    _currentProjectId = null;
    _currentFile = null;
    _currentLayer = null;
  }

  Future<void> _updateProjectPresence() async {
    if (_currentProjectId == null) return;
    final user = _auth.currentUser;
    if (user == null) return;
    final presenceRef = _database.ref(
      RealtimeDbPaths.projectActiveUsers(_currentProjectId!),
    ).child(user.uid);
    final presenceData = RealtimeDbStructures.projectActiveUser(
      displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
      photoUrl: user.photoURL,
      status: UserPresenceStatus.online.name,
      lastSeen: ServerValue.timestamp,
      currentFile: _currentFile,
      currentLayer: _currentLayer,
      cursorPosition: _lastCursorPosition,
      projectId: _currentProjectId!,
    );
    await presenceRef.set(presenceData);
    await presenceRef.onDisconnect().remove();
  }

  Future<void> _startListeningToProjectUsers(String projectId) async {
    final usersRef = _database.ref(RealtimeDbPaths.projectActiveUsers(projectId));
    final subscription = usersRef.onValue.listen(
      (event) {
        final data = event.snapshot.value;
        final activeUsers = <ActiveUser>[];
        if (data != null && data is Map) {
          for (final entry in data.entries) {
            try {
              final userId = entry.key.toString();
              final userData = Map<dynamic, dynamic>.from(entry.value);
              activeUsers.add(ActiveUser.fromRealtimeDb(userId, userData));
            } catch (_) {}
          }
        }
        activeUsers.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
        _projectActiveUsers[projectId] = activeUsers;
        _projectUsersController.add(activeUsers);
      },
    );
    _subscriptions['project_users_$projectId'] = subscription;
  }

  void _stopListeningToProjectUsers(String projectId) {
    _subscriptions['project_users_$projectId']?.cancel();
    _subscriptions.remove('project_users_$projectId');
    _projectActiveUsers.remove(projectId);
  }

  Future<void> startDrawingActivity(String drawingId, {String? layerId}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
    if (_currentDrawingId != null && _currentDrawingId != drawingId) {
      await stopDrawingActivity();
    }
    _currentDrawingId = drawingId;
    _currentLayer = layerId;
    await _updateDrawingPresence();
    await _startListeningToDrawingUsers(drawingId);
    await _startListeningToCursors(drawingId);
  }

  Future<void> stopDrawingActivity() async {
    if (_currentDrawingId == null) return;
    final user = _auth.currentUser;
    if (user == null) return;
    final presenceRef = _database.ref(
      RealtimeDbPaths.drawingActiveUsers(_currentDrawingId!),
    ).child(user.uid);
    await presenceRef.remove();
    final cursorRef = _database.ref(
      RealtimeDbPaths.drawingCursors(_currentDrawingId!),
    ).child(user.uid);
    await cursorRef.remove();
    _stopListeningToDrawingUsers(_currentDrawingId!);
    _stopListeningToCursors(_currentDrawingId!);
    _currentDrawingId = null;
    _currentLayer = null;
  }

  Future<void> _updateDrawingPresence() async {
    if (_currentDrawingId == null) return;
    final user = _auth.currentUser;
    if (user == null) return;
    final presenceRef = _database.ref(
      RealtimeDbPaths.drawingActiveUsers(_currentDrawingId!),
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
    await presenceRef.onDisconnect().remove();
  }

  Future<void> _startListeningToDrawingUsers(String drawingId) async {
    final usersRef = _database.ref(RealtimeDbPaths.drawingActiveUsers(drawingId));
    final subscription = usersRef.onValue.listen(
      (event) {
        final data = event.snapshot.value;
        final activeUsers = <ActiveUser>[];
        if (data != null && data is Map) {
          for (final entry in data.entries) {
            try {
              final userId = entry.key.toString();
              final userData = Map<dynamic, dynamic>.from(entry.value);
              activeUsers.add(ActiveUser.fromRealtimeDb(userId, userData));
            } catch (_) {}
          }
        }
        activeUsers.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
        _drawingActiveUsers[drawingId] = activeUsers;
        _drawingUsersController.add(activeUsers);
      },
    );
    _subscriptions['drawing_users_$drawingId'] = subscription;
  }

  void _stopListeningToDrawingUsers(String drawingId) {
    _subscriptions['drawing_users_$drawingId']?.cancel();
    _subscriptions.remove('drawing_users_$drawingId');
    _drawingActiveUsers.remove(drawingId);
  }

  Future<void> updateCursorPosition(Map<String, dynamic> position) async {
    if (_currentDrawingId == null) return;
    final user = _auth.currentUser;
    if (user == null) return;
    _lastCursorPosition = position;
    final cursorRef = _database.ref(
      RealtimeDbPaths.drawingCursors(_currentDrawingId!),
    ).child(user.uid);
    final cursorData = {
      'userId': user.uid,
      'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
      'position': position,
      'timestamp': ServerValue.timestamp,
      'layerId': _currentLayer,
    };
    await cursorRef.set(cursorData);
    await cursorRef.onDisconnect().remove();
  }

  Future<void> _startListeningToCursors(String drawingId) async {
    final cursorsRef = _database.ref(RealtimeDbPaths.drawingCursors(drawingId));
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
            } catch (_) {}
          }
        }
        _userCursors[drawingId] = cursors;
        _cursorsController.add({drawingId: cursors});
      },
    );
    _subscriptions['cursors_$drawingId'] = subscription;
  }

  void _stopListeningToCursors(String drawingId) {
    _subscriptions['cursors_$drawingId']?.cancel();
    _subscriptions.remove('cursors_$drawingId');
    _userCursors.remove(drawingId);
  }

  Future<void> updateCurrentActivity({
    String? currentFile,
    String? currentLayer,
  }) async {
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
      if (_currentProjectId != null) await _updateProjectPresence();
      if (_currentDrawingId != null) await _updateDrawingPresence();
    }
  }

  void _updateCurrentActivity() {
    if (_currentProjectId != null || _currentDrawingId != null) {
      updateCurrentActivity();
    }
  }

  void _updatePresenceHeartbeat() {
    if (_currentProjectId != null) _updateProjectPresence();
    if (_currentDrawingId != null) _updateDrawingPresence();
  }

  List<ActiveUser> getProjectActiveUsers(String projectId) {
    return _projectActiveUsers[projectId] ?? [];
  }

  List<ActiveUser> getDrawingActiveUsers(String drawingId) {
    return _drawingActiveUsers[drawingId] ?? [];
  }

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

  Map<String, dynamic> getProjectActivitySummary(String projectId) {
    final activeUsers = getProjectActiveUsers(projectId);
    final onlineUsers = activeUsers.where((u) => u.status == UserPresenceStatus.online).toList();
    return {
      'projectId': projectId,
      'totalUsers': activeUsers.length,
      'onlineUsers': onlineUsers.length,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  Future<bool> checkConnection() async {
    try {
      final connectedRef = _database.ref('.info/connected');
      final snapshot = await connectedRef.get();
      return snapshot.value as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> getActivityStats() {
    return {
      'currentProjectId': _currentProjectId,
      'currentDrawingId': _currentDrawingId,
      'activeSubscriptions': _subscriptions.length,
      'trackedProjects': _projectActiveUsers.length,
      'trackedDrawings': _drawingActiveUsers.length,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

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
}
