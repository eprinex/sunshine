import 'package:cloud_firestore/cloud_firestore.dart';

enum TeamFolderItemType { folder, image, canvas }

class TeamFolderItem {
  final String id;
  final String teamId;
  final String name;
  final TeamFolderItemType type;
  final String? parentId;
  final DateTime createdAt;
  final String createdBy;
  final String? imagePath;
  final String? projectId;
  final List<String> childIds;

  const TeamFolderItem({
    required this.id,
    required this.teamId,
    required this.name,
    required this.type,
    this.parentId,
    required this.createdAt,
    required this.createdBy,
    this.imagePath,
    this.projectId,
    this.childIds = const [],
  });

  factory TeamFolderItem.fromFirestore(DocumentSnapshot doc, String teamId) {
    final data = doc.data() as Map<String, dynamic>;
    return TeamFolderItem(
      id: doc.id,
      teamId: teamId,
      name: data['name'] ?? '',
      type: TeamFolderItemType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => TeamFolderItemType.folder,
      ),
      parentId: data['parentId'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: data['createdBy'] ?? '',
      imagePath: data['imagePath'],
      projectId: data['projectId'],
      childIds: List<String>.from(data['childIds'] ?? []),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'type': type.name,
        'parentId': parentId,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': createdBy,
        'imagePath': imagePath,
        'projectId': projectId,
        'childIds': childIds,
      };

  TeamFolderItem copyWith({
    String? id,
    String? teamId,
    String? name,
    TeamFolderItemType? type,
    String? parentId,
    DateTime? createdAt,
    String? createdBy,
    String? imagePath,
    String? projectId,
    List<String>? childIds,
  }) {
    return TeamFolderItem(
      id: id ?? this.id,
      teamId: teamId ?? this.teamId,
      name: name ?? this.name,
      type: type ?? this.type,
      parentId: parentId ?? this.parentId,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      imagePath: imagePath ?? this.imagePath,
      projectId: projectId ?? this.projectId,
      childIds: childIds ?? this.childIds,
    );
  }

  bool get isFolder => type == TeamFolderItemType.folder;
  bool get isImage => type == TeamFolderItemType.image;
  bool get isCanvas => type == TeamFolderItemType.canvas;
  bool get isProject => isImage || isCanvas;
}
