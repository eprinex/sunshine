import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart' as team_notifications;
import 'package:sunshine_life_hub/features/team_collaboration/services/fcm_notification_service.dart';

/// FCM Notification Controller State
class FCMNotificationState {
  final List<team_notifications.NotificationModel> notifications;
  final List<team_notifications.NotificationModel> unreadNotifications;
  final team_notifications.NotificationSettings? settings;
  final bool isLoading;
  final String? error;
  final int unreadCount;

  const FCMNotificationState({
    this.notifications = const [],
    this.unreadNotifications = const [],
    this.settings,
    this.isLoading = false,
    this.error,
    this.unreadCount = 0,
  });

  FCMNotificationState copyWith({
    List<team_notifications.NotificationModel>? notifications,
    List<team_notifications.NotificationModel>? unreadNotifications,
    team_notifications.NotificationSettings? settings,
    bool? isLoading,
    String? error,
    int? unreadCount,
  }) {
    return FCMNotificationState(
      notifications: notifications ?? this.notifications,
      unreadNotifications: unreadNotifications ?? this.unreadNotifications,
      settings: settings ?? this.settings,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

/// FCM Notification Controller
class FCMNotificationController extends Notifier<FCMNotificationState> {
  late final FCMNotificationService _notificationService;
  FCMNotificationService get notificationService => _notificationService;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notificationsSubscription;
  StreamSubscription<team_notifications.NotificationModel>? _newNotificationSubscription;
  StreamSubscription<User?>? _authSubscription;

  @override
  FCMNotificationState build() {
    _notificationService = FCMNotificationService();
    Future.microtask(_initialize);
    ref.onDispose(() {
      _notificationsSubscription?.cancel();
      _newNotificationSubscription?.cancel();
      _authSubscription?.cancel();
    });
    return const FCMNotificationState();
  }

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  Future<void> _initialize() async {
    try {
      state = state.copyWith(isLoading: true);

      // FCM service'i başlat
      await _notificationService.initialize();

      // Auth state listener
      _authSubscription = _auth.authStateChanges().listen(_onAuthStateChanged);

      // Yeni notification listener
      _newNotificationSubscription = _notificationService.onNotificationReceived
          .listen(_onNewNotificationReceived);

      // Mevcut kullanıcı varsa notifications'ları yükle
      final user = _auth.currentUser;
      if (user != null) {
        await _loadUserNotifications(user.uid);
        await _loadUserSettings(user.uid);
      }

      state = state.copyWith(isLoading: false);

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Notification controller initialization failed: $e',
      );
    }
  }

  void _onAuthStateChanged(User? user) {
    if (user != null) {
      _loadUserNotifications(user.uid);
      _loadUserSettings(user.uid);
    } else {
      _clearNotifications();
    }
  }

  void _onNewNotificationReceived(team_notifications.NotificationModel notification) {
    final currentNotifications = List<team_notifications.NotificationModel>.from(state.notifications);
    currentNotifications.insert(0, notification);

    final unreadNotifications = currentNotifications
        .where((n) => n.isUnread)
        .toList();

    state = state.copyWith(
      notifications: currentNotifications,
      unreadNotifications: unreadNotifications,
      unreadCount: unreadNotifications.length,
    );
  }

  // ─── NOTIFICATION LOADING ──────────────────────────────────────────────────

  Future<void> _loadUserNotifications(String userId) async {
    try {
      _notificationsSubscription?.cancel();
      
      _notificationsSubscription = _firestore
          .collection('user_notifications')
          .doc(userId)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .listen(
        (snapshot) {
          final notifications = snapshot.docs
              .map((doc) =>
                  team_notifications.NotificationModel.fromFirestore(doc))
              .where((n) => !n.isExpired)
              .toList();

          final unreadNotifications =
              notifications.where((n) => n.isUnread).toList();

          state = state.copyWith(
            notifications: notifications,
            unreadNotifications: unreadNotifications,
            unreadCount: unreadNotifications.length,
          );
        },
        onError: (Object e) {
          debugPrint('Notifications listener: $e');
        },
      );

    } catch (e) {
      state = state.copyWith(error: 'Failed to load notifications: $e');
    }
  }

  Future<void> _loadUserSettings(String userId) async {
    try {
      final settingsDoc = await _firestore
          .collection('notification_settings')
          .doc(userId)
          .get();

      if (settingsDoc.exists) {
        final settings = team_notifications.NotificationSettings.fromFirestore(settingsDoc);
        state = state.copyWith(settings: settings);
      }
    } catch (e) {
      debugPrint('Failed to load notification settings: $e');
    }
  }

  void _clearNotifications() {
    _notificationsSubscription?.cancel();
    state = const FCMNotificationState();
  }

  // ─── NOTIFICATION ACTIONS ──────────────────────────────────────────────────

  /// Bildirimi okundu olarak işaretler
  Future<void> markAsRead(String notificationId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      // Firestore'da güncelle
      final batch = _firestore.batch();
      
      final notificationRef = _firestore
          .collection('notifications')
          .doc(notificationId);
      
      batch.update(notificationRef, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });

      final userNotificationRef = _firestore
          .collection('user_notifications')
          .doc(user.uid)
          .collection('notifications')
          .doc(notificationId);
      
      batch.update(userNotificationRef, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      // Local state'i güncelle
      final updatedNotifications = state.notifications.map((n) {
        if (n.id == notificationId) {
          return n.copyWith(isRead: true, readAt: DateTime.now());
        }
        return n;
      }).toList();

      final unreadNotifications = updatedNotifications
          .where((n) => n.isUnread)
          .toList();

      state = state.copyWith(
        notifications: updatedNotifications,
        unreadNotifications: unreadNotifications,
        unreadCount: unreadNotifications.length,
      );

    } catch (e) {
      state = state.copyWith(error: 'Failed to mark notification as read: $e');
    }
  }

  /// Tüm bildirimleri okundu olarak işaretler
  Future<void> markAllAsRead() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final unreadIds = state.unreadNotifications.map((n) => n.id).toList();
      if (unreadIds.isEmpty) return;

      final batch = _firestore.batch();
      
      for (final notificationId in unreadIds) {
        final notificationRef = _firestore
            .collection('notifications')
            .doc(notificationId);
        
        batch.update(notificationRef, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });

        final userNotificationRef = _firestore
            .collection('user_notifications')
            .doc(user.uid)
            .collection('notifications')
            .doc(notificationId);
        
        batch.update(userNotificationRef, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

    } catch (e) {
      state = state.copyWith(error: 'Failed to mark all notifications as read: $e');
    }
  }

