import 'package:sunshine_life_hub/features/work/models/task_item.dart';

class TaskMetadata {
  final String id;
  final String title;
  final String? description;
  final TaskType type;
  final TaskPriority priority;
  final String? color;
  final String? folder;
  final int? fontSize;
  final String? fontWeight;
  final DateTime createdAt;
  final DateTime? dueDate;
  final List<String> tags;
  final bool isCompleted;

  const TaskMetadata({
    required this.id,
    required this.title,
    this.description,
    required this.type,
    required this.priority,
    this.color,
    this.folder,
    this.fontSize,
    this.fontWeight,
    required this.createdAt,
    this.dueDate,
    required this.tags,
    required this.isCompleted,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (description != null) 'description': description,
        'type': type.name,
        'priority': priority.name,
        if (color != null) 'color': color,
        if (folder != null) 'folder': folder,
        if (fontSize != null) 'fontSize': fontSize,
        if (fontWeight != null) 'fontWeight': fontWeight,
        'createdAt': createdAt.toIso8601String(),
        if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
        'tags': tags,
        'isCompleted': isCompleted,
      };

  factory TaskMetadata.fromJson(Map<String, dynamic> json) => TaskMetadata(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        type: TaskType.values.firstWhere((e) => e.name == json['type']),
        priority: TaskPriority.values.firstWhere((e) => e.name == json['priority']),
        color: json['color'] as String?,
        folder: json['folder'] as String?,
        fontSize: json['fontSize'] as int?,
        fontWeight: json['fontWeight'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate'] as String) : null,
        tags: (json['tags'] as List<dynamic>).cast<String>(),
        isCompleted: json['isCompleted'] as bool,
      );

  factory TaskMetadata.fromTaskItem(TaskItem task) => TaskMetadata(
        id: task.id,
        title: task.title,
        description: task.description,
        type: task.type,
        priority: task.priority,
        color: task.color.value.toString(),
        folder: task.folder,
        fontSize: task.fontSize.toInt(),
        fontWeight: task.fontWeight.index.toString(),
        createdAt: task.createdAt,
        dueDate: task.dueDate,
        tags: task.tags,
        isCompleted: task.isCompleted,
      );
}
