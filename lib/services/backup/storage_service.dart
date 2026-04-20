import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image/image.dart' as img;
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/services/backup/chunk_uploader.dart';
import 'package:sunshine_life_hub/services/backup/chunk_downloader.dart';
import 'package:sunshine_life_hub/services/backup/retry_handler.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';

class PhotoUploadTask {
  final File file;
  final String projectId;

  const PhotoUploadTask({
    required this.file,
    required this.projectId,
  });
}

class PhotoDownloadTask {
  final String storageUrl;
  final String localPath;

  const PhotoDownloadTask({
    required this.storageUrl,
    required this.localPath,
  });
}

class StorageService {
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;
  final ChunkUploader _chunkUploader;
  final ChunkDownloader _chunkDownloader;
  final RetryHandler _retryHandler;

  StorageService({
    FirebaseStorage? storage,
    FirebaseAuth? auth,
    ChunkUploader? chunkUploader,
    ChunkDownloader? chunkDownloader,
    RetryHandler? retryHandler,
  })  : _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _chunkUploader = chunkUploader ?? ChunkUploader(),
        _chunkDownloader = chunkDownloader ?? ChunkDownloader(),
        _retryHandler = retryHandler ?? RetryHandler();

  String? get _userId => _auth.currentUser?.uid;

  /// Upload photo with compression and chunk upload
  Future<String> uploadPhoto({
    required File file,
    required String projectId,
    required ProgressCallback onProgress,
  }) async {
    if (_userId == null) {
      throw Exception('User not authenticated');
    }

    BackupLogger.info('Uploading photo for project: $projectId');
    return await _retryHandler.execute(
      operation: () async {
        // Compress image
        BackupLogger.info('Compressing image');
        final compressedFile = await _compressImage(file);

        // Get file extension
        final extension = file.path.split('.').last;

        // Storage path: users/{userId}/photos/{projectId}.{extension}
        final storagePath = 'users/$_userId/photos/$projectId.$extension';
        BackupLogger.info('Uploading to: $storagePath');

        // Upload with chunk uploader
        final downloadUrl = await _chunkUploader.uploadInChunks(
          file: compressedFile,
          storagePath: storagePath,
          onProgress: onProgress,
        );

        // Clean up compressed file if different from original
        if (compressedFile.path != file.path) {
          await compressedFile.delete();
        }

        BackupLogger.info('Photo uploaded successfully: $downloadUrl');
        return downloadUrl;
      },
      operationName: 'uploadPhoto',
    );
  }

  /// Upload multiple photos in parallel (max 3)
  Future<List<String>> uploadPhotos({
    required List<PhotoUploadTask> tasks,
    required ProgressCallback onProgress,
    int maxParallel = 3,
  }) async {
    final results = <String>[];
    final batches = <List<PhotoUploadTask>>[];

    // Split into batches
    for (var i = 0; i < tasks.length; i += maxParallel) {
      batches.add(tasks.sublist(i, i + maxParallel > tasks.length ? tasks.length : i + maxParallel));
    }

    // Process batches
    var completedCount = 0;
    for (final batch in batches) {
      final batchResults = await Future.wait(
        batch.map((task) => uploadPhoto(
              file: task.file,
              projectId: task.projectId,
              onProgress: (info) {
                onProgress(ProgressInfo(
                  operation: 'upload_photos',
                  current: completedCount + 1,
                  total: tasks.length,
                  currentItem: task.projectId,
                ));
              },
            )),
      );
      results.addAll(batchResults);
      completedCount += batch.length;
    }

    return results;
  }

  /// Download photo with chunk download
  Future<File> downloadPhoto({
    required String storageUrl,
    required String localPath,
    required ProgressCallback onProgress,
  }) async {
    return await _retryHandler.execute(
      operation: () async {
        return await _chunkDownloader.downloadInChunks(
          storageUrl: storageUrl,
          localPath: localPath,
          onProgress: onProgress,
        );
      },
      operationName: 'downloadPhoto',
    );
  }

  /// Download multiple photos in parallel (max 3)
  Future<List<File>> downloadPhotos({
    required List<PhotoDownloadTask> tasks,
    required ProgressCallback onProgress,
    int maxParallel = 3,
  }) async {
    final results = <File>[];
    final batches = <List<PhotoDownloadTask>>[];

    // Split into batches
    for (var i = 0; i < tasks.length; i += maxParallel) {
      batches.add(tasks.sublist(i, i + maxParallel > tasks.length ? tasks.length : i + maxParallel));
    }

    // Process batches
    var completedCount = 0;
    for (final batch in batches) {
      final batchResults = await Future.wait(
        batch.map((task) => downloadPhoto(
              storageUrl: task.storageUrl,
              localPath: task.localPath,
              onProgress: (info) {
                onProgress(ProgressInfo(
                  operation: 'download_photos',
                  current: completedCount + 1,
                  total: tasks.length,
                  currentItem: task.localPath,
                ));
              },
            )),
      );
      results.addAll(batchResults);
      completedCount += batch.length;
    }

    return results;
  }

  /// Get storage reference for a project photo
  Reference? getStorageRef(String userId, String projectId) {
    try {
      // Try jpg first, then png
      return _storage.ref('users/$userId/photos/$projectId.jpg');
    } catch (_) {
      return null;
    }
  }

  /// Delete photo by storage path
  Future<void> deletePhotoByPath(String userId, String projectId) async {
    for (final ext in ['jpg', 'png', 'jpeg']) {
      try {
        final ref = _storage.ref('users/$userId/photos/$projectId.$ext');
        await ref.delete();
        BackupLogger.info('Deleted photo from Storage: $projectId.$ext');
        return;
      } catch (_) {
        // Try next extension
      }
    }
    BackupLogger.warning('No photo found in Storage for project: $projectId');
  }

  /// Delete photo
  Future<void> deletePhoto(String storageUrl) async {
    return await _retryHandler.execute(
      operation: () async {
        final ref = _storage.refFromURL(storageUrl);
        await ref.delete();
      },
      operationName: 'deletePhoto',
    );
  }

  /// Delete all photos for user
  Future<void> deleteAllPhotos(String userId) async {
    BackupLogger.info('Deleting all photos for user: $userId');
    return await _retryHandler.execute(
      operation: () async {
        final ref = _storage.ref('users/$userId/photos');
        final listResult = await ref.listAll();

        BackupLogger.info('Found ${listResult.items.length} photos to delete');
        for (final item in listResult.items) {
          await item.delete();
        }
        BackupLogger.info('All photos deleted successfully');
      },
      operationName: 'deleteAllPhotos',
    );
  }

  /// Compress image (quality: 85)
  Future<File> _compressImage(File file) async {
    try {
      // Read image
      final bytes = await file.readAsBytes();
      final image = img.decodeImage(bytes);

      if (image == null) return file;

      // Compress with quality 85
      final compressedBytes = img.encodeJpg(image, quality: 85);

      // Write to temp file
      final compressedFile = File('${file.path}.compressed.jpg');
      await compressedFile.writeAsBytes(compressedBytes);

      return compressedFile;
    } catch (e) {
      // If compression fails, return original
      return file;
    }
  }
}
