class TaskMetadata {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String type; // 'todo' or 'note'
  final bool isCompleted;
  final String priority; // 'low', 'medium', 'high'
  final int colorValue;
  final String? folder;
  final double fontSize;
  final int fontWeight;
  final DateTime createdAt;
  final DateTime? dueDate;
  final DateTime? updatedAt;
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
    this.updatedAt,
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
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        'tags': tags,
      };

  /// Tolerant parser — eski yedeklerde `color` / eksik alanlar olabilir.
  factory TaskMetadata.fromJson(Map<String, dynamic> json) {
    final colorRaw = json['colorValue'] ?? json['color'];
    final createdRaw = json['createdAt'];
    DateTime createdAt;
    if (createdRaw is String) {
      createdAt = DateTime.tryParse(createdRaw) ?? DateTime.now();
    } else {
      createdAt = DateTime.now();
    }

    DateTime? dueDate;
    final dueRaw = json['dueDate'];
    if (dueRaw is String && dueRaw.isNotEmpty) {
      dueDate = DateTime.tryParse(dueRaw);
    }

    final typeRaw = (json['type'] as String?)?.toLowerCase() ?? 'todo';
    final type = (typeRaw == 'note' || typeRaw == 'todo') ? typeRaw : 'todo';

    return TaskMetadata(
      id: (json['id'] as String?) ?? 'unknown_${createdAt.millisecondsSinceEpoch}',
      userId: (json['userId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Başlıksız',
      description: json['description'] as String?,
      type: type,
      isCompleted: json['isCompleted'] as bool? ?? false,
      priority: (json['priority'] as String?) ?? 'medium',
      colorValue: colorRaw is num ? colorRaw.toInt() : 0xFF2196F3,
      folder: json['folder'] as String?,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 16.0,
      fontWeight: (json['fontWeight'] as num?)?.toInt() ?? 3,
      createdAt: createdAt,
      dueDate: dueDate,
      updatedAt: json['updatedAt'] is String
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          const [],
    );
  }

  /// SharedPreferences / TaskItem JSON formatına çevir.
  Map<String, dynamic> toTaskItemJson() => {
        'id': id,
        'title': title,
        if (description != null) 'description': description,
        'type': type,
        'isCompleted': isCompleted,
        'priority': priority,
        'color': colorValue,
        if (folder != null) 'folder': folder,
        'fontSize': fontSize,
        'fontWeight': fontWeight.clamp(0, 8),
        'createdAt': createdAt.toIso8601String(),
        if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        'tags': tags,
      };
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
        userId: (json['userId'] as String?) ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}
