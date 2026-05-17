import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/annotate/models/active_user.dart';
import 'package:sunshine_life_hub/features/annotate/models/drawing_change.dart';

class FirebaseRealtimeService {
  static final FirebaseRealtimeService _instance = FirebaseRealtimeService._internal();
  factory FirebaseRealtimeService() => _instance;
  FirebaseRealtimeService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();
  Stream<bool> get connectionState => _connectionController.stream;

  final Map<String, StreamSubscription> _subscriptions = {};

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Future<void> initialize() async {
    try {
      _database.ref('.info/connected').onValue.listen((event) {
        final connected = event.snapshot.value as bool? ?? false;
        _isConnected = connected;
        _connectionController.add(connected);
        if (connected) _onConnected();
      });
      _database.setPersistenceEnabled(true);
      _database.setPersistenceCacheSizeBytes(10000000);
    } catch (e) {
      _connectionController.add(false);
    }
  }

  void _onConnected() {
    final user = _auth.currentUser;
    if (user != null) _updateGlobalPresence(user);
  }

  Future<void> goOffline() async {
    try { await _database.goOffline(); } catch (_) {}
  }

  Future<void> goOnline() async {
    try { await _database.goOnline(); } catch (_) {}
  }

  Future<void> _updateGlobalPresence(User user) async {
    try {
      final presenceRef = _database.ref('presence/${user.uid}');
      final onlineData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.online.name,
        'lastSeen': ServerValue.timestamp,
      };
      final offlineData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.offline.name,
        'lastSeen': ServerValue.timestamp,
      };
      await presenceRef.set(onlineData);
      await presenceRef.onDisconnect().set(offlineData);
    } catch (_) {}
  }

  Future<void> updateUserPresence(
    String projectId, {
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? cursorPosition,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final presenceRef = _database.ref('projects/$projectId/activeUsers/${user.uid}');
      final presenceData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.online.name,
        'lastSeen': ServerValue.timestamp,
        'currentFile': currentFile,
        'currentLayer': currentLayer,
        'cursorPosition': cursorPosition,
        'projectId': projectId,
      };
      await presenceRef.set(presenceData);
      await presenceRef.onDisconnect().remove();
    } catch (_) {}
  }

  Future<void> clearUserPresence(String projectId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final presenceRef = _database.ref('projects/$projectId/activeUsers/${user.uid}');
      await presenceRef.remove();
    } catch (_) {}
  }

  Stream<List<ActiveUser>> watchActiveUsers(String projectId) {
    final controller = StreamController<List<ActiveUser>>();
    try {
      final activeUsersRef = _database.ref('projects/$projectId/activeUsers');
      final subscription = activeUsersRef.onValue.listen(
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
          controller.add(activeUsers);
        },
        onError: (error) => controller.addError(error),
      );
      final subscriptionKey = 'activeUsers_$projectId';
      _subscriptions[subscriptionKey]?.cancel();
      _subscriptions[subscriptionKey] = subscription;
      controller.onCancel = () {
        subscription.cancel();
        _subscriptions.remove(subscriptionKey);
      };
    } catch (e) {
      controller.addError(e);
    }
    return controller.stream;
  }

  Future<void> broadcastDrawingChange(DrawingChange change) async {
    try {
      final changesRef = _database.ref('drawings/${change.drawingId}/liveChanges');
      await changesRef.push().set(change.toRealtimeDb());
      _cleanupOldChanges(change.drawingId);
    } catch (e) {
      rethrow;
    }
  }

  Stream<DrawingChange> watchDrawingChanges(String drawingId) {
    final controller = StreamController<DrawingChange>();
    try {
      final changesRef = _database.ref('drawings/$drawingId/liveChanges');
      final subscription = changesRef.orderByKey().limitToLast(1).onChildAdded.listen(
        (event) {
          try {
            final data = event.snapshot.value;
            if (data != null && data is Map) {
              final changeData = Map<dynamic, dynamic>.from(data);
              final change = DrawingChange.fromRealtimeDb(event.snapshot.key!, changeData);
              controller.add(change);
            }
          } catch (_) {}
        },
        onError: (error) => controller.addError(error),
      );
      final subscriptionKey = 'drawingChanges_$drawingId';
      _subscriptions[subscriptionKey]?.cancel();
      _subscriptions[subscriptionKey] = subscription;
      controller.onCancel = () {
        subscription.cancel();
        _subscriptions.remove(subscriptionKey);
      };
    } catch (e) {
      controller.addError(e);
    }
    return controller.stream;
  }

  Future<void> _cleanupOldChanges(String drawingId) async {
    try {
      final changesRef = _database.ref('drawings/$drawingId/liveChanges');
      final snapshot = await changesRef.orderByKey().limitToLast(100).get();
      if (snapshot.exists) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        final keys = data.keys.toList();
        if (keys.isNotEmpty) {
          final oldestKey = keys.first;
          final allSnapshot = await changesRef.get();
          if (allSnapshot.exists) {
            final allData = allSnapshot.value as Map<dynamic, dynamic>;
            final allKeys = allData.keys.toList()..sort();
            for (final key in allKeys) {
              if (key.toString().compareTo(oldestKey.toString()) < 0) {
                await changesRef.child(key.toString()).remove();
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> sendSignalingMessage(String roomId, Map<String, dynamic> message) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
      final signalingRef = _database.ref('webrtc/signaling/$roomId');
      final messageData = {
        ...message,
        'senderId': user.uid,
        'timestamp': ServerValue.timestamp,
      };
      await signalingRef.push().set(messageData);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> joinWebRTCRoom(String roomId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final participantRef = _database.ref('webrtc/rooms/$roomId/participants/${user.uid}');
      final participantData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'joinedAt': ServerValue.timestamp,
      };
      await participantRef.set(participantData);
      await participantRef.onDisconnect().remove();
    } catch (_) {}
  }

  Future<void> leaveWebRTCRoom(String roomId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final participantRef = _database.ref('webrtc/rooms/$roomId/participants/${user.uid}');
      await participantRef.remove();
    } catch (_) {}
  }

  Future<Duration> measureLatency() async {
    try {
      final startTime = DateTime.now();
      final testRef = _database.ref('test/ping/${_auth.currentUser?.uid}');
      await testRef.set({'timestamp': ServerValue.timestamp});
      return DateTime.now().difference(startTime);
    } catch (_) {
      return const Duration(milliseconds: 9999);
    }
  }

  void dispose() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _connectionController.close();
  }
}
