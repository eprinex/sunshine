import 'package:cloud_firestore/cloud_firestore.dart';

enum TeamFolderItemType { folder, image, canvas, canvas3d, pdf }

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
  final String? note;
  final int? colorValue;
  final bool accessAll;
  final List<String> viewerIds;
  final List<String> editorIds;
  final DateTime? projectDate;
  final String? projectNote;
  final DateTime? deletedAt;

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
    this.note,
    this.colorValue,
    this.accessAll = true,
    this.viewerIds = const [],
    this.editorIds = const [],
    this.projectDate,
    this.projectNote,
    this.deletedAt,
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
      note: data['note'],
      colorValue: data['colorValue'],
      accessAll: data['accessAll'] ?? true,
      viewerIds: List<String>.from(data['viewerIds'] ?? []),
      editorIds: List<String>.from(data['editorIds'] ?? []),
      projectDate: (data['projectDate'] as Timestamp?)?.toDate(),
      projectNote: data['projectNote'],
      deletedAt: (data['deletedAt'] as Timestamp?)?.toDate(),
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
        'note': note,
        'colorValue': colorValue,
        'accessAll': accessAll,
        'viewerIds': viewerIds,
        'editorIds': editorIds,
        'projectDate': projectDate != null ? Timestamp.fromDate(projectDate!) : null,
        'projectNote': projectNote,
        if (deletedAt != null) 'deletedAt': Timestamp.fromDate(deletedAt!),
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
    String? note,
    int? colorValue,
    bool? accessAll,
    List<String>? viewerIds,
    List<String>? editorIds,
    DateTime? projectDate,
    String? projectNote,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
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
      note: note ?? this.note,
      colorValue: colorValue ?? this.colorValue,
      accessAll: accessAll ?? this.accessAll,
      viewerIds: viewerIds ?? this.viewerIds,
      editorIds: editorIds ?? this.editorIds,
      projectDate: projectDate ?? this.projectDate,
      projectNote: projectNote ?? this.projectNote,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  bool canAccess(String uid, {required bool isCaptain}) {
    if (isCaptain) return true;
    if (accessAll) return true;
    if (createdBy == uid) return true;
    if (viewerIds.contains(uid) || editorIds.contains(uid)) return true;
    return false;
  }

  bool canEditFolder(String uid, {required bool isCaptain}) {
    if (isCaptain) return true;
    if (createdBy == uid) return true;
    return editorIds.contains(uid);
  }

  bool get isFolder => type == TeamFolderItemType.folder;
  bool get isImage => type == TeamFolderItemType.image;
  bool get isCanvas => type == TeamFolderItemType.canvas;
  bool get isCanvas3d => type == TeamFolderItemType.canvas3d;
  bool get isPdf => type == TeamFolderItemType.pdf;
  bool get isProject => isImage || isCanvas || isCanvas3d || isPdf;
  bool get isTrashed => deletedAt != null;

  /// Çöp kutusunda kalan gün (0–30).
  int get trashDaysLeft {
    if (deletedAt == null) return 30;
    final days = DateTime.now().difference(deletedAt!).inDays;
    return (30 - days).clamp(0, 30);
  }
}
