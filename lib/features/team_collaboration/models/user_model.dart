import 'package:cloud_firestore/cloud_firestore.dart';

/// Kullanıcı modeli
class UserModel {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String? department;
  final List<String> skills;
  final Map<String, dynamic> preferences;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isOnline;
  final DateTime? lastSeen;
  final String? currentTeamId;
  final String? currentProjectId;
  final Map<String, dynamic> metadata;

  const UserModel({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.department,
    this.skills = const [],
    this.preferences = const {},
    required this.createdAt,
    required this.updatedAt,
    this.isOnline = false,
    this.lastSeen,
    this.currentTeamId,
    this.currentProjectId,
    this.metadata = const {},
  });

  /// ID getter (uid ile aynı)
  String get id => uid;

  /// Firestore'dan oluştur
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      displayName: data['displayName'] ?? '',
      email: data['email'] ?? '',
      photoUrl: data['photoUrl'],
      department: data['department'],
      skills: List<String>.from(data['skills'] ?? []),
      preferences: Map<String, dynamic>.from(data['preferences'] ?? {}),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
      isOnline: data['isOnline'] ?? false,
      lastSeen: data['lastSeen'] != null 
          ? (data['lastSeen'] as Timestamp).toDate() 
          : null,
      currentTeamId: data['currentTeamId'],
      currentProjectId: data['currentProjectId'],
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  /// JSON'dan oluştur
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['uid'] ?? '',
      displayName: json['displayName'] ?? '',
      email: json['email'] ?? '',
      photoUrl: json['photoUrl'],
      department: json['department'],
      skills: List<String>.from(json['skills'] ?? []),
      preferences: Map<String, dynamic>.from(json['preferences'] ?? {}),
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
      isOnline: json['isOnline'] ?? false,
      lastSeen: json['lastSeen'] != null 
          ? DateTime.parse(json['lastSeen']) 
          : null,
      currentTeamId: json['currentTeamId'],
      currentProjectId: json['currentProjectId'],
      metadata: Map<String, dynamic>.from(json['metadata'] ?? {}),
    );
  }

  /// Firestore'a dönüştür
  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'department': department,
      'skills': skills,
      'preferences': preferences,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'isOnline': isOnline,
      'lastSeen': lastSeen != null ? Timestamp.fromDate(lastSeen!) : null,
      'currentTeamId': currentTeamId,
      'currentProjectId': currentProjectId,
      'metadata': metadata,
    };
  }

  /// JSON'a dönüştür
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'department': department,
      'skills': skills,
      'preferences': preferences,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'isOnline': isOnline,
      'lastSeen': lastSeen?.toIso8601String(),
      'currentTeamId': currentTeamId,
      'currentProjectId': currentProjectId,
      'metadata': metadata,
    };
  }

  /// Kopyala
  UserModel copyWith({
    String? uid,
    String? displayName,
    String? email,
    String? photoUrl,
    String? department,
    List<String>? skills,
    Map<String, dynamic>? preferences,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isOnline,
    DateTime? lastSeen,
    String? currentTeamId,
    String? currentProjectId,
    Map<String, dynamic>? metadata,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      department: department ?? this.department,
      skills: skills ?? this.skills,
      preferences: preferences ?? this.preferences,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      currentTeamId: currentTeamId ?? this.currentTeamId,
      currentProjectId: currentProjectId ?? this.currentProjectId,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Kullanıcı aktif mi?
  bool get isActive {
    if (!isOnline) return false;
    if (lastSeen == null) return false;
    
    final now = DateTime.now();
    final diff = now.difference(lastSeen!);
    return diff.inMinutes < 5; // Son 5 dakika içinde aktif
  }

  /// Kullanıcı adı kısaltması (avatar için)
  String get initials {
    final names = displayName.split(' ');
    if (names.length >= 2) {
      return '${names[0][0]}${names[1][0]}'.toUpperCase();
    } else if (names.isNotEmpty) {
      return names[0][0].toUpperCase();
    }
    return 'U';
  }

  /// Kullanıcının skill'leri var mı?
  bool hasSkill(String skill) {
    return skills.contains(skill);
  }

  /// Kullanıcının departmanı belirli bir departman mı?
  bool isInDepartment(String dept) {
    return department?.toLowerCase() == dept.toLowerCase();
  }
}

/// Kullanıcı presence bilgisi (Realtime Database için)
class UserPresence {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final String status; // online, offline, away
  final DateTime lastSeen;
  final String? currentActivity;
  final Map<String, dynamic> metadata;

  const UserPresence({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    required this.status,
    required this.lastSeen,
    this.currentActivity,
    this.metadata = const {},
  });

  /// Realtime Database'den oluştur
  factory UserPresence.fromRealtimeDb(String userId, Map<dynamic, dynamic> data) {
    return UserPresence(
      userId: userId,
      displayName: data['displayName']?.toString() ?? '',
      photoUrl: data['photoUrl']?.toString(),
      status: data['status']?.toString() ?? 'offline',
      lastSeen: DateTime.fromMillisecondsSinceEpoch(data['lastSeen'] ?? 0),
      currentActivity: data['currentActivity']?.toString(),
      metadata: data['metadata'] != null 
          ? Map<String, dynamic>.from(data['metadata'])
          : {},
    );
  }

  /// Realtime Database'e dönüştür
  Map<String, dynamic> toRealtimeDb() {
    return {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status,
      'lastSeen': lastSeen.millisecondsSinceEpoch,
      'currentActivity': currentActivity,
      'metadata': metadata,
    };
  }

  /// Kullanıcı online mı?
  bool get isOnline => status == 'online';

  /// Kullanıcı away mı?
  bool get isAway => status == 'away';

  /// Kullanıcı offline mı?
  bool get isOffline => status == 'offline';
}

/// Takım üyesi bilgisi
class TeamMemberInfo {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final String? department;
  final List<String> skills;
  final String role; // teamCaptain, admin, member
  final DateTime joinedAt;
  final bool isActive;
  final DateTime? lastActivity;

  const TeamMemberInfo({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    this.department,
    this.skills = const [],
    required this.role,
    required this.joinedAt,
    this.isActive = true,
    this.lastActivity,
  });

  /// UserModel'den oluştur
  factory TeamMemberInfo.fromUser(UserModel user, String role, DateTime joinedAt) {
    return TeamMemberInfo(
      userId: user.uid,
      displayName: user.displayName,
      photoUrl: user.photoUrl,
      department: user.department,
      skills: user.skills,
      role: role,
      joinedAt: joinedAt,
      isActive: user.isActive,
      lastActivity: user.lastSeen,
    );
  }

  /// Map'ten oluştur
  factory TeamMemberInfo.fromMap(Map<String, dynamic> map) {
    return TeamMemberInfo(
      userId: map['userId'] ?? '',
      displayName: map['displayName'] ?? '',
      photoUrl: map['photoUrl'],
      department: map['department'],
      skills: List<String>.from(map['skills'] ?? []),
      role: map['role'] ?? 'member',
      joinedAt: DateTime.fromMillisecondsSinceEpoch(map['joinedAt'] ?? 0),
      isActive: map['isActive'] ?? true,
      lastActivity: map['lastActivity'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['lastActivity'])
          : null,
    );
  }

  /// Map'e dönüştür
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'department': department,
      'skills': skills,
      'role': role,
      'joinedAt': joinedAt.millisecondsSinceEpoch,
      'isActive': isActive,
      'lastActivity': lastActivity?.millisecondsSinceEpoch,
    };
  }

  /// Kullanıcı adı kısaltması
  String get initials {
    final names = displayName.split(' ');
    if (names.length >= 2) {
      return '${names[0][0]}${names[1][0]}'.toUpperCase();
    } else if (names.isNotEmpty) {
      return names[0][0].toUpperCase();
    }
    return 'U';
  }

  /// Takım kaptanı mı?
  bool get isTeamCaptain => role == 'teamCaptain';

  /// Admin mi?
  bool get isAdmin => role == 'admin';

  /// Normal üye mi?
  bool get isMember => role == 'member';

  /// Yönetici yetkisi var mı? (kaptan veya admin)
  bool get hasAdminRights => isTeamCaptain || isAdmin;
}