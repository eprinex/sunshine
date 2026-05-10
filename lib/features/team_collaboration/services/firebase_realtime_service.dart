import 'dart:async';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';

/// Firebase Realtime Database servisi
/// <100ms gecikme hedefi için optimize edilmiş gerçek zamanlı senkronizasyon
class FirebaseRealtimeService {
  static final FirebaseRealtimeService _instance = FirebaseRealtimeService._internal();
  factory FirebaseRealtimeService() => _instance;
  FirebaseRealtimeService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Connection state management
  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();
  Stream<bool> get connectionState => _connectionController.stream;
  
  // Subscriptions for cleanup
  final Map<String, StreamSubscription> _subscriptions = {};
  
  // Connection status
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  // ─── CONNECTION MANAGEMENT ──────────────────────────────────────────────────

  /// Servisi başlatır ve bağlantı durumunu izler
  Future<void> initialize() async {
    try {
      // Connection state listener
      _database.ref('.info/connected').onValue.listen((event) {
        final connected = event.snapshot.value as bool? ?? false;
        _isConnected = connected;
        _connectionController.add(connected);
        
        if (connected) {
          _onConnected();
        } else {
          _onDisconnected();
        }
      });

      // Persistence ayarları      // Offline capabilities
      _database.setPersistenceEnabled(true);
      _database.setPersistenceCacheSizeBytes(10000000); // 10MB cache

    } catch (e) {
      print('Firebase Realtime Service başlatılamadı: $e');
      _connectionController.add(false);
    }
  }

  /// Bağlantı kurulduğunda çalışır
  void _onConnected() {
    print('Firebase Realtime Database bağlantısı kuruldu');
    
    // Presence güncelle
    final user = _auth.currentUser;
    if (user != null) {
      _updateGlobalPresence(user);
    }
  }

  /// Bağlantı kesildiğinde çalışır
  void _onDisconnected() {
    print('Firebase Realtime Database bağlantısı kesildi');
  }

  /// Offline moda geç
  Future<void> goOffline() async {
    try {
      await _database.goOffline();
    } catch (e) {
      print('Offline moda geçilemedi: $e');
    }
  }

  /// Online moda geç
  Future<void> goOnline() async {
    try {
      await _database.goOnline();
    } catch (e) {
      print('Online moda geçilemedi: $e');
    }
  }

  // ─── PRESENCE MANAGEMENT ────────────────────────────────────────────────────

