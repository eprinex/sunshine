import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

/// Tracks which chat screen is open so FCM banners can be suppressed.
/// Message/share push comes only from Cloud Functions (FCM).
class ChatNotificationListener with WidgetsBindingObserver {
  ChatNotificationListener._();
  static final ChatNotificationListener instance = ChatNotificationListener._();

  final _auth = FirebaseAuth.instance;

  String? _activeTeamId;
  String? _activeConversationId;
  bool _watching = false;
  bool _authListenerAttached = false;

  void attach() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addObserver(this);

    if (!_authListenerAttached) {
      _authListenerAttached = true;
      _auth.authStateChanges().listen((user) {
        if (user == null) {
          _activeTeamId = null;
          _activeConversationId = null;
        }
      });
    }
  }

  void setActiveChat({String? teamId, String? conversationId}) {
    _activeTeamId = teamId;
    _activeConversationId = conversationId;
  }

  /// Used by [PushNotificationService] to skip banners for the open chat.
  bool shouldSuppress(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    final teamId = data['teamId'] as String?;
    final conversationId = data['conversationId'] as String?;

    switch (type) {
      case 'team_chat':
      case 'team_chat_mention':
        if (teamId == null) return false;
        return _activeTeamId == teamId && _activeConversationId == null;
      case 'dm':
        if (teamId == null || conversationId == null) return false;
        return _activeTeamId == teamId &&
            _activeConversationId == conversationId;
      default:
        return false;
    }
  }

  bool shouldSuppressPayload(String? payload) {
    if (payload == null || payload.isEmpty) return false;
    try {
      if (payload.startsWith('{')) {
        return shouldSuppress(jsonDecode(payload) as Map<String, dynamic>);
      }
    } catch (_) {}
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {}
}
