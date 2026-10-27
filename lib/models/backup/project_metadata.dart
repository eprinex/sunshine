import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';

class ProjectMetadata {
  final String id;
  final String name;
  final ProjectType type;
  final String? photoStorageUrl;
  final DateTime createdAt;
  final DateTime? lastModified;
  final DateTime? updatedAt;
  final int annotationCount;
  final bool editLocked;

  // PDF projects: raw (uncompressed) source PDF + page info
  final String? pdfStorageUrl;
  final int? pdfPageIndex;
  final int? pdfPageCount;
  final List<int>? pdfPages; // Included pages for multi-page PDF projects

  // Folder hierarchy fields
  final String? folderItemId;   // FolderItem.id (may differ from projectId)
  final String? parentId;       // Parent folder's folderItemId
  final List<String> childIds;  // Child folderItemIds (for folder type)
  final int? colorValue;        // Folder color
  final FolderItemType? folderItemType; // folder | image | canvas

  const ProjectMetadata({
    required this.id,
    required this.name,
    required this.type,
    this.photoStorageUrl,
    required this.createdAt,
    this.lastModified,
    this.updatedAt,
    required this.annotationCount,
    this.editLocked = false,
    this.pdfStorageUrl,
    this.pdfPageIndex,
    this.pdfPageCount,
    this.pdfPages,
    this.folderItemId,
    this.parentId,
    this.childIds = const [],
    this.colorValue,
    this.folderItemType,
  });

  ProjectMetadata copyWith({
    String? photoStorageUrl,
    DateTime? lastModified,
    String? pdfStorageUrl,
    int? pdfPageIndex,
    int? pdfPageCount,
    List<int>? pdfPages,
  }) => ProjectMetadata(
        id: id,
        name: name,
        type: type,
        photoStorageUrl: photoStorageUrl ?? this.photoStorageUrl,
        createdAt: createdAt,
        lastModified: lastModified ?? this.lastModified,
        updatedAt: updatedAt,
        annotationCount: annotationCount,
        editLocked: editLocked,
        pdfStorageUrl: pdfStorageUrl ?? this.pdfStorageUrl,
        pdfPageIndex: pdfPageIndex ?? this.pdfPageIndex,
        pdfPageCount: pdfPageCount ?? this.pdfPageCount,
        pdfPages: pdfPages ?? this.pdfPages,
        folderItemId: folderItemId,
        parentId: parentId,
        childIds: childIds,
        colorValue: colorValue,
        folderItemType: folderItemType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        if (photoStorageUrl != null) 'photoStorageUrl': photoStorageUrl,
        'createdAt': createdAt.toIso8601String(),
        if (lastModified != null) 'lastModified': lastModified!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        'annotationCount': annotationCount,
        'editLocked': editLocked,
        if (pdfStorageUrl != null) 'pdfStorageUrl': pdfStorageUrl,
        if (pdfPageIndex != null) 'pdfPageIndex': pdfPageIndex,
        if (pdfPageCount != null) 'pdfPageCount': pdfPageCount,
        if (pdfPages != null) 'pdfPages': pdfPages,
        if (folderItemId != null) 'folderItemId': folderItemId,
        if (parentId != null) 'parentId': parentId,
        'childIds': childIds,
        if (colorValue != null) 'colorValue': colorValue,
        if (folderItemType != null) 'folderItemType': folderItemType!.name,
      };

  factory ProjectMetadata.fromJson(Map<String, dynamic> json) => ProjectMetadata(
        id: json['id'] as String,
        name: json['name'] as String,
        type: ProjectType.values.firstWhere((e) => e.name == json['type']),
        photoStorageUrl: json['photoStorageUrl'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        lastModified: json['lastModified'] != null ? DateTime.parse(json['lastModified'] as String) : null,
        updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'] as String) : null,
        annotationCount: json['annotationCount'] as int,
        editLocked: json['editLocked'] as bool? ?? false,
        pdfStorageUrl: json['pdfStorageUrl'] as String?,
        pdfPageIndex: (json['pdfPageIndex'] as num?)?.toInt(),
        pdfPageCount: (json['pdfPageCount'] as num?)?.toInt(),
        pdfPages: (json['pdfPages'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList(),
        folderItemId: json['folderItemId'] as String?,
        parentId: json['parentId'] as String?,
        childIds: (json['childIds'] as List?)?.cast<String>() ?? [],
        colorValue: json['colorValue'] as int?,
        folderItemType: json['folderItemType'] != null
            ? FolderItemType.values.firstWhere((e) => e.name == json['folderItemType'])
            : null,
      );
}
