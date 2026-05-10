class AnnotationMetadata {
  final String id;
  final String projectId;
  final String type;
  final Map<String, dynamic> data;
  final DateTime createdAt;

  const AnnotationMetadata({
    required this.id,
    required this.projectId,
    required this.type,
    required this.data,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'projectId': projectId,
        'type': type,
        'data': data,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AnnotationMetadata.fromJson(Map<String, dynamic> json) => AnnotationMetadata(
        id: json['id'] as String,
        projectId: json['projectId'] as String,
        type: json['type'] as String,
        data: json['data'] as Map<String, dynamic>,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
