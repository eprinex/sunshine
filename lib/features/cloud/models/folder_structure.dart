/// Google Drive klasör yapısı ve dosya organizasyonu
class FolderStructure {
  static const String rootFolder = 'SunshineLifeHub';
  
  /// Ana klasörler
  static const String projectsFolder = '$rootFolder/projects';
  static const String imagesFolder = '$rootFolder/images';
  static const String measurementsFolder = '$rootFolder/measurements';
  static const String canvasFolder = '$rootFolder/canvas';
  static const String settingsFolder = '$rootFolder/settings';
  static const String documentsFolder = '$rootFolder/documents';
  static const String drawingsFolder = '$rootFolder/drawings';
  
  /// Sistem dosyaları
  static const String manifest = '$rootFolder/manifest.json';
  static const String userProfile = '$rootFolder/user_profile.json';
  static const String appSettings = '$rootFolder/app_settings.json';
  
  /// Gerekli klasörler listesi
  static const List<String> requiredFolders = [
    rootFolder,
    projectsFolder,
    imagesFolder,
    measurementsFolder,
    canvasFolder,
    settingsFolder,
    documentsFolder,
    drawingsFolder,
  ];
  
  /// Kullanıcı bazlı klasör yolu oluştur
  static String getUserFolder(String userId) => '$rootFolder/$userId';
  
  static String getUserProjectsFolder(String userId) => '${getUserFolder(userId)}/projects';
  static String getUserImagesFolder(String userId) => '${getUserFolder(userId)}/images';
  static String getUserMeasurementsFolder(String userId) => '${getUserFolder(userId)}/measurements';
  static String getUserCanvasFolder(String userId) => '${getUserFolder(userId)}/canvas';
  static String getUserSettingsFolder(String userId) => '${getUserFolder(userId)}/settings';
  static String getUserDocumentsFolder(String userId) => '${getUserFolder(userId)}/documents';
  static String getUserDrawingsFolder(String userId) => '${getUserFolder(userId)}/drawings';
  
  /// Dosya adı oluşturma yardımcıları
  static String createProjectFileName(String projectId, DateTime timestamp) {
    return 'project_${projectId}_${timestamp.millisecondsSinceEpoch}.json';
  }
  
  static String createImageFileName(String imageId, DateTime timestamp, String extension) {
    return 'image_${imageId}_${timestamp.millisecondsSinceEpoch}.$extension';
  }
  
  static String createMeasurementFileName(String measurementId, DateTime timestamp) {
    return 'measurement_${measurementId}_${timestamp.millisecondsSinceEpoch}.json';
  }
  
  static String createCanvasFileName(String canvasId, DateTime timestamp) {
    return 'canvas_${canvasId}_${timestamp.millisecondsSinceEpoch}.json';
  }
  
  static String createSettingsFileName(DateTime timestamp) {
    return 'settings_${timestamp.millisecondsSinceEpoch}.json';
  }
  
  static String createDocumentFileName(String documentId, DateTime timestamp, String extension) {
    return 'document_${documentId}_${timestamp.millisecondsSinceEpoch}.$extension';
  }
  
  static String createDrawingFileName(String drawingId, DateTime timestamp, String extension) {
    return 'drawing_${drawingId}_${timestamp.millisecondsSinceEpoch}.$extension';
  }
}

/// Sync manifest modeli
class SyncManifest {
  final String version;
  final DateTime createdAt;
  final DateTime lastModified;
  final String userId;
  final Map<String, FileInfo> files;
  final Map<String, dynamic> metadata;

  const SyncManifest({
    required this.version,
    required this.createdAt,
    required this.lastModified,
    required this.userId,
    required this.files,
    required this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'createdAt': createdAt.toIso8601String(),
        'lastModified': lastModified.toIso8601String(),
        'userId': userId,
        'files': files.map((key, value) => MapEntry(key, value.toJson())),
        'metadata': metadata,
      };

  factory SyncManifest.fromJson(Map<String, dynamic> json) => SyncManifest(
        version: json['version'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        lastModified: DateTime.parse(json['lastModified'] as String),
        userId: json['userId'] as String,
        files: (json['files'] as Map<String, dynamic>).map(
          (key, value) => MapEntry(key, FileInfo.fromJson(value as Map<String, dynamic>)),
        ),
        metadata: Map<String, dynamic>.from(json['metadata'] as Map),
      );
}

/// Dosya bilgisi modeli
class FileInfo {
  final String path;
  final String checksum;
  final int size;
  final DateTime modifiedAt;
  final String type;
  final Map<String, String> metadata;

  const FileInfo({
    required this.path,
    required this.checksum,
    required this.size,
    required this.modifiedAt,
    required this.type,
    required this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'checksum': checksum,
        'size': size,
        'modifiedAt': modifiedAt.toIso8601String(),
        'type': type,
        'metadata': metadata,
      };

  factory FileInfo.fromJson(Map<String, dynamic> json) => FileInfo(
        path: json['path'] as String,
        checksum: json['checksum'] as String,
        size: json['size'] as int,
        modifiedAt: DateTime.parse(json['modifiedAt'] as String),
        type: json['type'] as String,
        metadata: Map<String, String>.from(json['metadata'] as Map),
      );
}