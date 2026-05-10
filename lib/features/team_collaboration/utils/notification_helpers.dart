import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart';

/// Notification Helper Functions
class NotificationHelpers {
  
  /// Team invite notification oluşturur
  static NotificationModel createTeamInviteNotification({
    required String userId,
    required String teamName,
    required String inviterName,
    required String teamId,
    required String inviteId,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.teamInvite,
      title: 'Takım Daveti',
      body: '$inviterName sizi "$teamName" takımına davet etti',
      data: {
        'teamId': teamId,
        'inviteId': inviteId,
        'inviterName': inviterName,
        'teamName': teamName,
      },
      priority: NotificationPriority.high,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'accept_invite',
          title: 'Kabul Et',
          action: 'join_team',
        ),
        const NotificationAction(
          id: 'decline_invite',
          title: 'Reddet',
          action: 'decline_team',
          isDestructive: true,
        ),
      ],
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
  }

  /// Message notification oluşturur
  static NotificationModel createMessageNotification({
    required String userId,
    required String senderName,
    required String message,
    required String channelId,
    required String channelName,
    String? imageUrl,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.messageReceived,
      title: '$senderName - $channelName',
      body: message,
      data: {
        'channelId': channelId,
        'channelName': channelName,
        'senderName': senderName,
      },
      priority: NotificationPriority.normal,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'reply_message',
          title: 'Yanıtla',
          action: 'reply_message',
        ),
      ],
      createdAt: DateTime.now(),
      imageUrl: imageUrl,
    );
  }

  /// Call notification oluşturur
  static NotificationModel createCallNotification({
    required String userId,
    required String callerName,
    required String callId,
    required bool isIncoming,
    String? callerAvatar,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: isIncoming ? NotificationType.callIncoming : NotificationType.callMissed,
      title: isIncoming ? 'Gelen Arama' : 'Kaçırılan Arama',
      body: isIncoming ? '$callerName arıyor...' : '$callerName tarafından kaçırılan arama',
      data: {
        'callId': callId,
        'callerName': callerName,
        'isIncoming': isIncoming,
      },
      priority: isIncoming ? NotificationPriority.urgent : NotificationPriority.high,
      isActionable: isIncoming,
      actions: isIncoming ? [
        const NotificationAction(
          id: 'accept_call',
          title: 'Kabul Et',
          action: 'accept_call',
        ),
        const NotificationAction(
          id: 'reject_call',
          title: 'Reddet',
          action: 'reject_call',
          isDestructive: true,
        ),
      ] : [],
      createdAt: DateTime.now(),
      imageUrl: callerAvatar,
      soundName: isIncoming ? 'call_ringtone' : null,
      expiresAt: isIncoming ? DateTime.now().add(const Duration(seconds: 30)) : null,
    );
  }

  /// Project update notification oluşturur
  static NotificationModel createProjectUpdateNotification({
    required String userId,
    required String projectName,
    required String updateType,
    required String updaterName,
    required String projectId,
    String? description,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.projectUpdate,
      title: 'Proje Güncellemesi',
      body: '$updaterName "$projectName" projesinde $updateType',
      data: {
        'projectId': projectId,
        'projectName': projectName,
        'updateType': updateType,
        'updaterName': updaterName,
        'description': description,
      },
      priority: NotificationPriority.normal,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'view_project',
          title: 'Projeyi Görüntüle',
          action: 'view_project',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Drawing update notification oluşturur
  static NotificationModel createDrawingUpdateNotification({
    required String userId,
    required String editorName,
    required String canvasName,
    required String canvasId,
    required String updateType,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.drawingUpdate,
      title: 'Çizim Güncellemesi',
      body: '$editorName "$canvasName" üzerinde $updateType',
      data: {
        'canvasId': canvasId,
        'canvasName': canvasName,
        'editorName': editorName,
        'updateType': updateType,
      },
      priority: NotificationPriority.low,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'open_canvas',
          title: 'Canvas\'ı Aç',
          action: 'open_canvas',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Canvas freeze notification oluşturur
  static NotificationModel createCanvasFreezeNotification({
    required String userId,
    required String captainName,
    required String canvasName,
    required String canvasId,
    required bool isFrozen,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: isFrozen ? NotificationType.canvasFrozen : NotificationType.canvasUnfrozen,
      title: isFrozen ? 'Canvas Donduruldu' : 'Canvas Açıldı',
      body: '$captainName "$canvasName" canvas\'ını ${isFrozen ? 'dondurdu' : 'açtı'}',
      data: {
        'canvasId': canvasId,
        'canvasName': canvasName,
        'captainName': captainName,
        'isFrozen': isFrozen,
      },
      priority: NotificationPriority.high,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'open_canvas',
          title: 'Canvas\'ı Görüntüle',
          action: 'open_canvas',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// File share notification oluşturur
  static NotificationModel createFileShareNotification({
    required String userId,
    required String sharerName,
    required String fileName,
    required String fileId,
    required String fileType,
    required int fileSize,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.fileShared,
      title: 'Dosya Paylaşıldı',
      body: '$sharerName "$fileName" dosyasını paylaştı',
      data: {
        'fileId': fileId,
        'fileName': fileName,
        'fileType': fileType,
        'fileSize': fileSize,
        'sharerName': sharerName,
      },
      priority: NotificationPriority.normal,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'download_file',
          title: 'İndir',
          action: 'download_file',
        ),
        const NotificationAction(
          id: 'view_file',
          title: 'Görüntüle',
          action: 'view_file',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Task assignment notification oluşturur
  static NotificationModel createTaskAssignmentNotification({
    required String userId,
    required String taskTitle,
    required String assignerName,
    required String taskId,
    required String projectId,
    DateTime? dueDate,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.taskAssigned,
      title: 'Yeni Görev Atandı',
      body: '$assignerName size "$taskTitle" görevini atadı',
      data: {
        'taskId': taskId,
        'taskTitle': taskTitle,
        'assignerName': assignerName,
        'projectId': projectId,
        'dueDate': dueDate?.toIso8601String(),
      },
      priority: NotificationPriority.high,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'view_task',
          title: 'Görevi Görüntüle',
          action: 'view_task',
        ),
        const NotificationAction(
          id: 'accept_task',
          title: 'Kabul Et',
          action: 'accept_task',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Milestone completion notification oluşturur
  static NotificationModel createMilestoneNotification({
    required String userId,
    required String milestoneName,
    required String projectName,
    required String projectId,
    required String completedBy,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.milestoneCompleted,
      title: 'Kilometre Taşı Tamamlandı',
      body: '$completedBy "$projectName" projesinde "$milestoneName" kilometre taşını tamamladı',
      data: {
        'projectId': projectId,
        'projectName': projectName,
        'milestoneName': milestoneName,
        'completedBy': completedBy,
      },
      priority: NotificationPriority.normal,
      isActionable: true,
      actions: [
        const NotificationAction(
          id: 'view_project',
          title: 'Projeyi Görüntüle',
          action: 'view_project',
        ),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// System alert notification oluşturur
  static NotificationModel createSystemAlertNotification({
    required String userId,
    required String alertTitle,
    required String alertMessage,
    required NotificationPriority priority,
    Map<String, dynamic>? additionalData,
  }) {
    return NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      type: NotificationType.systemAlert,
      title: alertTitle,
      body: alertMessage,
      data: additionalData ?? {},
      priority: priority,
      createdAt: DateTime.now(),
    );
  }

  /// Notification'ı format eder (preview için)
  static String formatNotificationPreview(NotificationModel notification) {
    final timeAgo = _formatTimeAgo(notification.createdAt);
    return '${notification.title} • $timeAgo';
  }

  /// Time ago formatı
  static String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Şimdi';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}dk';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}sa';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}g';
    } else {
      return '${(difference.inDays / 7).floor()}h';
    }
  }

  /// Notification priority'ye göre renk döndürür
  static Color getPriorityColor(NotificationPriority priority) {
    switch (priority) {
      case NotificationPriority.urgent:
        return const Color(0xFFD32F2F); // Red
      case NotificationPriority.high:
        return const Color(0xFFFF9800); // Orange
      case NotificationPriority.normal:
        return const Color(0xFF2196F3); // Blue
      case NotificationPriority.low:
        return const Color(0xFF9E9E9E); // Grey
    }
  }

  /// Notification type'a göre icon döndürür
  static IconData getTypeIcon(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return Icons.group_add;
      case NotificationType.projectUpdate:
        return Icons.update;
      case NotificationType.messageReceived:
        return Icons.message;
      case NotificationType.callIncoming:
        return Icons.call;
      case NotificationType.callMissed:
        return Icons.call_missed;
      case NotificationType.drawingUpdate:
        return Icons.draw;
      case NotificationType.canvasFrozen:
        return Icons.lock;
      case NotificationType.canvasUnfrozen:
        return Icons.lock_open;
      case NotificationType.fileShared:
        return Icons.share;
      case NotificationType.taskAssigned:
        return Icons.assignment;
      case NotificationType.milestoneCompleted:
        return Icons.flag;
      case NotificationType.milestoneReached:
        return Icons.emoji_events;
      case NotificationType.userJoined:
        return Icons.person_add;
      case NotificationType.userLeft:
        return Icons.person_remove;
      case NotificationType.systemAlert:
        return Icons.warning;
    }
  }

  /// Notification validation
  static bool isValidNotification(NotificationModel notification) {
    // Basic validation
    if (notification.title.isEmpty || notification.body.isEmpty) {
      return false;
    }

    // Expiry check
    if (notification.isExpired) {
      return false;
    }

    // Action validation
    for (final action in notification.actions) {
      if (action.id.isEmpty || action.title.isEmpty || action.action.isEmpty) {
        return false;
      }
    }

    return true;
  }

  /// Notification grouping (aynı type'daki notification'ları gruplar)
  static Map<NotificationType, List<NotificationModel>> groupNotificationsByType(
    List<NotificationModel> notifications,
  ) {
    final grouped = <NotificationType, List<NotificationModel>>{};
    
    for (final notification in notifications) {
      grouped.putIfAbsent(notification.type, () => []).add(notification);
    }
    
    return grouped;
  }

  /// Unread notification count by type
  static Map<NotificationType, int> getUnreadCountByType(
    List<NotificationModel> notifications,
  ) {
    final counts = <NotificationType, int>{};
    
    for (final notification in notifications) {
      if (notification.isUnread) {
        counts[notification.type] = (counts[notification.type] ?? 0) + 1;
      }
    }
    
    return counts;
  }
}