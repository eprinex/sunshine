import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../models/folder_structure.dart';
import '../models/cloud_data_models.dart';
import '../interfaces/cloud_interfaces.dart';

/// Dosya organizasyonu ve naming convention servisi
class FileOrganizationService implements IFileManager, IMetadataManager {
  
  /// Proje için dosya yolu oluştur
  static String generateProjectPath(String projectId) {
    final timestamp = DateTime.now();
    return '${FolderStructure.projectsFolder}/${FolderStructure.createProjectFileName(projectId, timestamp)}';
  }

  /// Resim için dosya yolu oluştur
  static String generateImagePath(String projectId, String imageId, {String extension = 'jpg'}) {
    final timestamp = DateTime.now();
    return '${FolderStructure.imagesFolder}/${FolderStructure.createImageFileName(imageId, timestamp, extension)}';
  }

  /// Ölçüm için dosya yolu oluştur
  static String generateMeasurementPath(String projectId, String measurementId) {
    final timestamp = DateTime.now();
    return '${FolderStructure.measurementsFolder}/${FolderStructure.createMeasurementFileName(measurementId, timestamp)}';
  }

  /// Canvas için dosya yolu oluştur
  static String generateCanvasPath(String projectId, String canvasId) {
    final timestamp = DateTime.now();
    return '${FolderStructure.canvasFolder}/${FolderStructure.createCanvasFileName(canvasId, timestamp)}';
  }

  /// Yedek dosyası için yol oluştur
  static String generateBackupPath(DateTime date, {bool isWeekly = false}) {
    final prefix = isWeekly ? 'weekly_backup' : 'daily_backup';
    return '${FolderStructure.rootFolder}/${prefix}_${date.millisecondsSinceEpoch}.json';
  }

  /// Dosya adından timestamp çıkar
  static DateTime? extractTimestampFromFilename(String filename) {
    final regex = RegExp(r'_(\d+)\.?');
    final match = regex.firstMatch(filename);
    if (match != null) {
      final timestamp = int.tryParse(match.group(1)!);
      if (timestamp != null) {
        return DateTime.fromMillisecondsSinceEpoch(timestamp);
      }
    }
    return null;
  }

  /// Dosya tipini uzantıdan belirle
  static String getMimeTypeFromExtension(String extension) {
    switch (extension.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'json':
        return 'application/json';
      case 'canvas':
        return 'application/octet-stream';
      default:
        return 'application/octet-stream';
    }
  }

  @override
  Future<String> calculateChecksum(Uint8List data) async {
    // SHA-256 checksum hesapla
    final digest = await _computeSha256(data);
    return digest;
  }

  @override
  Future<Uint8List> compressData(Uint8List data) async {
    // Basit compression (gerçek uygulamada gzip kullanılabilir)
    // Şimdilik veriyi olduğu gibi döndür
    return data;
  }

  @override
  Future<Uint8List> decompressData(Uint8List data) async {
    // Basit decompression
    // Şimdilik veriyi olduğu gibi döndür
    return data;
  }

  @override
  Future<bool> validateChecksum(Uint8List data, String expectedChecksum) async {
    final actualChecksum = await calculateChecksum(data);
    return actualChecksum == expectedChecksum;
  }

  @override
  Future<Map<String, String>> generateMetadata(String filePath, Uint8List data) async {
    final checksum = await calculateChecksum(data);
    final filename = filePath.split('/').last;
    final extension = filename.contains('.') 
        ? filename.split('.').last 
        : '';
    
    return {
      'filename': filename,
      'size': data.length.toString(),
      'checksum': checksum,
      'mimeType': getMimeTypeFromExtension(extension),
      'createdAt': DateTime.now().toIso8601String(),
      'version': '1.0',
    };
  }

  @override
  Future<bool> validateMetadata(Map<String, String> metadata) async {
    final requiredFields = ['filename', 'size', 'checksum', 'mimeType', 'createdAt'];
    
    for (final field in requiredFields) {
      if (!metadata.containsKey(field) || metadata[field]!.isEmpty) {
        return false;
      }
    }

    // Size validation
    final size = int.tryParse(metadata['size']!);
    if (size == null || size < 0) return false;

    // Date validation
    try {
      DateTime.parse(metadata['createdAt']!);
    } catch (e) {
      return false;
    }

    return true;
  }

  @override
  Map<String, String> createFileMetadata(String filename, int size, String mimeType) {
    return {
      'filename': filename,
      'size': size.toString(),
      'mimeType': mimeType,
      'createdAt': DateTime.now().toIso8601String(),
      'version': '1.0',
    };
  }

  /// SHA-256 hesaplama
  Future<String> _computeSha256(Uint8List data) async {
    final digest = sha256.convert(data);
    return digest.toString();
  }
}

/// Master Index yönetimi
class MasterIndexManager {
  /// Master index dosyası oluştur
  static Map<String, dynamic> createMasterIndex({
    required List<ProjectData> projects,
    required List<ImageData> images,
    required List<MeasurementData> measurements,
    required List<CanvasData> canvases,
    required AppSettings? settings,
  }) {
    return {
      'version': '1.0',
      'createdAt': DateTime.now().toIso8601String(),
      'lastModified': DateTime.now().toIso8601String(),
      'projects': projects.map((p) => {
        'id': p.id,
        'name': p.name,
        'path': '${FolderStructure.projectsFolder}/${p.id}',
        'imageCount': p.imageIds.length,
        'measurementCount': p.measurementIds.length,
        'canvasCount': p.canvasIds.length,
        'modifiedAt': p.modifiedAt.toIso8601String(),
      }).toList(),
      'images': images.map((i) => {
        'id': i.id,
        'filename': i.filename,
        'path': i.path,
        'size': i.size,
        'uploadedAt': i.uploadedAt.toIso8601String(),
      }).toList(),
      'measurements': measurements.map((m) => {
        'id': m.id,
        'projectId': m.projectId,
        'type': m.type,
        'recordedAt': m.recordedAt.toIso8601String(),
      }).toList(),
      'canvases': canvases.map((c) => {
        'id': c.id,
        'projectId': c.projectId,
        'modifiedAt': c.modifiedAt.toIso8601String(),
      }).toList(),
      'settings': settings != null ? {
        'userId': settings.userId,
        'lastModified': settings.lastModified.toIso8601String(),
      } : null,
      'statistics': {
        'totalProjects': projects.length,
        'totalImages': images.length,
        'totalMeasurements': measurements.length,
        'totalCanvases': canvases.length,
        'totalSize': images.fold<int>(0, (sum, img) => sum + img.size),
      },
    };
  }

  /// Master index'ten proje listesi çıkar
  static List<Map<String, dynamic>> extractProjects(Map<String, dynamic> index) {
    return List<Map<String, dynamic>>.from(index['projects'] ?? []);
  }

  /// Master index'ten resim listesi çıkar
  static List<Map<String, dynamic>> extractImages(Map<String, dynamic> index) {
    return List<Map<String, dynamic>>.from(index['images'] ?? []);
  }

  /// Master index'ten ölçüm listesi çıkar
  static List<Map<String, dynamic>> extractMeasurements(Map<String, dynamic> index) {
    return List<Map<String, dynamic>>.from(index['measurements'] ?? []);
  }

  /// Master index'ten canvas listesi çıkar
  static List<Map<String, dynamic>> extractCanvases(Map<String, dynamic> index) {
    return List<Map<String, dynamic>>.from(index['canvases'] ?? []);
  }

  /// İstatistikleri al
  static Map<String, dynamic> getStatistics(Map<String, dynamic> index) {
    return Map<String, dynamic>.from(index['statistics'] ?? {});
  }
}