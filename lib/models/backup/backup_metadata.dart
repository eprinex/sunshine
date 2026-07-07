import 'backup_enums.dart';

class BackupMetadata {
  final String userId;
  final DateTime timestamp;
  final String version;
  final int projectCount;
  final int taskCount;
  final int photoCount;
  final int annotationCount;
  final int totalSizeBytes;
  final BackupType type;

  const BackupMetadata({
    required this.userId,
    required this.timestamp,
    required this.version,
    required this.projectCount,
    required this.taskCount,
    required this.photoCount,
    required this.annotationCount,
    required this.totalSizeBytes,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'timestamp': timestamp.toIso8601String(),
        'version': version,
        'projectCount': projectCount,
        'taskCount': taskCount,
        'photoCount': photoCount,
        'annotationCount': annotationCount,
        'totalSizeBytes': totalSizeBytes,
        'type': type.name,
      };

  factory BackupMetadata.fromJson(Map<String, dynamic> json) => BackupMetadata(
        userId: json['userId'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        version: json['version'] as String,
        projectCount: json['projectCount'] as int,
        taskCount: json['taskCount'] as int,
        photoCount: json['photoCount'] as int,
        annotationCount: json['annotationCount'] as int,
        totalSizeBytes: json['totalSizeBytes'] as int,
        type: BackupType.values.firstWhere((e) => e.name == json['type']),
      );

  /// Kullanıcıya gösterilecek yedek türü etiketi.
  String get typeLabel =>
      type == BackupType.full ? 'Tam yedek' : 'Otomatik güncelleme';

  bool get isAutoBackup => type == BackupType.delta;
}
