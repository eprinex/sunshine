class TaskMetadata {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String type;  // 'todo' or 'note'
  final bool isCompleted;
  final String priority;  // 'low', 'medium', 'high'
  final int colorValue;
  final String? folder;
  final double fontSize;
  final int fontWeight;
  final DateTime createdAt;
  final DateTime? dueDate;
  final List<String> tags;

  const TaskMetadata({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.type,
    required this.isCompleted,
    required this.priority,
    required this.colorValue,
    this.folder,
    required this.fontSize,
    required this.fontWeight,
    required this.createdAt,
    this.dueDate,
    required this.tags,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'title': title,
        if (description != null) 'description': description,
        'type': type,
        'isCompleted': isCompleted,
        'priority': priority,
        'colorValue': colorValue,
        if (folder != null) 'folder': folder,
        'fontSize': fontSize,
        'fontWeight': fontWeight,
        'createdAt': createdAt.toIso8601String(),
        if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
        'tags': tags,
      };

  factory TaskMetadata.fromJson(Map<String, dynamic> json) => TaskMetadata(
        id: json['id'] as String,
        userId: json['userId'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        type: json['type'] as String,
        isCompleted: json['isCompleted'] as bool? ?? false,
        priority: json['priority'] as String? ?? 'medium',
        colorValue: (json['colorValue'] as num).toInt(),
        folder: json['folder'] as String?,
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 16.0,
        fontWeight: (json['fontWeight'] as num?)?.toInt() ?? 3,
        createdAt: DateTime.parse(json['createdAt'] as String),
        dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate'] as String) : null,
        tags: (json['tags'] as List<dynamic>?)?.cast<String>() ?? [],
      );
}

class FolderMetadata {
  final String name;
  final String userId;
  final DateTime createdAt;

  const FolderMetadata({
    required this.name,
    required this.userId,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'userId': userId,
        'createdAt': createdAt.toIso8601String(),
      };

  factory FolderMetadata.fromJson(Map<String, dynamic> json) => FolderMetadata(
        name: json['name'] as String,
        userId: json['userId'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
