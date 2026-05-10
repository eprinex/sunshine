import 'package:cloud_firestore/cloud_firestore.dart';

/// Notification türleri
enum NotificationType {
  teamInvite,        // Takım davetiyesi
  messageReceived,   // Yeni mesaj
  callIncoming,      // Gelen arama
  callMissed,        // Kaçırılan arama
  projectUpdate,     // Proje güncellemesi
  drawingUpdate,     // Çizim güncellemesi
  systemAlert,       // Sistem uyarısı
  taskAssigned,      // Görev atandı
  milestoneReached,  // Kilometre taşına ulaşıldı
  milestoneCompleted, // Kilometre taşı tamamlandı
  userJoined,        // Kullanıcı katıldı
  userLeft,          // Kullanıcı ayrıldı
  canvasFrozen,      // Canvas donduruldu
  canvasUnfrozen,    // Canvas açıldı
  fileShared,        // Dosya paylaşıldı
}

/// Notification öncelik seviyeleri
enum NotificationPriority {
  low,      // Düşük öncelik
  normal,   // Normal öncelik
  high,     // Yüksek öncelik
  urgent,   // Acil
}

/// Notification model
class NotificationModel {
  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final NotificationPriority priority;
  final List<NotificationAction> actions;
  final DateTime createdAt;
  final DateTime? readAt;
  final DateTime? expiresAt;
  final bool isRead;
  final bool isActionable;
  final String? imageUrl;
  final String? soundName;
  final Map<String, dynamic> metadata;

