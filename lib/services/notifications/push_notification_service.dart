import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/firebase_options.dart';
import 'package:sunshine_life_hub/services/notifications/chat_notification_listener.dart';
import 'package:sunshine_life_hub/services/notifications/notification_inbox.dart';
import 'package:sunshine_life_hub/services/notifications/notification_router.dart';
import 'package:sunshine_life_hub/services/notifications/notification_tracking_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Auth / prefs ile alındı işaretle (arka planda currentUser null olabilir).
  final campaignId =
      NotificationTrackingService.campaignIdFromMap(message.data);
  if (campaignId != null) {
    await NotificationTrackingService.instance.markReceived(campaignId);
  }
  // Eski FCM (notification payload): sistem zaten göstermiştir → tekrar gösterme.
  // Yeni data-only FCM: burada tek yerel bildirim göster.
  if (message.notification != null) {
    return;
  }
  await PushNotificationService.showFromRemoteMessage(message);
}

/// System notifications with a custom sound (Android: res/raw/notification_alert).
class PushNotificationService {
  static const channelId = 'sundraw_alerts_v1';
  static const channelName = 'SunDraw Bildirimleri';
  static const soundResource = 'notification_alert';
  static const _kInitialMessageHandled = 'fcm_initial_message_handled_v1';
  static const _kShownKeys = 'fcm_shown_dedupe_keys_v2';

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  /// Shared plugin — local schedulers (meal menu, etc.) must use this instance.
  static FlutterLocalNotificationsPlugin get localPlugin => _local;

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    if (Platform.isAndroid) {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _local.initialize(
        const InitializationSettings(android: androidInit),
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      const channel = AndroidNotificationChannel(
        channelId,
        channelName,
        description: 'Takım sohbeti, mesajlar ve proje paylaşımları',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(soundResource),
        enableVibration: true,
      );

      final android = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(channel);
      // Android 13+ notification permission + exact alarms for meal reminders.
      await android?.requestNotificationsPermission();
      await android?.requestExactAlarmsPermission();
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    // Foreground: tek yerel bildirim.
    FirebaseMessaging.onMessage.listen((message) {
      unawaited(showFromRemoteMessage(message));
    });

    // Bildirime tıklama → sadece yönlendir, ASLA yeniden bildirim gösterme.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final campaignId =
          NotificationTrackingService.campaignIdFromMap(message.data);
      unawaited(
        NotificationTrackingService.instance.markOpened(campaignId, from: 'fcm_tap'),
      );
      NotificationRouter.setPendingFromRemoteMessage(message);
    });

