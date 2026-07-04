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
    String? description,
    TaskType? type,
    bool? isCompleted,
    TaskPriority? priority,
    Color? color,
    String? folder,
    double? fontSize,
    FontWeight? fontWeight,
    DateTime? dueDate,
    List<String>? tags,
  }) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      isCompleted: isCompleted ?? this.isCompleted,
      priority: priority ?? this.priority,
      color: color ?? this.color,
      folder: folder ?? this.folder,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      createdAt: createdAt,
      dueDate: dueDate ?? this.dueDate,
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

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        type: TaskType.values.firstWhere((e) => e.name == json['type']),
        isCompleted: json['isCompleted'] as bool? ?? false,
        priority: TaskPriority.values.firstWhere((e) => e.name == json['priority'], orElse: () => TaskPriority.medium),
        color: Color(json['color'] as int? ?? Colors.blue.value),
        folder: json['folder'] as String?,
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 16.0,
        fontWeight: FontWeight.values[json['fontWeight'] as int? ?? 3],
        createdAt: DateTime.parse(json['createdAt'] as String),
        dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate'] as String) : null,
        tags: (json['tags'] as List<dynamic>?)?.cast<String>() ?? [],
      );
}