  /// Bildirimi siler
  Future<void> deleteNotification(String notificationId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      // Sadece kullanıcının notification koleksiyonundan sil
      await _firestore
          .collection('user_notifications')
          .doc(user.uid)
          .collection('notifications')
          .doc(notificationId)
          .delete();

      // Local state'den kaldır
      final updatedNotifications = state.notifications
          .where((n) => n.id != notificationId)
          .toList();

      final unreadNotifications = updatedNotifications
          .where((n) => n.isUnread)
          .toList();

      state = state.copyWith(
        notifications: updatedNotifications,
        unreadNotifications: unreadNotifications,
        unreadCount: unreadNotifications.length,
      );

    } catch (e) {
      state = state.copyWith(error: 'Failed to delete notification: $e');
    }
  }

  /// Notification action'ını execute eder
  Future<void> executeNotificationAction(
    team_notifications.NotificationModel notification,
    team_notifications.NotificationAction action,
  ) async {
    try {
      // Önce notification'ı okundu olarak işaretle
      await markAsRead(notification.id);

      // Action'a göre işlem yap
      switch (action.action) {
        case 'accept_call':
          await _handleAcceptCall(notification, action);
          break;
        case 'reject_call':
          await _handleRejectCall(notification, action);
          break;
        case 'reply_message':
          await _handleReplyMessage(notification, action);
          break;
        case 'join_team':
          await _handleJoinTeam(notification, action);
          break;
        case 'view_project':
          await _handleViewProject(notification, action);
          break;
        case 'open_canvas':
          await _handleOpenCanvas(notification, action);
          break;
        default:
          debugPrint('Unknown notification action: ${action.action}');
      }

    } catch (e) {
      state = state.copyWith(error: 'Failed to execute notification action: $e');
    }
  }

  // ─── ACTION HANDLERS ────────────────────────────────────────────────────────

  Future<void> _handleAcceptCall(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final callId = notification.data['callId'] as String?;
    if (callId != null) {
      // WebRTC controller'a call accept signal gönder
      // Bu navigation router üzerinden yapılacak
      debugPrint('Accepting call: $callId');
    }
  }

  Future<void> _handleRejectCall(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final callId = notification.data['callId'] as String?;
    if (callId != null) {
      // WebRTC controller'a call reject signal gönder
      debugPrint('Rejecting call: $callId');
    }
  }

  Future<void> _handleReplyMessage(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final channelId = notification.data['channelId'] as String?;
    if (channelId != null) {
      // Chat sayfasına navigate et
      debugPrint('Opening chat channel: $channelId');
    }
  }

  Future<void> _handleJoinTeam(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final teamId = notification.data['teamId'] as String?;
    final inviteId = notification.data['inviteId'] as String?;
    if (teamId != null && inviteId != null) {
      // Team join işlemini gerçekleştir
      debugPrint('Joining team: $teamId with invite: $inviteId');
    }
  }

  Future<void> _handleViewProject(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final projectId = notification.data['projectId'] as String?;
    if (projectId != null) {
      // Project sayfasına navigate et
      debugPrint('Opening project: $projectId');
    }
  }

  Future<void> _handleOpenCanvas(team_notifications.NotificationModel notification, team_notifications.NotificationAction action) async {
    final canvasId = notification.data['canvasId'] as String?;
    if (canvasId != null) {
      // Canvas sayfasına navigate et
      debugPrint('Opening canvas: $canvasId');
    }
  }

  // ─── SETTINGS MANAGEMENT ───────────────────────────────────────────────────

  /// Notification ayarlarını günceller
  Future<void> updateSettings(team_notifications.NotificationSettings settings) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      await _firestore
          .collection('notification_settings')
          .doc(user.uid)
          .set(settings.toFirestore());

      state = state.copyWith(settings: settings);

    } catch (e) {
      state = state.copyWith(error: 'Failed to update notification settings: $e');
    }
  }

  /// Notification type'ını enable/disable eder
  Future<void> toggleNotificationType(team_notifications.NotificationType type, bool enabled) async {
    final currentSettings = state.settings;
    if (currentSettings == null) return;

    final updatedTypeSettings = Map<team_notifications.NotificationType, bool>.from(currentSettings.typeSettings);
    updatedTypeSettings[type] = enabled;

    final updatedSettings = currentSettings.copyWith(
      typeSettings: updatedTypeSettings,
      updatedAt: DateTime.now(),
    );

    await updateSettings(updatedSettings);
  }

  /// Channel'ı mute/unmute eder
  Future<void> toggleChannelMute(String channelId, bool muted) async {
    final currentSettings = state.settings;
    if (currentSettings == null) return;

    final updatedMutedChannels = List<String>.from(currentSettings.mutedChannels);
    
    if (muted && !updatedMutedChannels.contains(channelId)) {
      updatedMutedChannels.add(channelId);
    } else if (!muted) {
      updatedMutedChannels.remove(channelId);
    }

    final updatedSettings = currentSettings.copyWith(
      mutedChannels: updatedMutedChannels,
      updatedAt: DateTime.now(),
    );

    await updateSettings(updatedSettings);
  }

  /// Project'i mute/unmute eder
  Future<void> toggleProjectMute(String projectId, bool muted) async {
    final currentSettings = state.settings;
    if (currentSettings == null) return;

    final updatedMutedProjects = List<String>.from(currentSettings.mutedProjects);
    
    if (muted && !updatedMutedProjects.contains(projectId)) {
      updatedMutedProjects.add(projectId);
    } else if (!muted) {
      updatedMutedProjects.remove(projectId);
    }

    final updatedSettings = currentSettings.copyWith(
      mutedProjects: updatedMutedProjects,
      updatedAt: DateTime.now(),
    );

    await updateSettings(updatedSettings);
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Notification gönderir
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
      await _notificationService.sendNotification(
        userIds: userIds,
        type: type,
        title: title,
        body: body,
        data: data,
        priority: priority,
        actions: actions,
        imageUrl: imageUrl,
        soundName: soundName,
      );
    } catch (e) {
      state = state.copyWith(error: 'Failed to send notification: $e');
      rethrow;
    }
  }

  /// Error'ı temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Notifications'ları yeniler
  Future<void> refreshNotifications() async {
    final user = _auth.currentUser;
    if (user != null) {
      await _loadUserNotifications(user.uid);
    }
  }

  /// Filtered notifications getirir
  List<team_notifications.NotificationModel> getFilteredNotifications({
    List<team_notifications.NotificationType>? types,
    List<team_notifications.NotificationPriority>? priorities,
    bool? isRead,
    DateTime? since,
  }) {
    var filtered = state.notifications;

    if (types != null && types.isNotEmpty) {
      filtered = filtered.where((n) => types.contains(n.type)).toList();
    }

    if (priorities != null && priorities.isNotEmpty) {
      filtered = filtered.where((n) => priorities.contains(n.priority)).toList();
    }

    if (isRead != null) {
      filtered = filtered.where((n) => n.isRead == isRead).toList();
    }

    if (since != null) {
      filtered = filtered.where((n) => n.createdAt.isAfter(since)).toList();
    }

    return filtered;
  }

}


/// Provider
final fcmNotificationControllerProvider = NotifierProvider<FCMNotificationController, FCMNotificationState>(FCMNotificationController.new);

/// Convenience providers
final unreadNotificationCountProvider = Provider<int>((ref) {
  return ref.watch(fcmNotificationControllerProvider).unreadCount;
});

final hasUnreadNotificationsProvider = Provider<bool>((ref) {
  return ref.watch(fcmNotificationControllerProvider).unreadCount > 0;
});

final notificationSettingsProvider = Provider<team_notifications.NotificationSettings?>((ref) {
  return ref.watch(fcmNotificationControllerProvider).settings;
});