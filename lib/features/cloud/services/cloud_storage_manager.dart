import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../interfaces/cloud_interfaces.dart';
import '../models/folder_structure.dart';
import 'authentication_guard.dart';

/// Google Drive tabanlı Cloud Storage Manager
class CloudStorageManager implements ICloudProvider {
  final AuthenticationGuard _authGuard;
  drive.DriveApi? _driveApi;

  CloudStorageManager(this._authGuard);

  /// Drive API'yi başlat
  Future<drive.DriveApi> _getDriveApi() async {
    if (_driveApi != null) return _driveApi!;

    final credentials = _authGuard.credentials;
    if (credentials == null) {
      throw Exception('Authentication required');
    }

    final client = authenticatedClient(
      http.Client(),
      credentials,
    );

    _driveApi = drive.DriveApi(client);
    return _driveApi!;
  }

  @override
  Future<UploadResult> uploadFile(
    String path, 
    Uint8List data, {
    Map<String, String>? metadata,
  }) async {
    try {
      final driveApi = await _getDriveApi();
      final checksum = _calculateChecksum(data);
      
      // Dosya metadata'sını hazırla
      final fileName = path.split('/').last;
      final parentFolderId = await _ensureParentFolderExists(path);
      
      final driveFile = drive.File()
        ..name = fileName
        ..parents = parentFolderId != null ? [parentFolderId] : null;

      // Metadata ekle
      if (metadata != null) {
        driveFile.properties = metadata;
      }
      driveFile.properties ??= {};
      driveFile.properties!['checksum'] = checksum;
      driveFile.properties!['uploadedAt'] = DateTime.now().toIso8601String();

      // Dosyayı yükle
      final media = drive.Media(Stream.value(data.toList()), data.length);
      final result = await driveApi.files.create(
        driveFile,
        uploadMedia: media,
      );

      return UploadResult(
        success: true,
        fileId: result.id,
        checksum: checksum,
        uploadedAt: DateTime.now(),
      );
    } catch (e) {
      return UploadResult(
        success: false,
        error: 'Upload failed: ${e.toString()}',
      );
    }
  }
  @override
  Future<DownloadResult> downloadFile(String path) async {
    try {
      final driveApi = await _getDriveApi();
      
      // Dosyayı bul
      final fileName = path.split('/').last;
      final files = await driveApi.files.list(
        q: "name='$fileName' and trashed=false",
        spaces: 'drive',
      );

      if (files.files == null || files.files!.isEmpty) {
        return const DownloadResult(
          success: false,
          error: 'File not found',
        );
      }

      final file = files.files!.first;
      final media = await driveApi.files.get(
        file.id!,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      // Veriyi oku
      final List<int> dataBytes = [];
      await for (final chunk in media.stream) {
        dataBytes.addAll(chunk);
      }

      final data = Uint8List.fromList(dataBytes);
      
      // Checksum doğrula
      final expectedChecksum = file.properties?['checksum'];
      if (expectedChecksum != null) {
        final actualChecksum = _calculateChecksum(data);
        if (actualChecksum != expectedChecksum) {
          return const DownloadResult(
            success: false,
            error: 'Checksum mismatch - file may be corrupted',
          );
        }
      }

      return DownloadResult(
        success: true,
        data: data,
        metadata: file.properties?.cast<String, String>(),
      );
    } catch (e) {
      return DownloadResult(
        success: false,
        error: 'Download failed: ${e.toString()}',
      );
    }
  }

  @override
  Future<List<CloudFile>> listFiles(String folder) async {
    try {
      final driveApi = await _getDriveApi();
      
      // Klasör ID'sini bul
      String? folderId;
      if (folder != FolderStructure.rootFolder) {
        folderId = await _findFolderId(folder);
        if (folderId == null) return [];
      }

      // Dosyaları listele
      final query = folderId != null 
          ? "'$folderId' in parents and trashed=false"
          : "name='${FolderStructure.rootFolder}' and trashed=false";

      final files = await driveApi.files.list(
        q: query,
        spaces: 'drive',
      );

      if (files.files == null) return [];

      return files.files!.map((file) => CloudFile(
        id: file.id!,
        name: file.name!,
        path: '$folder/${file.name}',
        modifiedTime: file.modifiedTime ?? DateTime.now(),
        checksum: file.properties?['checksum'] ?? '',
        size: file.size != null ? int.parse(file.size!) : 0,
        metadata: file.properties?.cast<String, String>() ?? {},
      )).toList();
    } catch (e) {
      return [];
    }
  }

  @override
  Future<bool> deleteFile(String path) async {
    try {
      final driveApi = await _getDriveApi();
      
      final fileName = path.split('/').last;
      final files = await driveApi.files.list(
        q: "name='$fileName' and trashed=false",
        spaces: 'drive',
      );

      if (files.files == null || files.files!.isEmpty) {
        return false;
      }

      await driveApi.files.delete(files.files!.first.id!);
      return true;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<bool> createFolder(String path) async {
    try {
      final driveApi = await _getDriveApi();
      
      final folderName = path.split('/').last;
      final parentPath = path.substring(0, path.lastIndexOf('/'));
      final parentFolderId = parentPath.isNotEmpty 
          ? await _findFolderId(parentPath)
          : null;

      final folder = drive.File()
        ..name = folderName
        ..mimeType = 'application/vnd.google-apps.folder'
        ..parents = parentFolderId != null ? [parentFolderId] : null;

      await driveApi.files.create(folder);
      return true;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<bool> fileExists(String path) async {
    try {
      final fileName = path.split('/').last;
      final driveApi = await _getDriveApi();
      
      final files = await driveApi.files.list(
        q: "name='$fileName' and trashed=false",
        spaces: 'drive',
      );

      return files.files != null && files.files!.isNotEmpty;
    } catch (e) {
      return false;
    }
  }
  /// Klasör yapısını oluştur
  Future<bool> createFolderStructure() async {
    try {
      for (final folderPath in FolderStructure.requiredFolders) {
        if (!await fileExists(folderPath)) {
          await createFolder(folderPath);
        }
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Parent klasörün var olduğundan emin ol ve ID'sini döndür
  Future<String?> _ensureParentFolderExists(String filePath) async {
    final pathParts = filePath.split('/');
    if (pathParts.length <= 1) return null;

    pathParts.removeLast(); // Dosya adını çıkar
    final folderPath = pathParts.join('/');

    // Klasörü bul veya oluştur
    String? folderId = await _findFolderId(folderPath);
    if (folderId == null) {
      await createFolder(folderPath);
      folderId = await _findFolderId(folderPath);
    }

    return folderId;
  }

  /// Klasör ID'sini bul
  Future<String?> _findFolderId(String folderPath) async {
    try {
      final driveApi = await _getDriveApi();
      final folderName = folderPath.split('/').last;
      
      final files = await driveApi.files.list(
        q: "name='$folderName' and mimeType='application/vnd.google-apps.folder' and trashed=false",
        spaces: 'drive',
      );

      if (files.files != null && files.files!.isNotEmpty) {
        return files.files!.first.id;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Checksum hesapla
  String _calculateChecksum(Uint8List data) {
    final digest = sha256.convert(data);
    return digest.toString();
  }

  /// Test connection to Google Drive
  Future<bool> testConnection() async {
    try {
      // Check if authenticated first
      if (!await _authGuard.isAuthenticated()) {
        return false;
      }
      
      final driveApi = await _getDriveApi();
      
      // Try a simple about.get() call instead of listing files
      // This is less likely to fail due to API not being enabled
      try {
        await driveApi.about.get($fields: 'user');
        return true;
      } catch (e) {
        // If about.get fails, the API might not be enabled
        // Return false but don't throw
        return false;
      }
    } catch (e) {
      // Authentication or other errors
      return false;
    }
  }

  /// Manifest dosyasını yükle
  Future<SyncManifest?> loadManifest() async {
    try {
      final result = await downloadFile(FolderStructure.manifest);
      if (!result.success || result.data == null) return null;

      final jsonStr = utf8.decode(result.data!);
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return SyncManifest.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// Manifest dosyasını kaydet
  Future<bool> saveManifest(SyncManifest manifest) async {
    try {
      final jsonStr = jsonEncode(manifest.toJson());
      final data = Uint8List.fromList(utf8.encode(jsonStr));
      
      final result = await uploadFile(
        FolderStructure.manifest,
        data,
        metadata: {
          'type': 'manifest',
          'version': manifest.version,
        },
      );

      return result.success;
    } catch (e) {
      return false;
    }
  }

  /// Dispose
  void dispose() {
    _driveApi = null;
  }
}

/// SyncManifest model (geçici)
class SyncManifest {
  final String version;
  final DateTime lastSync;
  final Map<String, dynamic> data;

  SyncManifest({
    required this.version,
    required this.lastSync,
    required this.data,
  });

  factory SyncManifest.fromJson(Map<String, dynamic> json) {
    return SyncManifest(
      version: json['version'] ?? '1.0.0',
      lastSync: DateTime.parse(json['lastSync'] ?? DateTime.now().toIso8601String()),
      data: json['data'] ?? {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'lastSync': lastSync.toIso8601String(),
      'data': data,
    };
  }
}

/// Cloud Storage Manager Provider
final cloudStorageManagerProvider = Provider<CloudStorageManager>((ref) {
  final authGuard = ref.watch(authenticationGuardProvider);
  final manager = CloudStorageManager(authGuard);
  ref.onDispose(() => manager.dispose());
  return manager;
});