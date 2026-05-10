import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';

/// Takım üyesi detaylı bilgi sınıfı
class TeamMemberInfo {
  final UserModel user;
  final UserRole role;
  final DateTime joinedAt;
  final bool isActive;
  final DateTime? lastActivity;
  final String? currentProject;
  final String? currentFile;

  const TeamMemberInfo({
    required this.user,
    required this.role,
    required this.joinedAt,
    this.isActive = false,
    this.lastActivity,
    this.currentProject,
    this.currentFile,
  });

  /// Kopya oluştur
  TeamMemberInfo copyWith({
    UserModel? user,
    UserRole? role,
    DateTime? joinedAt,
    bool? isActive,
    DateTime? lastActivity,
    String? currentProject,
    String? currentFile,
  }) {
    return TeamMemberInfo(
      user: user ?? this.user,
      role: role ?? this.role,
      joinedAt: joinedAt ?? this.joinedAt,
      isActive: isActive ?? this.isActive,
      lastActivity: lastActivity ?? this.lastActivity,
      currentProject: currentProject ?? this.currentProject,
      currentFile: currentFile ?? this.currentFile,
    );
  }

  /// JSON'dan oluştur
  factory TeamMemberInfo.fromJson(Map<String, dynamic> json) {
    return TeamMemberInfo(
      user: UserModel.fromJson(json['user']),
      role: UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.teamMember,
      ),
      joinedAt: DateTime.parse(json['joinedAt']),
      isActive: json['isActive'] ?? false,
      lastActivity: json['lastActivity'] != null 
          ? DateTime.parse(json['lastActivity'])
          : null,
      currentProject: json['currentProject'],
      currentFile: json['currentFile'],
    );
  }

  /// JSON'a dönüştür
  Map<String, dynamic> toJson() {
    return {
      'user': user.toJson(),
      'role': role.name,
      'joinedAt': joinedAt.toIso8601String(),
      'isActive': isActive,
      'lastActivity': lastActivity?.toIso8601String(),
      'currentProject': currentProject,
      'currentFile': currentFile,
    };
  }

  /// Üye durumu açıklaması
  String get statusDescription {
    if (!isActive) {
      return 'Çevrimdışı';
    }
    
    if (currentProject != null && currentFile != null) {
      return '$currentProject - $currentFile üzerinde çalışıyor';
    } else if (currentProject != null) {
      return '$currentProject projesinde aktif';
    } else {
      return 'Çevrimiçi';
    }
  }

  /// Son aktivite açıklaması
  String get lastActivityDescription {
    if (lastActivity == null) {
      return 'Bilinmiyor';
    }

    final now = DateTime.now();
    final difference = now.difference(lastActivity!);

    if (difference.inMinutes < 1) {
      return 'Az önce';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} dakika önce';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} saat önce';
    } else {
      return '${difference.inDays} gün önce';
    }
  }

  /// Rol rengi (UI için)
  String get roleColor {
    switch (role) {
      case UserRole.teamCaptain:
        return '#FF6B35'; // Turuncu
      case UserRole.admin:
        return '#4ECDC4'; // Teal
      case UserRole.teamMember:
        return '#95E1D3'; // Açık yeşil
    }
  }

  /// Rol ikonu (UI için)
  String get roleIcon {
    switch (role) {
      case UserRole.teamCaptain:
        return '👑'; // Taç
      case UserRole.admin:
        return '⚙️'; // Ayar
      case UserRole.teamMember:
        return '👤'; // Kişi
    }
  }

  @override
  String toString() {
    return 'TeamMemberInfo(user: ${user.displayName}, role: ${role.name}, '
           'isActive: $isActive, currentProject: $currentProject)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TeamMemberInfo &&
           other.user.id == user.id &&
           other.role == role;
  }

  @override
  int get hashCode {
    return user.id.hashCode ^ role.hashCode;
  }
}