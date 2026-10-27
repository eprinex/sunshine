import 'package:flutter/material.dart';

enum TaskType { todo, note }

enum TaskPriority { low, medium, high }

/// A durable reference to a document stored in a team workspace.
///
/// The reference deliberately includes the team/project IDs so the app can
/// enforce current membership when it later resolves the file. A URL is only a
/// convenience for a currently authorized download, not the source of truth.
class DocumentAttachment {
  final String name;
  final String mimeType;
  final String sourceTeamId;
  final String sourceProjectId;
  final String? previewUrl;

  const DocumentAttachment({
    required this.name,
    required this.mimeType,
    required this.sourceTeamId,
    required this.sourceProjectId,
    this.previewUrl,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'mimeType': mimeType,
    'sourceTeamId': sourceTeamId,
    'sourceProjectId': sourceProjectId,
    if (previewUrl != null) 'previewUrl': previewUrl,
  };

  factory DocumentAttachment.fromJson(Map<String, dynamic> json) {
    return DocumentAttachment(
      name: json['name'] as String? ?? 'Dosya',
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      sourceTeamId: json['sourceTeamId'] as String? ?? '',
      sourceProjectId: json['sourceProjectId'] as String? ?? '',
      previewUrl: json['previewUrl'] as String?,
    );
  }
}

class TaskItem {
  final String id;
  final String title;
  final String? description;
  final TaskType type;
  final bool isCompleted;
  final TaskPriority priority;
  final Color color;
  final String? folder;
  final double fontSize;
  final FontWeight fontWeight;
  final DateTime createdAt;
  final DateTime? dueDate;
  final DateTime? updatedAt;
  final List<String> tags;
  final List<DocumentAttachment> attachments;

  static const Object _unset = Object();

  const TaskItem({
    required this.id,
    required this.title,
    this.description,
    required this.type,
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
    this.color = Colors.blue,
    this.folder,
    this.fontSize = 16.0,
    this.fontWeight = FontWeight.normal,
    required this.createdAt,
    this.dueDate,
    this.updatedAt,
    this.tags = const [],
    this.attachments = const [],
  });

  TaskItem copyWith({
    String? title,
    Object? description = _unset,
    TaskType? type,
    bool? isCompleted,
    TaskPriority? priority,
    Color? color,
    Object? folder = _unset,
    double? fontSize,
    FontWeight? fontWeight,
    Object? dueDate = _unset,
    DateTime? updatedAt,
    List<String>? tags,
    List<DocumentAttachment>? attachments,
  }) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      description: identical(description, _unset)
          ? this.description
          : description as String?,
      type: type ?? this.type,
      isCompleted: isCompleted ?? this.isCompleted,
      priority: priority ?? this.priority,
      color: color ?? this.color,
      folder: identical(folder, _unset) ? this.folder : folder as String?,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      createdAt: createdAt,
      dueDate: identical(dueDate, _unset) ? this.dueDate : dueDate as DateTime?,
      updatedAt: updatedAt ?? this.updatedAt,
      tags: tags ?? this.tags,
      attachments: attachments ?? this.attachments,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    if (description != null) 'description': description,
    'type': type.name,
    'isCompleted': isCompleted,
    'priority': priority.name,
    'color': color.toARGB32(),
    if (folder != null) 'folder': folder,
    'fontSize': fontSize,
    'fontWeight': fontWeight.index,
    'createdAt': createdAt.toIso8601String(),
    if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    'tags': tags,
    if (attachments.isNotEmpty)
      'attachments': attachments
          .map((attachment) => attachment.toJson())
          .toList(),
  };

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final typeName = (json['type'] as String?)?.toLowerCase();
    final type = TaskType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => TaskType.todo,
    );
    final priority = TaskPriority.values.firstWhere(
      (e) => e.name == json['priority'],
      orElse: () => TaskPriority.medium,
    );
    final colorRaw = json['color'] ?? json['colorValue'];
    final colorInt = colorRaw is num ? colorRaw.toInt() : 0xFF2196F3;
    final fw = (json['fontWeight'] as num?)?.toInt() ?? 3;
    final fwIndex = fw.clamp(0, FontWeight.values.length - 1);

    return TaskItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      type: type,
      isCompleted: json['isCompleted'] as bool? ?? false,
      priority: priority,
      color: Color(colorInt),
      folder: json['folder'] as String?,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 16.0,
      fontWeight: FontWeight.values[fwIndex],
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          const [],
      attachments:
          (json['attachments'] as List<dynamic>?)
              ?.whereType<Map>()
              .map(
                (item) => DocumentAttachment.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList() ??
          const [],
    );
  }
}
