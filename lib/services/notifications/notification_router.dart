import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/services/notifications/notification_tracking_service.dart';

/// Routes notification taps to the correct in-app screen.
class NotificationRouter {
  NotificationRouter._();

  static GoRouter? _router;
  static String? _pendingPayload;

  static void attach(GoRouter router) {
    _router = router;
    final pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      unawaited(handlePayload(pending));
    }
  }

  static void setPendingPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    _pendingPayload = payload;
    if (_router != null) {
      final p = _pendingPayload;
      _pendingPayload = null;
      unawaited(handlePayload(p!));
    }
  }

  static void setPendingFromRemoteMessage(RemoteMessage message) {
    final payload = message.data['payload'] as String? ??
        message.data['route'] as String? ??
        (message.data.isNotEmpty ? jsonEncode(message.data) : null);
    setPendingPayload(payload);
  }

  static Future<void> handlePayload(String payload) async {
    final router = _router;
    if (router == null) {
      _pendingPayload = payload;
      return;
    }

    try {
      final Map<String, dynamic> data;
      if (payload.startsWith('{')) {
        data = jsonDecode(payload) as Map<String, dynamic>;
      } else if (payload.startsWith('/')) {
        router.push(payload);
        return;
      } else {
        return;
      }

      final campaignId = NotificationTrackingService.campaignIdFromMap(data);
      if (campaignId != null) {
        unawaited(
          NotificationTrackingService.instance
              .markOpened(campaignId, from: 'local_tap'),
        );
      }

      final type = data['type'] as String?;
      switch (type) {
        case 'team_chat':
        case 'team_chat_mention':
          final teamId = data['teamId'] as String?;
          if (teamId == null) return;
          router.push('/team-collaboration?teamId=$teamId&tab=1');
          return;
        case 'team_file':
          final teamId = data['teamId'] as String?;
          if (teamId == null) return;
          router.push('/team-collaboration?teamId=$teamId&tab=0');
          return;
        case 'dm':
          final teamId = data['teamId'] as String?;
          final conversationId = data['conversationId'] as String?;
          if (teamId == null || conversationId == null) return;
          router.push(
            '/team-collaboration?teamId=$teamId&tab=2&conversationId=$conversationId',
          );
          return;
        case 'dm_request':
          final teamId = data['teamId'] as String?;
          if (teamId == null) return;
          router.push('/team-collaboration?teamId=$teamId&tab=2');
          return;
        case 'friend_request':
          router.push('/friends');
          return;
        case 'draw_guess_invite':
          final roomId = data['roomId'] as String?;
          if (roomId == null || roomId.isEmpty) {
            router.push('/games/draw-guess');
            return;
          }
          router.push('/games/draw-guess/room/$roomId');
          return;
        case 'support_reply':
          final ticketId = data['ticketId'] as String?;
          if (ticketId == null || ticketId.isEmpty) {
            router.push('/support');
            return;
          }
          router.push('/support/ticket/$ticketId');
          return;
        case 'share':
          router.push('/incoming-shares');
          return;
        case 'backup_complete':
        case 'backup_progress':
          router.push('/backup');
          return;
        case 'app_update':
          router.push('/update-check');
          return;
        case 'commemorate':
        case 'announcement':
          final title = data['title'] as String?;
          final body = data['body'] as String?;
          final imageUrl = data['imageUrl'] as String?;
          router.push(
            '/commemorate',
            extra: {
              if (title != null && title.isNotEmpty) 'title': title,
              if (body != null && body.isNotEmpty) 'body': body,
              if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
            },
          );
          return;
        case 'meal_menu':
          router.push('/meal-menu');
          return;
        case 'external_food_order':
          router.push('/meal-menu');
          return;
        case 'admin_broadcast':
          // Güncelleme duyuruları da güncelleme ekranına gitsin
          final title = (data['title'] as String? ?? '').toLowerCase();
          if (title.contains('güncelle') || title.contains('guncelle')) {
            router.push('/update-check');
            return;
          }
          return;
        case 'admin_support':
          return;
        default:
          final route = data['route'] as String?;
          if (route != null) router.push(route);
      }
    } catch (e) {
      debugPrint('[NotificationRouter] payload error: $e');
    }
  }

  static int tabIndexFromName(String? tab) {
    switch (tab) {
      case 'files':
        return 0;
      case 'chat':
        return 1;
      case 'dm':
        return 2;
      case 'members':
        return 3;
      default:
        return int.tryParse(tab ?? '') ?? 1;
    }
  }
}
