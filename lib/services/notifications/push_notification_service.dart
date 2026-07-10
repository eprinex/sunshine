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

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Eski FCM (notification payload): sistem zaten göstermiştir → tekrar gösterme.
  // Yeni data-only FCM: burada tek yerel bildirim göster.
  if (message.notification != null) return;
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

      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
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
        NotificationRouter.setPendingFromRemoteMessage(initialMessage);
      }
    }

    await _syncToken();
    messaging.onTokenRefresh.listen((token) => _saveToken(token));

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
  }) async {
    if (ChatNotificationListener.instance.shouldSuppressPayload(payload)) {
      return;
    }
    final key = dedupeKey ?? payload ?? '$title|$body';
    if (await _wasAlreadyShown(key)) return;

    // Uygulama içi bildirim kutusu (zil ikonu)
    await NotificationInbox.add(
      id: key,
      title: title,
      body: body,
      payload: payload,
    );

    if (!await notificationsEnabled()) return;
    if (!Platform.isAndroid) return;

    const details = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Takım sohbeti, mesajlar ve proje paylaşımları',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundResource),
      visibility: NotificationVisibility.public,
      fullScreenIntent: false,
    );

    await _local.show(
      id,
      title,
      body,
      const NotificationDetails(android: details),
      payload: payload,
    );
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

    final payload = data['payload'] as String? ??
        data['route'] as String? ??
        (data.isNotEmpty ? jsonEncode(data) : null);

    final dedupeKey = data['messageId'] as String? ??
        data['shareId'] as String? ??
        data['requestId'] as String? ??
        message.messageId ??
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
