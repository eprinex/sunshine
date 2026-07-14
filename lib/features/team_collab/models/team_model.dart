import 'package:cloud_firestore/cloud_firestore.dart';

enum TeamRole { captain, senior, member, support }

class TeamMember {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final TeamRole role;

  const TeamMember({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    required this.role,
  });

  factory TeamMember.fromMap(String uid, Map<String, dynamic> map) {
    return TeamMember(
      uid: uid,
      displayName: map['displayName'] ?? '',
      photoUrl: map['photoUrl'],
      role: TeamRole.values.firstWhere(
        (r) => r.name == map['role'],
        orElse: () => TeamRole.member,
      ),
    );
  }

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'photoUrl': photoUrl,
        'role': role.name,
      };

  TeamMember copyWith({
    String? uid,
    String? displayName,
    String? photoUrl,
    TeamRole? role,
  }) {
    return TeamMember(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
    );
  }

  bool get isCaptain => role == TeamRole.captain;
  bool get isSenior => role == TeamRole.senior;
  bool get isMember => role == TeamRole.member;
  bool get isSupport => role == TeamRole.support;
  bool get canEdit => role == TeamRole.captain || role == TeamRole.senior;
  bool get canFreeze => role == TeamRole.captain;
  bool get canManageMembers => role == TeamRole.captain;

  String get roleLabel {
    switch (role) {
      case TeamRole.captain:
        return 'Kaptan';
      case TeamRole.senior:
        return 'Kıdemli';
      case TeamRole.member:
        return 'Üye';
      case TeamRole.support:
        return 'Destek';
    }
  }
}

class Team {
  final String id;
  final String name;
  final String createdBy;
  final DateTime createdAt;
  final Map<String, TeamMember> members;
  /// Admin panelden kapatılabilir. Yoksa varsayılan true.
  final bool active;
  /// Pasifken üyeye gösterilen bakım / destek notu.
  final String? maintenanceNote;

  const Team({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.createdAt,
    this.members = const {},
    this.active = true,
    this.maintenanceNote,
  });

  factory Team.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final membersRaw = data['members'] as Map<String, dynamic>? ?? {};
    final members = membersRaw.map(
      (uid, value) => MapEntry(uid, TeamMember.fromMap(uid, Map<String, dynamic>.from(value))),
    );
    return Team(
      id: doc.id,
      name: data['name'] ?? '',
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      members: members,
      active: data['active'] != false,
      maintenanceNote: data['maintenanceNote'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
        'active': active,
        if (maintenanceNote != null) 'maintenanceNote': maintenanceNote,
        'members': members.map((uid, m) => MapEntry(uid, m.toMap())),
      };

  int get memberCount => members.length;

  List<TeamMember> get memberList => members.values.toList();

  TeamMember? getMember(String uid) => members[uid];

  TeamRole? getRole(String uid) => members[uid]?.role;

  bool isMember(String uid) => members.containsKey(uid);

  List<TeamMember> get captains =>
      memberList.where((m) => m.role == TeamRole.captain).toList();

  List<TeamMember> get seniors =>
      memberList.where((m) => m.role == TeamRole.senior).toList();

  List<TeamMember> get regularMembers =>
      memberList.where((m) => m.role == TeamRole.member).toList();
}
