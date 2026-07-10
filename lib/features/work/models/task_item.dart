import 'package:flutter/material.dart';

enum TaskType { todo, note }
enum TaskPriority { low, medium, high }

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
  final List<String> tags;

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
    this.tags = const [],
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
    List<String>? tags,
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
      tags: tags ?? this.tags,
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
        'tags': tags,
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
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          const [],
    );
  }
}
