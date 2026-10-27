import 'package:sunshine_life_hub/core/utils/text_sanitizer.dart';

class FolderItem {
  final String id;
  final String name;
  final FolderItemType type;
  final String? parentId;
  final DateTime createdAt;
  final String? imagePath; // For image projects
  final String? projectId; // Linked project id for image/canvas
  final List<String> childIds; // For folders
  final int? colorValue; // Folder color (ARGB)
  final DateTime? deletedAt; // For trash functionality
  final DateTime? updatedAt;

  static const Object _unset = Object();

  const FolderItem({
    required this.id,
    required this.name,
    required this.type,
    this.parentId,
    required this.createdAt,
    this.imagePath,
    this.projectId,
    this.childIds = const [],
    this.colorValue,
    this.deletedAt,
    this.updatedAt,
  });

  // Count statistics
  Map<String, int> getStats(Map<String, FolderItem> allItems, {Map<String, int>? measurementCache}) {
    int images = 0;
    int canvases = 0;
    int measurements = 0;

    void countRecursive(String folderId) {
      final item = allItems[folderId];
      if (item == null || item.deletedAt != null) return;

      if (item.type == FolderItemType.image || item.type == FolderItemType.pdf) {
        images++;
        // Get measurement count from cache if available
        if (measurementCache != null && item.projectId != null) {
          measurements += measurementCache[item.projectId] ?? 0;
        }
      } else if (item.type == FolderItemType.canvas) {
        canvases++;
        // Get measurement count from cache if available
        if (measurementCache != null && item.projectId != null) {
          measurements += measurementCache[item.projectId] ?? 0;
        }
      }

      if (item.type == FolderItemType.folder) {
        for (final childId in item.childIds) {
          countRecursive(childId);
        }
      }
    }

    if (type == FolderItemType.folder) {
      for (final childId in childIds) {
        countRecursive(childId);
      }
    } else {
      // For individual items (not folders)
      if (measurementCache != null && projectId != null) {
        measurements = measurementCache[projectId] ?? 0;
      }
    }

    return {
      'images': images,
      'canvases': canvases,
      'measurements': measurements,
    };
  }
  
  String? get thumbnailPath => imagePath;

  FolderItem copyWith({
    String? id,
    String? name,
    FolderItemType? type,
    String? parentId,
    DateTime? createdAt,
    String? imagePath,
    String? projectId,
    List<String>? childIds,
    int? colorValue,
    Object? deletedAt = _unset,
    DateTime? updatedAt,
  }) {
    return FolderItem(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      parentId: parentId ?? this.parentId,
      createdAt: createdAt ?? this.createdAt,
      imagePath: imagePath ?? this.imagePath,
      projectId: projectId ?? this.projectId,
      childIds: childIds ?? this.childIds,
      colorValue: colorValue ?? this.colorValue,
      deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        if (parentId != null) 'parentId': parentId,
        'createdAt': createdAt.toIso8601String(),
        if (imagePath != null) 'imagePath': imagePath,
        if (projectId != null) 'projectId': projectId,
        'childIds': childIds,
        if (colorValue != null) 'colorValue': colorValue,
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };

  static FolderItem fromJson(Map<String, dynamic> json) => FolderItem(
        id: json['id'] as String,
        name: sanitizeDisplayText(json['name'] as String),
        type: FolderItemType.values.firstWhere((e) => e.name == json['type']),
        parentId: json['parentId'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        imagePath: json['imagePath'] as String?,
        projectId: json['projectId'] as String?,
        childIds: (json['childIds'] as List?)?.cast<String>() ?? [],
        colorValue: json['colorValue'] as int?,
        deletedAt: json['deletedAt'] != null ? DateTime.parse(json['deletedAt'] as String) : null,
        updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'] as String) : null,
      );
}

enum FolderItemType {
  folder,
  image,
  canvas,
  pdf,
}