    // Soğuk açılış (bildirimden): sadece route — bildirim gösterme.
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      final prefs = await SharedPreferences.getInstance();
      final messageId =
          initialMessage.messageId ??
          initialMessage.data['messageId'] as String? ??
          initialMessage.hashCode.toString();
      final handled = prefs.getString(_kInitialMessageHandled);
      if (handled != messageId) {
        await prefs.setString(_kInitialMessageHandled, messageId);
        final campaignId =
            NotificationTrackingService.campaignIdFromMap(initialMessage.data);
        unawaited(
          NotificationTrackingService.instance
              .markOpened(campaignId, from: 'cold_start'),
        );
        NotificationRouter.setPendingFromRemoteMessage(initialMessage);
      }
    }

    await _syncToken();
    messaging.onTokenRefresh.listen((token) => _saveToken(token));

    final uid = FirebaseAuth.instance.currentUser?.uid;
    unawaited(NotificationTrackingService.instance.rememberUid(uid));
    FirebaseAuth.instance.authStateChanges().listen((user) {
      unawaited(NotificationTrackingService.instance.rememberUid(user?.uid));
      // Kurulumda izin token'dan ÖNCE alınır; login henüz yoksa _saveToken
      // sessizce atlanır. Giriş olunca token'ı mutlaka tekrar yaz.
      if (user != null) {
        unawaited(_syncToken());
      }
    });

    _initialized = true;
  }

  static Future<bool> notificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('pref_notifications') ?? true;
  }

  /// Kalıcı dedupe — arka plan + ön plan aynı mesajı iki kez göstermesin.
  static Future<bool> _wasAlreadyShown(String dedupeKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kShownKeys) ?? [];
    final now = DateTime.now().millisecondsSinceEpoch;
    const ttlMs = 10 * 60 * 1000;

    final kept = <String>[];
    var found = false;
    for (final entry in raw) {
      final sep = entry.lastIndexOf('|');
      if (sep <= 0) continue;
      final key = entry.substring(0, sep);
      final ts = int.tryParse(entry.substring(sep + 1)) ?? 0;
      if (now - ts > ttlMs) continue;
      kept.add(entry);
      if (key == dedupeKey) found = true;
    }

    if (!found) {
      kept.add('$dedupeKey|$now');
    }
    while (kept.length > 40) {
      kept.removeAt(0);
    }
    await prefs.setStringList(_kShownKeys, kept);
    return found;
  }

  static Future<void> showLocal({
    required int id,
    required String title,
    required String body,
    String? payload,
    String? dedupeKey,
    bool ongoing = false,
    bool bypassDedupe = false,
    bool silent = false,
  }) async {
    if (ChatNotificationListener.instance.shouldSuppressPayload(payload)) {
      return;
    }
    final key = dedupeKey ?? payload ?? '$title|$body';
    if (!bypassDedupe && await _wasAlreadyShown(key)) return;

    // Uygulama içi bildirim kutusu (zil ikonu) — ilerleme bildirimini kutuya yazma
    if (!ongoing) {
      await NotificationInbox.add(
        id: key,
        title: title,
        body: body,
        payload: payload,
      );
    }

    if (!await notificationsEnabled()) return;
    if (!Platform.isAndroid) return;

    final details = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Takım sohbeti, mesajlar ve proje paylaşımları',
      importance: Importance.high,
      priority: Priority.high,
      playSound: !silent && !ongoing,
      sound: silent || ongoing
          ? null
          : const RawResourceAndroidNotificationSound(soundResource),
      visibility: NotificationVisibility.public,
      fullScreenIntent: false,
      ongoing: ongoing,
      autoCancel: !ongoing,
      onlyAlertOnce: ongoing,
    );

    await _local.show(
      id,
      title,
      body,
      NotificationDetails(android: details),
      payload: payload,
    );
  }

  static Future<void> cancelLocal(int id) async {
    if (!Platform.isAndroid) return;
    await _local.cancel(id);
  }

  static Future<void> showFromRemoteMessage(RemoteMessage message) async {
    if (!await notificationsEnabled()) return;

    final data = Map<String, dynamic>.from(message.data);
    if (ChatNotificationListener.instance.shouldSuppress(data)) {
      return;
    }

    final title = message.notification?.title ??
        data['title'] as String? ??
        'SunDraw';
    final body = message.notification?.body ??
        data['body'] as String? ??
        '';
    if (body.isEmpty) return;

    final campaignId = NotificationTrackingService.campaignIdFromMap(data);
    unawaited(NotificationTrackingService.instance.markReceived(campaignId));

    // Tıklamada campaignId kaybolmasın
    final payloadMap = <String, dynamic>{
      ...data,
      if (campaignId != null) 'campaignId': campaignId,
      'type': data['type'] ?? 'admin_broadcast',
    };
    final payload = data['payload'] as String? ??
        data['route'] as String? ??
        jsonEncode(payloadMap);

    final dedupeKey = data['messageId'] as String? ??
        data['shareId'] as String? ??
        data['requestId'] as String? ??
        message.messageId ??
        campaignId ??
        '${data['type']}|${data['teamId']}|${data['conversationId']}|$body';

    await showLocal(
      id: dedupeKey.hashCode,
      title: title,
      body: body,
      payload: payload,
      dedupeKey: dedupeKey,
    );
  }

  static Future<void> _syncToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _saveToken(token);
    } catch (e) {
      debugPrint('[PushNotificationService] token sync failed: $e');
    }
  }

  static Future<void> _saveToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      await FirebaseFirestore.instance.collection('fcm_tokens').doc(uid).set({
        'uid': uid,
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
        'platform': Platform.operatingSystem,
      });
    } catch (e) {
      debugPrint('[PushNotificationService] save token failed: $e');
    }
  }

  static void _onNotificationTap(NotificationResponse response) {
    NotificationRouter.setPendingPayload(response.payload);
  }
}
