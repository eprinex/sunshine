import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';

/// Takım oluşturma için gerekli veri sınıfı
class TeamCreationData {
  final String name;
  final String department;
  final String teamCaptainId;
  final List<String> adminIds;
  final List<String> memberIds;
  final Map<String, dynamic> settings;

  const TeamCreationData({
    required this.name,
    required this.department,
    required this.teamCaptainId,
    this.adminIds = const [],
    this.memberIds = const [],
    this.settings = const {},
  });

  /// Validasyon kontrolü
  bool get isValid {
    return name.trim().isNotEmpty &&
           department.trim().isNotEmpty &&
           teamCaptainId.isNotEmpty;
  }

  /// Validasyon hata mesajı
  String? get validationError {
    if (name.trim().isEmpty) {
      return 'Takım adı boş olamaz';
    }
    if (department.trim().isEmpty) {
      return 'Takım bölümü boş olamaz';
    }
    if (teamCaptainId.isEmpty) {
      return 'Takım kaptanı seçilmelidir';
    }
    return null;
  }

  /// Toplam üye sayısı
  int get totalMemberCount {
    return 1 + adminIds.length + memberIds.length; // +1 for captain
  }

  /// Kopya oluştur
  TeamCreationData copyWith({
    String? name,
    String? department,
    String? teamCaptainId,
    List<String>? adminIds,
    List<String>? memberIds,
    Map<String, dynamic>? settings,
  }) {
    return TeamCreationData(
      name: name ?? this.name,
      department: department ?? this.department,
      teamCaptainId: teamCaptainId ?? this.teamCaptainId,
      adminIds: adminIds ?? this.adminIds,
      memberIds: memberIds ?? this.memberIds,
      settings: settings ?? this.settings,
    );
  }

  @override
  String toString() {
    return 'TeamCreationData(name: $name, department: $department, '
           'captainId: $teamCaptainId, adminCount: ${adminIds.length}, '
           'memberCount: ${memberIds.length})';
  }
}