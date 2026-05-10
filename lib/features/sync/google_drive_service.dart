import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:sunshine_life_hub/core/config/google_config.dart';
import 'package:sunshine_life_hub/features/sync/models/drive_file_model.dart';
import 'dart:convert';

/// Google Drive Service
/// 
/// Handles file operations with Google Drive API
class GoogleDriveService {
  drive.DriveApi? _driveApi;
  
  /// Initialize Drive API with access token
  Future<void> initialize(String accessToken) async {
    final client = _AuthenticatedClient(accessToken);
    _driveApi = drive.DriveApi(client);
  }
  
  /// Upload file to Google Drive appDataFolder
  Future<void> uploadFile(String fileName, String content) async {
    if (_driveApi == null) {
      throw GoogleDriveException('Drive API not initialized');
    }
    
    try {
      // Check if file already exists
      final existingFile = await _findFile(fileName);
      
      final media = drive.Media(
        Stream.value(utf8.encode(content)),
        content.length,
      );
      
      final file = drive.File()
        ..name = fileName
        ..parents = [GoogleConfig.appDataFolderName];
      
      if (existingFile != null) {
        // Update existing file
        await _driveApi!.files.update(
          file,
          existingFile.id!,
          uploadMedia: media,
        );
      } else {
        // Create new file
        await _driveApi!.files.create(
          file,
          uploadMedia: media,
        );
      }
    } catch (e) {
      throw GoogleDriveException('Failed to upload file: $e');
    }
  }
  
  /// Download file from Google Drive
  Future<String?> downloadFile(String fileName) async {
    if (_driveApi == null) {
      throw GoogleDriveException('Drive API not initialized');
    }
    
    try {
      final file = await _findFile(fileName);
      if (file == null) {
        return null;
      }
      
      final media = await _driveApi!.files.get(
        file.id!,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;
      
      final chunks = <List<int>>[];
      await for (var chunk in media.stream) {
        chunks.add(chunk);
      }
      
      final bytes = chunks.expand((chunk) => chunk).toList();
      return utf8.decode(bytes);
    } catch (e) {
      throw GoogleDriveException('Failed to download file: $e');
    }
  }
  
  /// List files in appDataFolder
  Future<List<DriveFileModel>> listFiles() async {
    if (_driveApi == null) {
      throw GoogleDriveException('Drive API not initialized');
    }
    
    try {
      final fileList = await _driveApi!.files.list(
        spaces: GoogleConfig.appDataFolderName,
        $fields: 'files(id, name, modifiedTime, size, mimeType)',
      );
      
      return fileList.files?.map((file) => DriveFileModel(
        id: file.id!,
        name: file.name!,
        modifiedTime: file.modifiedTime ?? DateTime.now(),
        size: int.tryParse(file.size ?? '0') ?? 0,
        mimeType: file.mimeType ?? 'application/octet-stream',
      )).toList() ?? [];
    } catch (e) {
      throw GoogleDriveException('Failed to list files: $e');
    }
  }
  
  /// Delete file from Google Drive
  Future<void> deleteFile(String fileId) async {
    if (_driveApi == null) {
      throw GoogleDriveException('Drive API not initialized');
    }
    
    try {
      await _driveApi!.files.delete(fileId);
    } catch (e) {
      throw GoogleDriveException('Failed to delete file: $e');
    }
  }
  
  /// Get storage info
  Future<DriveStorageInfo> getStorageInfo() async {
    if (_driveApi == null) {
      throw GoogleDriveException('Drive API not initialized');
    }
    
    try {
      final about = await _driveApi!.about.get($fields: 'storageQuota');
      final quota = about.storageQuota;
      
      return DriveStorageInfo(
        limit: int.tryParse(quota?.limit ?? '0') ?? 0,
        usage: int.tryParse(quota?.usage ?? '0') ?? 0,
        usageInDrive: int.tryParse(quota?.usageInDrive ?? '0') ?? 0,
      );
    } catch (e) {
      throw GoogleDriveException('Failed to get storage info: $e');
    }
  }
  
  /// Find file by name in appDataFolder
  Future<drive.File?> _findFile(String fileName) async {
    try {
      final fileList = await _driveApi!.files.list(
        spaces: GoogleConfig.appDataFolderName,
        q: "name = '$fileName'",
        $fields: 'files(id, name)',
      );
      
      if (fileList.files != null && fileList.files!.isNotEmpty) {
        return fileList.files!.first;
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

/// Authenticated HTTP Client for Google APIs
class _AuthenticatedClient extends http.BaseClient {
  final String _accessToken;
  final http.Client _client = http.Client();
  
  _AuthenticatedClient(this._accessToken);
  
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _client.send(request);
  }
}

/// Drive Storage Info
class DriveStorageInfo {
  final int limit;
  final int usage;
  final int usageInDrive;
  
  DriveStorageInfo({
    required this.limit,
    required this.usage,
    required this.usageInDrive,
  });
  
  double get usagePercentage => limit > 0 ? (usage / limit) * 100 : 0;
  int get available => limit - usage;
}

/// Google Drive Exception
class GoogleDriveException implements Exception {
  final String message;
  
  GoogleDriveException(this.message);
  
  @override
  String toString() => 'GoogleDriveException: $message';
}
