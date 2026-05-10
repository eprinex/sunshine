import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_action.dart';

enum UserRole {
  teamMember,    // Sadece görüntüleme yetkisi
  admin,         // Çizim/tasarım düzenleme yetkisi
  teamCaptain    // Tüm yetkiler + undo/freeze kontrolü
}

class TeamModel {
  final String id;
  final String name;
  final String department; // Zorunlu alan
  final String teamCaptainId; // Zorunlu alan
  final List<String> adminIds;
  final List<String> memberIds;
  final String? description;
  final Map<String, dynamic> settings;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<String, dynamic> metadata;

  const TeamModel({
    required this.id,
    required this.name,
    required this.department,
    required this.teamCaptainId,
    required this.adminIds,
    required this.memberIds,
    this.description,
    this.settings = const {},
    required this.createdAt,
    required this.updatedAt,
    this.metadata = const {},
  });

  // Toplam üye sayısı
  int get totalMemberCount => adminIds.length + memberIds.length + 1; // +1 for captain

  factory TeamModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TeamModel(
      id: doc.id,
      name: data['name'] ?? '',
      department: data['department'] ?? '',
      teamCaptainId: data['teamCaptainId'] ?? '',
      adminIds: List<String>.from(data['adminIds'] ?? []),
      memberIds: List<String>.from(data['memberIds'] ?? []),
      description: data['description'],
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  factory TeamModel.fromFirestoreMap(String id, Map<String, dynamic> data) {
    return TeamModel(
      id: id,
      name: data['name'] ?? '',
      department: data['department'] ?? '',
      teamCaptainId: data['teamCaptainId'] ?? '',
      adminIds: List<String>.from(data['adminIds'] ?? []),
      memberIds: List<String>.from(data['memberIds'] ?? []),
      description: data['description'],
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'department': department,
      'teamCaptainId': teamCaptainId,
      'adminIds': adminIds,
      'memberIds': memberIds,
      'description': description,
      'settings': settings,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'metadata': metadata,
    };
  }

  TeamModel copyWith({
    String? id,
    String? name,
    String? department,
    String? teamCaptainId,
    List<String>? adminIds,
    List<String>? memberIds,
    String? description,
    Map<String, dynamic>? settings,
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, dynamic>? metadata,
  }) {
    return TeamModel(
      id: id ?? this.id,
      name: name ?? this.name,
      department: department ?? this.department,
      teamCaptainId: teamCaptainId ?? this.teamCaptainId,
      adminIds: adminIds ?? this.adminIds,
      memberIds: memberIds ?? this.memberIds,
      description: description ?? this.description,
      settings: settings ?? this.settings,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      metadata: metadata ?? this.metadata,
    );
  }

  // Kullanıcının bu takımdaki rolünü döndürür
  UserRole getUserRole(String userId) {
    if (teamCaptainId == userId) return UserRole.teamCaptain;
    if (adminIds.contains(userId)) return UserRole.admin;
    if (memberIds.contains(userId)) return UserRole.teamMember;
    throw Exception('User not found in team');
  }

  // Kullanıcının belirli bir işlemi yapma yetkisi var mı?
  bool canUserPerformAction(String userId, TeamAction action) {
    final role = getUserRole(userId);
    
    switch (action) {
      case TeamAction.viewDrawings:
        return true; // Tüm roller görüntüleme yapabilir
      case TeamAction.editDrawings:
        return role == UserRole.admin || role == UserRole.teamCaptain;
      case TeamAction.deleteDrawings:
        return role == UserRole.admin || role == UserRole.teamCaptain;
      case TeamAction.manageTeam:
        return role == UserRole.admin || role == UserRole.teamCaptain;
      case TeamAction.undoChanges:
      case TeamAction.freezeCanvas:
        return role == UserRole.teamCaptain;
      default:
        // Varsayılan olarak admin veya takım kaptanı yetkisine sahip olmayı gerektir
        return role == UserRole.admin || role == UserRole.teamCaptain;
    }
  }
}

// TeamAction is defined in team_action.dart
// TeamCreationData is defined in team_creation_data.dart