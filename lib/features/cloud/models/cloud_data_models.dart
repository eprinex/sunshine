import 'dart:typed_data';

/// Proje verisi modeli
class ProjectData {
  final String id;
  final String name;
  final String description;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final List<String> imageIds;
  final List<String> measurementIds;
  final List<String> canvasIds;
  final Map<String, dynamic> metadata;
  final String checksum;

  const ProjectData({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.modifiedAt,
    required this.imageIds,
    required this.measurementIds,
    required this.canvasIds,
    required this.metadata,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'createdAt': createdAt.toIso8601String(),
        'modifiedAt': modifiedAt.toIso8601String(),
        'imageIds': imageIds,
        'measurementIds': measurementIds,
        'canvasIds': canvasIds,
        'metadata': metadata,
        'checksum': checksum,
      };

  factory ProjectData.fromJson(Map<String, dynamic> json) => ProjectData(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        modifiedAt: DateTime.parse(json['modifiedAt'] as String),
        imageIds: List<String>.from(json['imageIds'] as List),
        measurementIds: List<String>.from(json['measurementIds'] as List),
        canvasIds: List<String>.from(json['canvasIds'] as List),
        metadata: Map<String, dynamic>.from(json['metadata'] as Map),
        checksum: json['checksum'] as String,
      );

  ProjectData copyWith({
    String? id,
    String? name,
    String? description,
    DateTime? createdAt,
    DateTime? modifiedAt,
    List<String>? imageIds,
    List<String>? measurementIds,
    List<String>? canvasIds,
    Map<String, dynamic>? metadata,
    String? checksum,
  }) =>
      ProjectData(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        createdAt: createdAt ?? this.createdAt,
        modifiedAt: modifiedAt ?? this.modifiedAt,
        imageIds: imageIds ?? this.imageIds,
        measurementIds: measurementIds ?? this.measurementIds,
        canvasIds: canvasIds ?? this.canvasIds,
        metadata: metadata ?? this.metadata,
        checksum: checksum ?? this.checksum,
      );
}

/// Resim verisi modeli
class ImageData {
  final String id;
  final String filename;
  final String path;
  final int size;
  final String mimeType;
  final DateTime uploadedAt;
  final Map<String, dynamic> metadata;
  final String checksum;
  final String? thumbnailPath;

  const ImageData({
    required this.id,
    required this.filename,
    required this.path,
    required this.size,
    required this.mimeType,
    required this.uploadedAt,
    required this.metadata,
    required this.checksum,
    this.thumbnailPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'filename': filename,
        'path': path,
        'size': size,
        'mimeType': mimeType,
        'uploadedAt': uploadedAt.toIso8601String(),
        'metadata': metadata,
        'checksum': checksum,
        'thumbnailPath': thumbnailPath,
      };

  factory ImageData.fromJson(Map<String, dynamic> json) => ImageData(
        id: json['id'] as String,
        filename: json['filename'] as String,
        path: json['path'] as String,
        size: json['size'] as int,
        mimeType: json['mimeType'] as String,
        uploadedAt: DateTime.parse(json['uploadedAt'] as String),
        metadata: Map<String, dynamic>.from(json['metadata'] as Map),
        checksum: json['checksum'] as String,
        thumbnailPath: json['thumbnailPath'] as String?,
      );
}

/// Ölçüm verisi modeli
class MeasurementData {
  final String id;
  final String projectId;
  final String type;
  final Map<String, dynamic> values;
  final DateTime recordedAt;
  final String unit;
  final Map<String, dynamic> metadata;
  final String checksum;

  const MeasurementData({
    required this.id,
    required this.projectId,
    required this.type,
    required this.values,
    required this.recordedAt,
    required this.unit,
    required this.metadata,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'projectId': projectId,
        'type': type,
        'values': values,
        'recordedAt': recordedAt.toIso8601String(),
        'unit': unit,
        'metadata': metadata,
        'checksum': checksum,
      };

  factory MeasurementData.fromJson(Map<String, dynamic> json) =>
      MeasurementData(
        id: json['id'] as String,
        projectId: json['projectId'] as String,
        type: json['type'] as String,
        values: Map<String, dynamic>.from(json['values'] as Map),
        recordedAt: DateTime.parse(json['recordedAt'] as String),
        unit: json['unit'] as String,
        metadata: Map<String, dynamic>.from(json['metadata'] as Map),
        checksum: json['checksum'] as String,
      );
}

/// Canvas verisi modeli
class CanvasData {
  final String id;
  final String projectId;
  final Uint8List canvasState;
  final DateTime modifiedAt;
  final Map<String, dynamic> properties;
  final String checksum;

  const CanvasData({
    required this.id,
    required this.projectId,
    required this.canvasState,
    required this.modifiedAt,
    required this.properties,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'projectId': projectId,
        'canvasState': canvasState.toList(),
        'modifiedAt': modifiedAt.toIso8601String(),
        'properties': properties,
        'checksum': checksum,
      };

  factory CanvasData.fromJson(Map<String, dynamic> json) => CanvasData(
        id: json['id'] as String,
        projectId: json['projectId'] as String,
        canvasState: Uint8List.fromList(
            List<int>.from(json['canvasState'] as List)),
        modifiedAt: DateTime.parse(json['modifiedAt'] as String),
        properties: Map<String, dynamic>.from(json['properties'] as Map),
        checksum: json['checksum'] as String,
      );
}

/// Uygulama ayarları modeli
class AppSettings {
  final String userId;
  final Map<String, dynamic> preferences;
  final String theme;
  final String language;
  final DateTime lastModified;
  final String checksum;

  const AppSettings({
    required this.userId,
    required this.preferences,
    required this.theme,
    required this.language,
    required this.lastModified,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'preferences': preferences,
        'theme': theme,
        'language': language,
        'lastModified': lastModified.toIso8601String(),
        'checksum': checksum,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        userId: json['userId'] as String,
        preferences: Map<String, dynamic>.from(json['preferences'] as Map),
        theme: json['theme'] as String,
        language: json['language'] as String,
        lastModified: DateTime.parse(json['lastModified'] as String),
        checksum: json['checksum'] as String,
      );
}