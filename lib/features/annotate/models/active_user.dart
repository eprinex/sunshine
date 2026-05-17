import 'package:firebase_database/firebase_database.dart';

enum UserPresenceStatus {
  online,
  away,
  busy,
  offline,
}

class ActiveUser {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final UserPresenceStatus status;
  final DateTime lastSeen;
  final String? currentFile;
  final String? currentLayer;
  final Map<String, dynamic>? cursorPosition;
  final String? projectId;

  const ActiveUser({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    required this.status,
    required this.lastSeen,
    this.currentFile,
    this.currentLayer,
    this.cursorPosition,
    this.projectId,
  });

  factory ActiveUser.fromRealtimeDb(String userId, Map<dynamic, dynamic> data) {
    return ActiveUser(
      userId: userId,
      displayName: data['displayName'] ?? 'Bilinmeyen Kullanıcı',
      photoUrl: data['photoUrl'],
      status: UserPresenceStatus.values.firstWhere(
        (s) => s.name == data['status']?.toString(),
        orElse: () => UserPresenceStatus.offline,
      ),
      lastSeen: data['lastSeen'] != null
          ? DateTime.fromMillisecondsSinceEpoch((data['lastSeen'] as num).toInt())
          : DateTime.now(),
      currentFile: data['currentFile'],
      currentLayer: data['currentLayer'],
      cursorPosition: data['cursorPosition'] != null
          ? Map<String, dynamic>.from(data['cursorPosition'])
          : null,
      projectId: data['projectId'],
    );
  }

  Map<String, dynamic> toRealtimeDb() {
    return {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status.name,
      'lastSeen': ServerValue.timestamp,
      'currentFile': currentFile,
      'currentLayer': currentLayer,
      'cursorPosition': cursorPosition,
      'projectId': projectId,
    };
  }

  ActiveUser copyWith({
    String? userId,
    String? displayName,
    String? photoUrl,
    UserPresenceStatus? status,
    DateTime? lastSeen,
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? cursorPosition,
    String? projectId,
  }) {
    return ActiveUser(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      status: status ?? this.status,
      lastSeen: lastSeen ?? this.lastSeen,
      currentFile: currentFile ?? this.currentFile,
      currentLayer: currentLayer ?? this.currentLayer,
      cursorPosition: cursorPosition ?? this.cursorPosition,
      projectId: projectId ?? this.projectId,
    );
  }

  bool get isOnline => status == UserPresenceStatus.online;

  bool get isActive {
    final now = DateTime.now();
    final difference = now.difference(lastSeen);
    return difference.inMinutes <= 5 && isOnline;
  }

  String get statusDescription {
    switch (status) {
      case UserPresenceStatus.online:
        return 'Çevrimiçi';
      case UserPresenceStatus.away:
        return 'Uzakta';
      case UserPresenceStatus.busy:
        return 'Meşgul';
      case UserPresenceStatus.offline:
        return 'Çevrimdışı';
    }
  }

  String get activityDescription {
    if (currentFile != null && currentLayer != null) {
      return '$currentFile - $currentLayer katmanında çalışıyor';
    } else if (currentFile != null) {
      return '$currentFile dosyasında çalışıyor';
    } else if (projectId != null) {
      return 'Projede aktif';
    } else {
      return statusDescription;
    }
  }

  String get lastSeenDescription {
    final now = DateTime.now();
    final difference = now.difference(lastSeen);

    if (isOnline) {
      return 'Şimdi çevrimiçi';
    } else if (difference.inMinutes < 1) {
      return 'Az önce görüldü';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} dakika önce görüldü';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} saat önce görüldü';
    } else {
      return '${difference.inDays} gün önce görüldü';
    }
  }

  String get statusColor {
    switch (status) {
      case UserPresenceStatus.online:
        return '#4CAF50';
      case UserPresenceStatus.away:
        return '#FF9800';
      case UserPresenceStatus.busy:
        return '#F44336';
      case UserPresenceStatus.offline:
        return '#9E9E9E';
    }
  }

  @override
  String toString() {
    return 'ActiveUser(userId: $userId, displayName: $displayName, '
        'status: ${status.name}, currentFile: $currentFile)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ActiveUser && other.userId == userId;
  }

  @override
  int get hashCode => userId.hashCode;
}
