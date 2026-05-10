import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart' as team_notifications;
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';

/// FCM Notification Service
class FCMNotificationService {
  static final FCMNotificationService _instance = FCMNotificationService._internal();
  factory FCMNotificationService() => _instance;
  FCMNotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  // Notification handlers
  final StreamController<team_notifications.NotificationModel> _notificationController = 
      StreamController<team_notifications.NotificationModel>.broadcast();
  final StreamController<String> _tokenController = 
      StreamController<String>.broadcast();

  // Public streams
  Stream<team_notifications.NotificationModel> get onNotificationReceived => _notificationController.stream;
  Stream<String> get onTokenRefresh => _tokenController.stream;

  // State
  String? _currentToken;
  team_notifications.NotificationSettings? _currentSettings;
  bool _isInitialized = false;

  // Getters
  String? get currentToken => _currentToken;
  team_notifications.NotificationSettings? get currentSettings => _currentSettings;
  bool get isInitialized => _isInitialized;

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// FCM servisini başlatır
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Permission iste
      await _requestPermissions();
      
      // Local notifications'ı başlat
      await _initializeLocalNotifications();
      
      // FCM token'ı al
      await _getAndSaveToken();
      
      // Message handler'ları kur
      _setupMessageHandlers();
      
      // Token refresh listener'ı kur
      _setupTokenRefreshListener();
      
      // Kullanıcı ayarlarını yükle
      await _loadUserSettings();
      