  /// Kullanıcının global presence'ını günceller
  Future<void> _updateGlobalPresence(User user) async {
    try {
      final presenceRef = _database.ref('presence/${user.uid}');
      
      // Online durumu
      final onlineData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.online.name,
        'lastSeen': ServerValue.timestamp,
      };

      // Offline durumu (bağlantı kesildiğinde otomatik)
      final offlineData = {
        'displayName': user.displayName ?? 'Bilinmeyen Kullanıcı',
        'photoUrl': user.photoURL,
        'status': UserPresenceStatus.offline.name,
        'lastSeen': ServerValue.timestamp,
      };

      // Online olduğunda set et
      await presenceRef.set(onlineData);
      
      // Bağlantı kesildiğinde offline yap
      await presenceRef.onDisconnect().set(offlineData);

    } catch (e) {
      print('Global presence güncellenemedi: $e');
    }
  }

  /// Proje bazlı kullanıcı presence'ını günceller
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

      // Online durumu set et
      await presenceRef.set(presenceData);
      
      // Bağlantı kesildiğinde temizle
      await presenceRef.onDisconnect().remove();

    } catch (e) {
      print('Proje presence güncellenemedi: $e');
    }
  }

  /// Kullanıcı presence'ını temizler
  Future<void> clearUserPresence(String projectId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final presenceRef = _database.ref('projects/$projectId/activeUsers/${user.uid}');
      await presenceRef.remove();

    } catch (e) {
      print('Presence temizlenemedi: $e');
    }
  }

  /// Aktif kullanıcıları dinler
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
                final activeUser = ActiveUser.fromRealtimeDb(userId, userData);
                activeUsers.add(activeUser);
              } catch (e) {
                print('Aktif kullanıcı parse edilemedi: $e');
              }
            }
          }

          // Son görülme zamanına göre sırala (en yeni önce)
          activeUsers.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
          
          controller.add(activeUsers);
        },
        onError: (error) {
          print('Aktif kullanıcılar dinlenirken hata: $error');
          controller.addError(error);
        },
      );

      // Subscription'ı kaydet
      final subscriptionKey = 'activeUsers_$projectId';
      _subscriptions[subscriptionKey]?.cancel();
      _subscriptions[subscriptionKey] = subscription;

      // Controller kapandığında subscription'ı iptal et
      controller.onCancel = () {
        subscription.cancel();
        _subscriptions.remove(subscriptionKey);
      };

    } catch (e) {
      print('Aktif kullanıcılar dinlenemedi: $e');
      controller.addError(e);
    }

    return controller.stream;
  }

  // ─── DRAWING SYNC ───────────────────────────────────────────────────────────

  /// Çizim değişikliğini broadcast eder
  Future<void> broadcastDrawingChange(DrawingChange change) async {
    try {
      final changesRef = _database.ref('drawings/${change.drawingId}/liveChanges');
      
      // Değişikliği ekle
      await changesRef.push().set(change.toRealtimeDb());
      
      // Eski değişiklikleri temizle (son 100 değişikliği tut)
      _cleanupOldChanges(change.drawingId);

    } catch (e) {
      print('Çizim değişikliği broadcast edilemedi: $e');
      rethrow;
    }
  }

  /// Çizim değişikliklerini dinler
  Stream<DrawingChange> watchDrawingChanges(String drawingId) {
    final controller = StreamController<DrawingChange>();
    
    try {
      final changesRef = _database.ref('drawings/$drawingId/liveChanges');
      
      // Sadece yeni eklenen değişiklikleri dinle
      final subscription = changesRef.orderByKey().limitToLast(1).onChildAdded.listen(
        (event) {
          try {
            final data = event.snapshot.value;
            if (data != null && data is Map) {
              final changeData = Map<dynamic, dynamic>.from(data);
              final change = DrawingChange.fromRealtimeDb(event.snapshot.key!, changeData);
              controller.add(change);
            }
          } catch (e) {
            print('Çizim değişikliği parse edilemedi: $e');
          }
        },
        onError: (error) {
          print('Çizim değişiklikleri dinlenirken hata: $error');
          controller.addError(error);
        },
      );

      // Subscription'ı kaydet
      final subscriptionKey = 'drawingChanges_$drawingId';
      _subscriptions[subscriptionKey]?.cancel();
      _subscriptions[subscriptionKey] = subscription;

      // Controller kapandığında subscription'ı iptal et
      controller.onCancel = () {
        subscription.cancel();
        _subscriptions.remove(subscriptionKey);
      };

    } catch (e) {
      print('Çizim değişiklikleri dinlenemedi: $e');
      controller.addError(e);
    }

    return controller.stream;
  }

  /// Eski değişiklikleri temizler (performans için)
  Future<void> _cleanupOldChanges(String drawingId) async {
    try {
      final changesRef = _database.ref('drawings/$drawingId/liveChanges');
      
      // Son 100 değişikliği al
      final snapshot = await changesRef.orderByKey().limitToLast(100).get();
      
      if (snapshot.exists) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        final keys = data.keys.toList();
        
        // İlk key'i bul (en eski)
        if (keys.isNotEmpty) {
          final oldestKey = keys.first;
          
          // Eski değişiklikleri sil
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
    } catch (e) {
      print('Eski değişiklikler temizlenemedi: $e');
    }
  }

  // ─── WEBRTC SIGNALING ───────────────────────────────────────────────────────

  /// WebRTC signaling mesajı gönderir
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
      print('Signaling mesajı gönderilemedi: $e');
      rethrow;
    }
  }

  /// WebRTC signaling mesajlarını dinler
  Stream<Map<String, dynamic>> watchSignalingMessages(String roomId) {
    final controller = StreamController<Map<String, dynamic>>();
    
    try {
      final signalingRef = _database.ref('webrtc/signaling/$roomId');
      
      final subscription = signalingRef.onChildAdded.listen(
        (event) {
          try {
            final data = event.snapshot.value;
            if (data != null && data is Map) {
              final messageData = Map<String, dynamic>.from(data);
              messageData['id'] = event.snapshot.key;
              controller.add(messageData);
            }
          } catch (e) {
            print('Signaling mesajı parse edilemedi: $e');
          }
        },
        onError: (error) {
          print('Signaling mesajları dinlenirken hata: $error');
          controller.addError(error);
        },
      );

      // Subscription'ı kaydet
      final subscriptionKey = 'signaling_$roomId';
      _subscriptions[subscriptionKey]?.cancel();
      _subscriptions[subscriptionKey] = subscription;

      // Controller kapandığında subscription'ı iptal et
      controller.onCancel = () {
        subscription.cancel();
        _subscriptions.remove(subscriptionKey);
      };

    } catch (e) {
      print('Signaling mesajları dinlenemedi: $e');
      controller.addError(e);
    }

    return controller.stream;
  }

  /// WebRTC room'a katılır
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
      
      // Bağlantı kesildiğinde temizle
      await participantRef.onDisconnect().remove();

    } catch (e) {
      print('WebRTC room\'a katılınamadı: $e');
    }
  }

  /// WebRTC room'dan ayrılır
  Future<void> leaveWebRTCRoom(String roomId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final participantRef = _database.ref('webrtc/rooms/$roomId/participants/${user.uid}');
      await participantRef.remove();

    } catch (e) {
      print('WebRTC room\'dan ayrılınamadı: $e');
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Tüm subscriptionları temizler
  void dispose() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _connectionController.close();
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

  /// Ping testi yapar (gecikme ölçümü için)
  Future<Duration> measureLatency() async {
    try {
      final startTime = DateTime.now();
      
      // Test verisi gönder ve yanıt bekle
      final testRef = _database.ref('test/ping/${_auth.currentUser?.uid}');
      await testRef.set({'timestamp': ServerValue.timestamp});
      
      final endTime = DateTime.now();
      return endTime.difference(startTime);
    } catch (e) {
      return const Duration(milliseconds: 9999); // Hata durumunda yüksek gecikme
    }
  }

  /// Veritabanı istatistiklerini getirir
  Future<Map<String, dynamic>> getStats() async {
    try {
      final stats = <String, dynamic>{};
      
      // Bağlantı durumu
      stats['isConnected'] = _isConnected;
      
      // Aktif subscription sayısı
      stats['activeSubscriptions'] = _subscriptions.length;
      
      // Gecikme ölçümü
      final latency = await measureLatency();
      stats['latencyMs'] = latency.inMilliseconds;
      
      return stats;
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}