  const NotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    this.data = const {},
    this.priority = NotificationPriority.normal,
    this.actions = const [],
    required this.createdAt,
    this.readAt,
    this.expiresAt,
    this.isRead = false,
    this.isActionable = false,
    this.imageUrl,
    this.soundName,
    this.metadata = const {},
  });

  /// Firestore'dan oluştur
  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      type: NotificationType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => NotificationType.systemAlert,
      ),
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      data: Map<String, dynamic>.from(data['data'] ?? {}),
      priority: NotificationPriority.values.firstWhere(
        (e) => e.name == data['priority'],
        orElse: () => NotificationPriority.normal,
      ),
      actions: (data['actions'] as List<dynamic>?)
          ?.map((action) => NotificationAction.fromMap(action))
          .toList() ?? [],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      readAt: data['readAt'] != null 
          ? (data['readAt'] as Timestamp).toDate() 
          : null,
      expiresAt: data['expiresAt'] != null 
          ? (data['expiresAt'] as Timestamp).toDate() 
          : null,
      isRead: data['isRead'] ?? false,
      isActionable: data['isActionable'] ?? false,
      imageUrl: data['imageUrl'],
      soundName: data['soundName'],
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  /// Firestore'a dönüştür
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'type': type.name,
      'title': title,
      'body': body,
      'data': data,
      'priority': priority.name,
      'actions': actions.map((action) => action.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'readAt': readAt != null ? Timestamp.fromDate(readAt!) : null,
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'isRead': isRead,
      'isActionable': isActionable,
      'imageUrl': imageUrl,
      'soundName': soundName,
      'metadata': metadata,
    };
  }

  /// Kopyala
  NotificationModel copyWith({
    String? id,
    String? userId,
    NotificationType? type,
    String? title,
    String? body,
    Map<String, dynamic>? data,
    NotificationPriority? priority,
    List<NotificationAction>? actions,
    DateTime? createdAt,
    DateTime? readAt,
    DateTime? expiresAt,
    bool? isRead,
    bool? isActionable,
    String? imageUrl,
    String? soundName,
    Map<String, dynamic>? metadata,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      title: title ?? this.title,
      body: body ?? this.body,
      data: data ?? this.data,
      priority: priority ?? this.priority,
      actions: actions ?? this.actions,
      createdAt: createdAt ?? this.createdAt,
      readAt: readAt ?? this.readAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isRead: isRead ?? this.isRead,
      isActionable: isActionable ?? this.isActionable,
      imageUrl: imageUrl ?? this.imageUrl,
      soundName: soundName ?? this.soundName,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Okunmamış mı?
  bool get isUnread => !isRead;

  /// Aksiyonları var mı?
  bool get hasActions => actions.isNotEmpty;

  /// Süresi dolmuş mu?
  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  /// Acil mi?
  bool get isUrgent => priority == NotificationPriority.urgent;
}

/// Notification action
class NotificationAction {
  final String id;
  final String title;
  final String action;
  final Map<String, dynamic> data;
  final String? icon;
  final bool isActionable;
  final bool isDestructive;

  const NotificationAction({
    required this.id,
    required this.title,
    required this.action,
    this.data = const {},
    this.icon,
    this.isActionable = true,
    this.isDestructive = false,
  });

  /// Map'ten oluştur
  factory NotificationAction.fromMap(Map<String, dynamic> map) {
    return NotificationAction(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      action: map['action'] ?? '',
      data: Map<String, dynamic>.from(map['data'] ?? {}),
      icon: map['icon'],
      isActionable: map['isActionable'] ?? true,
      isDestructive: map['isDestructive'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'action': action,
      'data': data,
      'icon': icon,
      'isActionable': isActionable,
      'isDestructive': isDestructive,
    };
  }
}

/// Notification ayarları
class NotificationSettings {
  final String userId;
  final bool enablePushNotifications;
  final bool enableInAppNotifications;
  final bool enableSoundNotifications;
  final bool enableVibrationNotifications;
  final Map<NotificationType, bool> typeSettings;
  final Map<NotificationPriority, bool> prioritySettings;
  final List<String> mutedChannels;
  final List<String> mutedProjects;
  final TimeOfDay? quietHoursStart;
  final TimeOfDay? quietHoursEnd;
  final DateTime updatedAt;

  const NotificationSettings({
    required this.userId,
    this.enablePushNotifications = true,
    this.enableInAppNotifications = true,
    this.enableSoundNotifications = true,
    this.enableVibrationNotifications = true,
    this.typeSettings = const {},
    this.prioritySettings = const {},
    this.mutedChannels = const [],
    this.mutedProjects = const [],
    this.quietHoursStart,
    this.quietHoursEnd,
    required this.updatedAt,
  });

  /// Firestore'dan oluştur
  factory NotificationSettings.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    // Type settings'i parse et
    final typeSettingsMap = <NotificationType, bool>{};
    final typeSettingsData = data['typeSettings'] as Map<String, dynamic>?;
    if (typeSettingsData != null) {
      for (final entry in typeSettingsData.entries) {
        final type = NotificationType.values
            .where((e) => e.name == entry.key)
            .firstOrNull;
        if (type != null) {
          typeSettingsMap[type] = entry.value as bool;
        }
      }
    }

    // Priority settings'i parse et
    final prioritySettingsMap = <NotificationPriority, bool>{};
    final prioritySettingsData = data['prioritySettings'] as Map<String, dynamic>?;
    if (prioritySettingsData != null) {
      for (final entry in prioritySettingsData.entries) {
        final priority = NotificationPriority.values
            .where((e) => e.name == entry.key)
            .firstOrNull;
        if (priority != null) {
          prioritySettingsMap[priority] = entry.value as bool;
        }
      }
    }

    // Quiet hours parse et
    TimeOfDay? quietHoursStart;
    TimeOfDay? quietHoursEnd;
    
    final quietStartData = data['quietHoursStart'] as Map<String, dynamic>?;
    if (quietStartData != null) {
      quietHoursStart = TimeOfDay(
        hour: quietStartData['hour'] ?? 0,
        minute: quietStartData['minute'] ?? 0,
      );
    }

    final quietEndData = data['quietHoursEnd'] as Map<String, dynamic>?;
    if (quietEndData != null) {
      quietHoursEnd = TimeOfDay(
        hour: quietEndData['hour'] ?? 0,
        minute: quietEndData['minute'] ?? 0,
      );
    }

    return NotificationSettings(
      userId: data['userId'] ?? '',
      enablePushNotifications: data['enablePushNotifications'] ?? true,
      enableInAppNotifications: data['enableInAppNotifications'] ?? true,
      enableSoundNotifications: data['enableSoundNotifications'] ?? true,
      enableVibrationNotifications: data['enableVibrationNotifications'] ?? true,
      typeSettings: typeSettingsMap,
      prioritySettings: prioritySettingsMap,
      mutedChannels: List<String>.from(data['mutedChannels'] ?? []),
      mutedProjects: List<String>.from(data['mutedProjects'] ?? []),
      quietHoursStart: quietHoursStart,
      quietHoursEnd: quietHoursEnd,
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  /// Firestore'a dönüştür
  Map<String, dynamic> toFirestore() {
    // Type settings'i serialize et
    final typeSettingsData = <String, bool>{};
    for (final entry in typeSettings.entries) {
      typeSettingsData[entry.key.name] = entry.value;
    }

    // Priority settings'i serialize et
    final prioritySettingsData = <String, bool>{};
    for (final entry in prioritySettings.entries) {
      prioritySettingsData[entry.key.name] = entry.value;
    }

    return {
      'userId': userId,
      'enablePushNotifications': enablePushNotifications,
      'enableInAppNotifications': enableInAppNotifications,
      'enableSoundNotifications': enableSoundNotifications,
      'enableVibrationNotifications': enableVibrationNotifications,
      'typeSettings': typeSettingsData,
      'prioritySettings': prioritySettingsData,
      'mutedChannels': mutedChannels,
      'mutedProjects': mutedProjects,
      'quietHoursStart': quietHoursStart != null ? {
        'hour': quietHoursStart!.hour,
        'minute': quietHoursStart!.minute,
      } : null,
      'quietHoursEnd': quietHoursEnd != null ? {
        'hour': quietHoursEnd!.hour,
        'minute': quietHoursEnd!.minute,
      } : null,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  /// Kopyala
  NotificationSettings copyWith({
    String? userId,
    bool? enablePushNotifications,
    bool? enableInAppNotifications,
    bool? enableSoundNotifications,
    bool? enableVibrationNotifications,
    Map<NotificationType, bool>? typeSettings,
    Map<NotificationPriority, bool>? prioritySettings,
    List<String>? mutedChannels,
    List<String>? mutedProjects,
    TimeOfDay? quietHoursStart,
    TimeOfDay? quietHoursEnd,
    DateTime? updatedAt,
  }) {
    return NotificationSettings(
      userId: userId ?? this.userId,
      enablePushNotifications: enablePushNotifications ?? this.enablePushNotifications,
      enableInAppNotifications: enableInAppNotifications ?? this.enableInAppNotifications,
      enableSoundNotifications: enableSoundNotifications ?? this.enableSoundNotifications,
      enableVibrationNotifications: enableVibrationNotifications ?? this.enableVibrationNotifications,
      typeSettings: typeSettings ?? this.typeSettings,
      prioritySettings: prioritySettings ?? this.prioritySettings,
      mutedChannels: mutedChannels ?? this.mutedChannels,
      mutedProjects: mutedProjects ?? this.mutedProjects,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Notification type enabled mı?
  bool isTypeEnabled(NotificationType type) {
    return typeSettings[type] ?? true;
  }

  /// Priority enabled mı?
  bool isPriorityEnabled(NotificationPriority priority) {
    return prioritySettings[priority] ?? true;
  }

  /// Channel muted mı?
  bool isChannelMuted(String channelId) {
    return mutedChannels.contains(channelId);
  }

  /// Project muted mı?
  bool isProjectMuted(String projectId) {
    return mutedProjects.contains(projectId);
  }

  /// Quiet hours içinde mi?
  bool isInQuietHours() {
    if (quietHoursStart == null || quietHoursEnd == null) return false;
    
    final now = TimeOfDay.now();
    final start = quietHoursStart!;
    final end = quietHoursEnd!;
    
    // Aynı gün içinde
    if (start.hour < end.hour || (start.hour == end.hour && start.minute < end.minute)) {
      return _isTimeInRange(now, start, end);
    }
    // Gece yarısını geçiyor
    else {
      return _isTimeInRange(now, start, const TimeOfDay(hour: 23, minute: 59)) ||
             _isTimeInRange(now, const TimeOfDay(hour: 0, minute: 0), end);
    }
  }

  bool _isTimeInRange(TimeOfDay time, TimeOfDay start, TimeOfDay end) {
    final timeMinutes = time.hour * 60 + time.minute;
    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;
    
    return timeMinutes >= startMinutes && timeMinutes <= endMinutes;
  }
}

/// FCM Token model
class FCMToken {
  final String userId;
  final String token;
  final String platform;
  final String? deviceId;
  final String? appVersion;
  final DateTime createdAt;
  final DateTime lastUsed;
  final bool isActive;

  const FCMToken({
    required this.userId,
    required this.token,
    required this.platform,
    this.deviceId,
    this.appVersion,
    required this.createdAt,
    required this.lastUsed,
    this.isActive = true,
  });

  /// Firestore'dan oluştur
  factory FCMToken.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FCMToken(
      userId: data['userId'] ?? '',
      token: data['token'] ?? '',
      platform: data['platform'] ?? '',
      deviceId: data['deviceId'],
      appVersion: data['appVersion'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      lastUsed: (data['lastUsed'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
    );
  }

  /// Firestore'a dönüştür
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'token': token,
      'platform': platform,
      'deviceId': deviceId,
      'appVersion': appVersion,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastUsed': Timestamp.fromDate(lastUsed),
      'isActive': isActive,
    };
  }
}

/// TimeOfDay extension for Material import
class TimeOfDay {
  final int hour;
  final int minute;

  const TimeOfDay({required this.hour, required this.minute});

  static TimeOfDay now() {
    final now = DateTime.now();
    return TimeOfDay(hour: now.hour, minute: now.minute);
  }
}