      _isInitialized = true;
      debugPrint('✅ FCM Notification Service initialized');

    } catch (e) {
      debugPrint('❌ FCM Notification Service initialization failed: $e');
      rethrow;
    }
  }

  /// Permission ister
  Future<void> _requestPermissions() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        throw Exception('Notification permission denied');
      }

      debugPrint('Notification permission: ${settings.authorizationStatus}');
    } catch (e) {
      debugPrint('Permission request failed: $e');
      rethrow;
    }
  }

  /// Local notifications'ı başlatır
  Future<void> _initializeLocalNotifications() async {
    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onLocalNotificationTapped,
      );

      // Android notification channels oluştur
      if (Platform.isAndroid) {
        await _createNotificationChannels();
      }

    } catch (e) {
      debugPrint('Local notifications initialization failed: $e');
    }
  }

  /// Android notification channels oluşturur
  Future<void> _createNotificationChannels() async {
    try {
      const channels = [
        AndroidNotificationChannel(
          'team_collaboration_high',
          'Takım İşbirliği - Yüksek Öncelik',
          description: 'Acil takım işbirliği bildirimleri',
          importance: Importance.high,
          sound: RawResourceAndroidNotificationSound('notification_high'),
        ),
        AndroidNotificationChannel(
          'team_collaboration_normal',
          'Takım İşbirliği - Normal',
          description: 'Genel takım işbirliği bildirimleri',
          importance: Importance.defaultImportance,
          sound: RawResourceAndroidNotificationSound('notification_normal'),
        ),
        AndroidNotificationChannel(
          'calls',
          'Aramalar',
          description: 'Gelen ve kaçırılan arama bildirimleri',
          importance: Importance.max,
          sound: RawResourceAndroidNotificationSound('call_ringtone'),
        ),
        AndroidNotificationChannel(
          'messages',
          'Mesajlar',
          description: 'Yeni mesaj bildirimleri',
          importance: Importance.high,
        ),
      ];

      for (final channel in channels) {
        await _localNotifications
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      }

    } catch (e) {
      debugPrint('Notification channels creation failed: $e');
    }
  }

  // ─── TOKEN MANAGEMENT ──────────────────────────────────────────────────────

  /// FCM token'ı alır ve kaydeder
  Future<void> _getAndSaveToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        _currentToken = token;
        await _saveTokenToFirestore(token);
        _tokenController.add(token);
      }
    } catch (e) {
      debugPrint('Token get/save failed: $e');
    }
  }

  /// Token'ı Firestore'a kaydeder
  Future<void> _saveTokenToFirestore(String token) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      String platform = 'unknown';
      if (Platform.isAndroid) platform = 'android';
      else if (Platform.isIOS) platform = 'ios';
      else if (kIsWeb) platform = 'web';

      final fcmToken = team_notifications.FCMToken(
        userId: user.uid,
        token: token,
        platform: platform,
        deviceId: await _getDeviceId(),
        appVersion: await _getAppVersion(),
        createdAt: DateTime.now(),
        lastUsed: DateTime.now(),
      );

      await _firestore
          .collection('fcm_tokens')
          .doc('${user.uid}_$platform')
          .set(fcmToken.toFirestore());

    } catch (e) {
      debugPrint('Token save to Firestore failed: $e');
    }
  }

  /// Token refresh listener'ı kurar
  void _setupTokenRefreshListener() {
    _messaging.onTokenRefresh.listen((token) {
      _currentToken = token;
      _saveTokenToFirestore(token);
      _tokenController.add(token);
    });
  }

  // ─── MESSAGE HANDLERS ──────────────────────────────────────────────────────

  /// Message handler'ları kurar
  void _setupMessageHandlers() {
    // Foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    
    // Background message tap
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessageTap);
    
    // App terminated message tap
    _handleTerminatedAppMessage();
  }

  /// Foreground message'ı işler
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    try {
      debugPrint('Foreground message received: ${message.messageId}');
      
      final notification = await _createNotificationFromMessage(message);
      if (notification != null) {
        // Kullanıcı ayarlarını kontrol et
        if (await _shouldShowNotification(notification)) {
          // Local notification göster
          await _showLocalNotification(notification, message);
          
          // Stream'e ekle
          _notificationController.add(notification);
          
          // Firestore'a kaydet
          await _saveNotificationToFirestore(notification);
        }
      }
    } catch (e) {
      debugPrint('Foreground message handling failed: $e');
    }
  }

  /// Background message tap'ı işler
  Future<void> _handleBackgroundMessageTap(RemoteMessage message) async {
    try {
      debugPrint('Background message tapped: ${message.messageId}');
      
      final notification = await _createNotificationFromMessage(message);
      if (notification != null) {
        _notificationController.add(notification);
        await _handleNotificationAction(notification, message.data);
      }
    } catch (e) {
      debugPrint('Background message tap handling failed: $e');
    }
  }

  /// Terminated app message'ı işler
  Future<void> _handleTerminatedAppMessage() async {
    try {
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('Terminated app message: ${initialMessage.messageId}');
        
        final notification = await _createNotificationFromMessage(initialMessage);
        if (notification != null) {
          _notificationController.add(notification);
          await _handleNotificationAction(notification, initialMessage.data);
        }
      }
    } catch (e) {
      debugPrint('Terminated app message handling failed: $e');
    }
  }

  // ─── NOTIFICATION CREATION ─────────────────────────────────────────────────

  /// RemoteMessage'dan NotificationModel oluşturur
  Future<team_notifications.NotificationModel?> _createNotificationFromMessage(RemoteMessage message) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      final data = message.data;
      final notification = message.notification;
      
      if (notification == null) return null;

      final type = team_notifications.NotificationType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => team_notifications.NotificationType.systemAlert,
      );

      final priority = team_notifications.NotificationPriority.values.firstWhere(
        (e) => e.name == data['priority'],
        orElse: () => team_notifications.NotificationPriority.normal,
      );

      // Actions oluştur
      final actions = <team_notifications.NotificationAction>[];
      if (data['actions'] != null) {
        final actionsData = data['actions'] as String;
        // JSON parse actions if needed
      }

      return team_notifications.NotificationModel(
        id: message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        userId: user.uid,
        type: type,
        title: notification.title ?? '',
        body: notification.body ?? '',
        data: data,
        priority: priority,
        actions: actions,
        createdAt: DateTime.now(),
        imageUrl: notification.android?.imageUrl ?? notification.apple?.imageUrl,
        soundName: notification.android?.sound ?? notification.apple?.sound?.name,
        metadata: {
          'messageId': message.messageId,
          'sentTime': message.sentTime?.millisecondsSinceEpoch,
          'ttl': message.ttl,
        },
      );

    } catch (e) {
      debugPrint('Notification creation from message failed: $e');
      return null;
    }
  }

  /// Local notification gösterir
  Future<void> _showLocalNotification(team_notifications.NotificationModel notification, RemoteMessage message) async {
    try {
      final settings = _currentSettings;
      if (settings == null || !settings.enableInAppNotifications) return;

      // Quiet hours kontrolü
      if (settings.isInQuietHours() && notification.priority != team_notifications.NotificationPriority.urgent) {
        return;
      }

      String channelId = 'team_collaboration_normal';
      switch (notification.priority) {
        case team_notifications.NotificationPriority.urgent:
        case team_notifications.NotificationPriority.high:
          channelId = 'team_collaboration_high';
          break;
        default:
          break;
      }

      // Notification type'a göre channel seç
      switch (notification.type) {
        case team_notifications.NotificationType.callIncoming:
        case team_notifications.NotificationType.callMissed:
          channelId = 'calls';
          break;
        case team_notifications.NotificationType.messageReceived:
          channelId = 'messages';
          break;
        default:
          break;
      }

      final androidDetails = AndroidNotificationDetails(
        channelId,
        _getChannelName(channelId),
        channelDescription: _getChannelDescription(channelId),
        importance: _getImportance(notification.priority),
        priority: _getPriority(notification.priority),
        showWhen: true,
        when: notification.createdAt.millisecondsSinceEpoch,
        sound: settings.enableSoundNotifications && notification.soundName != null
            ? RawResourceAndroidNotificationSound(notification.soundName!)
            : null,
        enableVibration: settings.enableVibrationNotifications,
        actions: notification.actions.map((action) => AndroidNotificationAction(
          action.id,
          action.title,
        )).toList(),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _localNotifications.show(
        notification.id.hashCode,
        notification.title,
        notification.body,
        details,
        payload: notification.id,
      );

    } catch (e) {
      debugPrint('Local notification show failed: $e');
    }
  }

  // ─── NOTIFICATION MANAGEMENT ───────────────────────────────────────────────

  /// Bildirim gönderir
  Future<void> sendNotification({
    required List<String> userIds,
    required team_notifications.NotificationType type,
    required String title,
    required String body,
    Map<String, dynamic>? data,
    team_notifications.NotificationPriority priority = team_notifications.NotificationPriority.normal,
    List<team_notifications.NotificationAction>? actions,
    String? imageUrl,
    String? soundName,
  }) async {
    try {
      // Her kullanıcı için bildirim oluştur
      for (final userId in userIds) {
        final notification = team_notifications.NotificationModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
          type: type,
          title: title,
          body: body,
          data: data ?? {},
          priority: priority,
          actions: actions ?? [],
          createdAt: DateTime.now(),
          imageUrl: imageUrl,
          soundName: soundName,
        );

        // Firestore'a kaydet
        await _saveNotificationToFirestore(notification);

        // FCM ile gönder
        await _sendFCMNotification(userId, notification);
      }

    } catch (e) {
      debugPrint('Send notification failed: $e');
      rethrow;
    }
  }

  /// FCM notification gönderir
  Future<void> _sendFCMNotification(String userId, team_notifications.NotificationModel notification) async {
    try {
      // Kullanıcının FCM token'larını al
      final tokensQuery = await _firestore
          .collection('fcm_tokens')
          .where('userId', isEqualTo: userId)
          .where('isActive', isEqualTo: true)
          .get();

      if (tokensQuery.docs.isEmpty) {
        debugPrint('No FCM tokens found for user: $userId');
        return;
      }

      // Her token için mesaj gönder
      for (final tokenDoc in tokensQuery.docs) {
        final tokenData = tokenDoc.data();
        final token = tokenData['token'] as String;

        // Bu noktada Cloud Functions veya HTTP API kullanarak mesaj gönderilecek
        // Şimdilik log olarak bırakıyoruz
        debugPrint('FCM message prepared for token: ${token.substring(0, 10)}...');
      }

    } catch (e) {
      debugPrint('FCM notification send failed: $e');
    }
  }

  /// Bildirimi Firestore'a kaydeder
  Future<void> _saveNotificationToFirestore(team_notifications.NotificationModel notification) async {
    try {
      await _firestore
          .collection('notifications')
          .doc(notification.id)
          .set(notification.toFirestore());

      // Kullanıcının bildirim koleksiyonuna da ekle
      await _firestore
          .collection('users')
          .doc(notification.userId)
          .collection('notifications')
          .doc(notification.id)
          .set(notification.toFirestore());

    } catch (e) {
      debugPrint('Notification save to Firestore failed: $e');
    }
  }

  // ─── USER SETTINGS ─────────────────────────────────────────────────────────

  /// Kullanıcı ayarlarını yükler
  Future<void> _loadUserSettings() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final settingsDoc = await _firestore
          .collection('notification_settings')
          .doc(user.uid)
          .get();

      if (settingsDoc.exists) {
        _currentSettings = team_notifications.NotificationSettings.fromFirestore(settingsDoc);
      } else {
        // Varsayılan ayarları oluştur
        _currentSettings = team_notifications.NotificationSettings(
          userId: user.uid,
          updatedAt: DateTime.now(),
        );
        await _saveUserSettings(_currentSettings!);
      }

    } catch (e) {
      debugPrint('User settings load failed: $e');
    }
  }

  /// Kullanıcı ayarlarını kaydeder
  Future<void> _saveUserSettings(team_notifications.NotificationSettings settings) async {
    try {
      await _firestore
          .collection('notification_settings')
          .doc(settings.userId)
          .set(settings.toFirestore());

      _currentSettings = settings;

    } catch (e) {
      debugPrint('User settings save failed: $e');
      rethrow;
    }
  }

  /// Bildirim gösterilip gösterilmeyeceğini kontrol eder
  Future<bool> _shouldShowNotification(team_notifications.NotificationModel notification) async {
    try {
      final settings = _currentSettings;
      if (settings == null) return true;

      // Genel ayarlar
      if (!settings.enablePushNotifications) return false;

      // Type ayarları
      if (!settings.isTypeEnabled(notification.type)) return false;

      // Priority ayarları
      if (!settings.isPriorityEnabled(notification.priority)) return false;

      // Quiet hours (urgent hariç)
      if (settings.isInQuietHours() && notification.priority != team_notifications.NotificationPriority.urgent) {
        return false;
      }

      // Muted channels/projects
      final channelId = notification.data['channelId'] as String?;
      final projectId = notification.data['projectId'] as String?;
      
      if (channelId != null && settings.isChannelMuted(channelId)) return false;
      if (projectId != null && settings.isProjectMuted(projectId)) return false;

      return true;

    } catch (e) {
      debugPrint('Should show notification check failed: $e');
      return true; // Hata durumunda göster
    }
  }

  // ─── NOTIFICATION ACTIONS ──────────────────────────────────────────────────

  /// Local notification tap'ı işler
  void _onLocalNotificationTapped(NotificationResponse response) {
    try {
      final notificationId = response.payload;
      if (notificationId != null) {
        // Notification'ı bul ve action'ı işle
        _handleNotificationTap(notificationId, response.actionId);
      }
    } catch (e) {
      debugPrint('Local notification tap handling failed: $e');
    }
  }

  /// Notification tap'ı işler
  Future<void> _handleNotificationTap(String notificationId, String? actionId) async {
    try {
      // Notification'ı Firestore'dan al
      final notificationDoc = await _firestore
          .collection('notifications')
          .doc(notificationId)
          .get();

      if (notificationDoc.exists) {
        final notification = team_notifications.NotificationModel.fromFirestore(notificationDoc);
        
        // Okundu olarak işaretle
        await _markNotificationAsRead(notificationId);
        
        // Action'ı işle
        if (actionId != null) {
          final action = notification.actions
              .where((a) => a.id == actionId)
              .firstOrNull;
          
          if (action != null) {
            await _executeNotificationAction(action, notification);
          }
        } else {
          // Default action
          await _handleNotificationAction(notification, notification.data);
        }
      }

    } catch (e) {
      debugPrint('Notification tap handling failed: $e');
    }
  }

  /// Notification action'ını işler
  Future<void> _handleNotificationAction(team_notifications.NotificationModel notification, Map<String, dynamic> data) async {
    try {
      switch (notification.type) {
        case team_notifications.NotificationType.teamInvite:
          // Team invite sayfasına git
          break;
        case team_notifications.NotificationType.messageReceived:
          // Chat sayfasına git
          final channelId = data['channelId'] as String?;
          if (channelId != null) {
            // Navigate to channel
          }
          break;
        case team_notifications.NotificationType.callIncoming:
          // Call screen'e git
          final callId = data['callId'] as String?;
          if (callId != null) {
            // Navigate to call screen
          }
          break;
        case team_notifications.NotificationType.projectUpdate:
          // Project sayfasına git
          final projectId = data['projectId'] as String?;
          if (projectId != null) {
            // Navigate to project
          }
          break;
        default:
          break;
      }
    } catch (e) {
      debugPrint('Notification action handling failed: $e');
    }
  }

  /// Notification action'ını execute eder
  Future<void> _executeNotificationAction(team_notifications.NotificationAction action, team_notifications.NotificationModel notification) async {
    try {
      switch (action.action) {
        case 'accept_call':
          // Aramayı kabul et
          break;
        case 'reject_call':
          // Aramayı reddet
          break;
        case 'reply_message':
          // Mesajı yanıtla
          break;
        case 'join_team':
          // Takıma katıl
          break;
        default:
          break;
      }
    } catch (e) {
      debugPrint('Notification action execution failed: $e');
    }
  }

  /// Bildirimi okundu olarak işaretler
  Future<void> _markNotificationAsRead(String notificationId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final batch = _firestore.batch();
      
      // Ana notification koleksiyonu
      final notificationRef = _firestore
          .collection(FirestorePaths.notifications)
          .doc(notificationId);
      
      batch.update(notificationRef, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });

      // Kullanıcı notification koleksiyonu
      final userNotificationRef = _firestore
          .collection(FirestorePaths.userNotifications(user.uid))
          .doc(notificationId);
      
      batch.update(userNotificationRef, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

    } catch (e) {
      debugPrint('Mark notification as read failed: $e');
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Device ID alır
  Future<String?> _getDeviceId() async {
    try {
      // Platform-specific device ID implementation
      return null;
    } catch (e) {
      return null;
    }
  }

  /// App version alır
  Future<String?> _getAppVersion() async {
    try {
      // Package info implementation
      return '1.0.0';
    } catch (e) {
      return null;
    }
  }

  String _getChannelName(String channelId) {
    switch (channelId) {
      case 'team_collaboration_high':
        return 'Takım İşbirliği - Yüksek Öncelik';
      case 'team_collaboration_normal':
        return 'Takım İşbirliği - Normal';
      case 'calls':
        return 'Aramalar';
      case 'messages':
        return 'Mesajlar';
      default:
        return 'Genel';
    }
  }

  String _getChannelDescription(String channelId) {
    switch (channelId) {
      case 'team_collaboration_high':
        return 'Acil takım işbirliği bildirimleri';
      case 'team_collaboration_normal':
        return 'Genel takım işbirliği bildirimleri';
      case 'calls':
        return 'Gelen ve kaçırılan arama bildirimleri';
      case 'messages':
        return 'Yeni mesaj bildirimleri';
      default:
        return 'Genel bildirimler';
    }
  }

  String _getChannelIdForType(team_notifications.NotificationType type) {
    switch (type) {
      case team_notifications.NotificationType.callIncoming:
      case team_notifications.NotificationType.callMissed:
        return 'calls';
      case team_notifications.NotificationType.messageReceived:
        return 'messages';
      default:
        return 'team_collaboration_normal';
    }
  }

  Importance _getImportance(team_notifications.NotificationPriority priority) {
    switch (priority) {
      case team_notifications.NotificationPriority.urgent:
        return Importance.max;
      case team_notifications.NotificationPriority.high:
        return Importance.high;
      case team_notifications.NotificationPriority.normal:
        return Importance.defaultImportance;
      case team_notifications.NotificationPriority.low:
        return Importance.low;
    }
  }

  Priority _getPriority(team_notifications.NotificationPriority priority) {
    switch (priority) {
      case team_notifications.NotificationPriority.urgent:
        return Priority.max;
      case team_notifications.NotificationPriority.high:
        return Priority.high;
      case team_notifications.NotificationPriority.normal:
        return Priority.defaultPriority;
      case team_notifications.NotificationPriority.low:
        return Priority.low;
    }
  }

  /// Servisi dispose eder
  void dispose() {
    _notificationController.close();
    _tokenController.close();
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'isInitialized': _isInitialized,
      'currentToken': _currentToken?.substring(0, 20),
      'hasSettings': _currentSettings != null,
      'enablePushNotifications': _currentSettings?.enablePushNotifications,
      'enableInAppNotifications': _currentSettings?.enableInAppNotifications,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}

/// Background message handler (top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Background message received: ${message.messageId}');
  // Background message handling logic
}