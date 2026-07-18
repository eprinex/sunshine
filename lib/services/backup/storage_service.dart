import 'dart:convert';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/services/backup/chunk_uploader.dart';
import 'package:sunshine_life_hub/services/backup/chunk_downloader.dart';
import 'package:sunshine_life_hub/services/backup/retry_handler.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/services/backup/storage_error_utils.dart';
import 'package:sunshine_life_hub/firebase_options.dart';

/// Parameters for isolate-based image compression.
class _CompressParams {
  final Uint8List bytes;
  final int quality;

  const _CompressParams({required this.bytes, required this.quality});
}

/// Top-level function that runs in a separate isolate.
/// Decodes and re-encodes the image as JPEG with the given quality.
/// Returns null if decoding fails.
Uint8List? _compressImageInIsolate(_CompressParams params) {
  final image = img.decodeImage(params.bytes);
  if (image == null) return null;
  return Uint8List.fromList(img.encodeJpg(image, quality: params.quality));
}

class PhotoUploadTask {
  final File file;
  final String projectId;

  const PhotoUploadTask({
    required this.file,
    required this.projectId,
  });
}

class PhotoDownloadTask {
  final String projectId;
  final String? storageUrl;
  final String localPath;
  final String? storagePath;

  const PhotoDownloadTask({
    required this.projectId,
    this.storageUrl,
    required this.localPath,
    this.storagePath,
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
  })  : _storage = storage ??
            FirebaseStorage.instanceFor(
              bucket: DefaultFirebaseOptions.currentPlatform.storageBucket,
            ),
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

  /// Upload the raw (uncompressed) source PDF for a project.
  ///
  /// Unlike [uploadPhoto], the file is uploaded byte-for-byte (no JPEG
  /// re-encoding) so the user's original PDF is preserved in the cloud.
  Future<String> uploadPdf({
    required File file,
    required String projectId,
    required ProgressCallback onProgress,
  }) async {
    if (_userId == null) {
      throw Exception('User not authenticated');
    }

    BackupLogger.info('Uploading raw PDF for project: $projectId');
    return await _retryHandler.execute(
      operation: () async {
        // Stored under the already-permitted photos path (different extension)
        // so no extra Storage security rule is required.
        final storagePath = 'users/$_userId/photos/$projectId.pdf';
        final downloadUrl = await _chunkUploader.uploadInChunks(
          file: file,
          storagePath: storagePath,
          onProgress: onProgress,
        );
        BackupLogger.info('Raw PDF uploaded successfully: $downloadUrl');
        return downloadUrl;
      },
      operationName: 'uploadPdf',
    );
  }

  /// Download the raw source PDF — tries the deterministic path first, then the
  /// stored download URL. Returns null when no PDF is available.
  Future<File?> downloadPdfResilient({
    required String projectId,
    required String localPath,
    String? storageUrl,
  }) async {
    final userId = _userId;
    if (userId != null) {
      final file = await _tryDownloadFromRef(
        _storage.ref('users/$userId/photos/$projectId.pdf'),
        localPath,
      );
      if (file != null) {
        BackupLogger.info('Downloaded PDF via path for $projectId');
        return file;
      }
    }

    if (storageUrl != null && storageUrl.isNotEmpty) {
      try {
        final ref = _storage.refFromURL(storageUrl);
        final file = await _tryDownloadFromRef(ref, localPath);
        if (file != null) {
          BackupLogger.info('Downloaded PDF via URL for $projectId');
          return file;
        }
      } catch (e) {
        if (!isBenignStorageError(e)) {
          BackupLogger.warning('PDF URL download failed ($projectId): $e',
              report: false);
        }
      }
    }

    return null;
  }

  /// Delete the raw PDF for a project (best effort).
  Future<void> deletePdfByPath(String userId, String projectId) async {
    try {
      await _storage.ref('users/$userId/photos/$projectId.pdf').delete();
      BackupLogger.info('Deleted PDF from Storage: $projectId.pdf');
    } catch (_) {
      // Missing PDF is not an error.
    }
  }

  /// Upload multiple photos — individual failures do not abort the batch.
  Future<Map<String, String>> uploadPhotos({
    required List<PhotoUploadTask> tasks,
    required ProgressCallback onProgress,
  }) async {
    final results = <String, String>{};
    var completedCount = 0;

    for (final task in tasks) {
      try {
        final url = await uploadPhoto(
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
        );
        results[task.projectId] = url;
      } catch (e) {
        if (isBillingStorageError(e)) {
          BackupLogger.warning(
            'Fotoğraf yüklenemedi (Firebase ödeme hesabı): ${task.projectId}',
          );
        } else if (!isBenignStorageError(e)) {
          BackupLogger.warning(
            'Photo upload failed for ${task.projectId}: $e',
            report: false,
          );
        }
      }
      completedCount++;
    }

    BackupLogger.info(
      'Photo upload finished: ${results.length}/${tasks.length} succeeded',
    );
    return results;
  }

  /// Download photo with chunk download (no retry — caller handles misses).
  Future<File> downloadPhoto({
    required String storageUrl,
    required String localPath,
    required ProgressCallback onProgress,
  }) async {
    return _chunkDownloader.downloadInChunks(
      storageUrl: storageUrl,
      localPath: localPath,
      onProgress: onProgress,
    );
  }

  Future<File?> _tryDownloadFromRef(Reference ref, String localPath) async {
    final file = File(localPath);
    try {
      await ref.writeToFile(file);
      if (await file.exists() && await file.length() > 0) {
        return file;
      }
    } on FirebaseException catch (e) {
      if (!isBenignStorageError(e)) rethrow;
    } catch (e) {
      if (!isBenignStorageError(e)) rethrow;
    }
    if (await file.exists()) {
      await file.delete();
    }
    return null;
  }

  /// Download photo — tries storage paths first, then download URL.
  Future<File?> downloadPhotoResilient({
    required PhotoDownloadTask task,
    required ProgressCallback onProgress,
  }) async {
    final userId = _userId;
    if (userId != null) {
      final baseDir = task.localPath.contains(RegExp(r'[/\\]'))
          ? task.localPath.replaceAll(RegExp(r'[/\\][^/\\]+$'), '')
          : task.localPath;

      for (final ext in ['jpg', 'jpeg', 'png']) {
        final storagePath = 'users/$userId/photos/${task.projectId}.$ext';
        final localPath = '$baseDir/${task.projectId}.$ext';
        final file = await _tryDownloadFromRef(_storage.ref(storagePath), localPath);
        if (file != null) {
          BackupLogger.info('Downloaded via path: $storagePath');
          return file;
        }
      }
    }

    if (task.storagePath != null) {
      final file = await _tryDownloadFromRef(
        _storage.ref(task.storagePath!),
        task.localPath,
      );
      if (file != null) {
        BackupLogger.info('Downloaded via explicit path: ${task.storagePath}');
        return file;
      }
    }

    final url = task.storageUrl;
    if (url != null && url.isNotEmpty) {
      try {
        return await downloadPhoto(
          storageUrl: url,
          localPath: task.localPath,
          onProgress: onProgress,
        );
      } catch (e) {
        if (!isBenignStorageError(e)) {
          BackupLogger.warning(
            'URL download failed (${task.localPath}): $e',
            report: false,
          );
        }
      }
    }

    return null;
  }

  /// Download multiple photos — skips failures instead of aborting all.
  /// Returns map of projectId → downloaded file.
  Future<Map<String, File>> downloadPhotos({
    required List<PhotoDownloadTask> tasks,
    required ProgressCallback onProgress,
    int maxParallel = 3,
  }) async {
    if (tasks.isEmpty) return {};

    final results = <String, File>{};
    var completedCount = 0;

    for (final batch in _batchTasks(tasks, maxParallel)) {
      await Future.wait(
        batch.map((task) async {
          final file = await downloadPhotoResilient(
            task: task,
            onProgress: (info) {
              onProgress(ProgressInfo(
                operation: 'download_photos',
                current: completedCount + 1,
                total: tasks.length,
                currentItem: task.localPath,
              ));
            },
          );
          completedCount++;
          if (file != null) {
            results[task.projectId] = file;
          }
        }),
      );
    }

    BackupLogger.info(
      'Photo download finished: ${results.length}/${tasks.length} succeeded',
    );
    return results;
  }

  Iterable<List<PhotoDownloadTask>> _batchTasks(
    List<PhotoDownloadTask> tasks,
    int maxParallel,
  ) sync* {
    for (var i = 0; i < tasks.length; i += maxParallel) {
      yield tasks.sublist(
        i,
        i + maxParallel > tasks.length ? tasks.length : i + maxParallel,
      );
    }
  }

  /// Legacy single-photo download (URL only).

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
    BackupLogger.warning(
      'No photo found in Storage for project: $projectId',
      report: false,
    );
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
  /// CPU-intensive decode/encode runs in a separate isolate via compute()
  /// so the main UI thread stays completely free — prevents ANR.
  Future<File> _compressImage(File file) async {
    try {
      // Read raw bytes (async I/O — non-blocking)
      final bytes = await file.readAsBytes();

      // Offload CPU work to a background isolate
      final compressedBytes = await compute(
        _compressImageInIsolate,
        _CompressParams(bytes: bytes, quality: 85),
      );

      // If isolate returned null (decode failed), use original
      if (compressedBytes == null) return file;

      // Write compressed bytes back (async I/O — non-blocking)
      final compressedFile = File('${file.path}.compressed.jpg');
      await compressedFile.writeAsBytes(compressedBytes);

      return compressedFile;
    } catch (e, stackTrace) {
      BackupLogger.error('Image compression failed', e, stackTrace);
      return file; // Fallback to original
    }
  }

  /// Create a JSON snapshot of all backup metadata (non-fatal on failure).
  Future<bool> createJsonSnapshot(String jsonString, String timestamp) async {
    if (_userId == null) return false;
    final storagePath = 'users/$_userId/snapshots/backup_$timestamp.json';
    BackupLogger.info('Creating JSON snapshot: $storagePath');

    try {
      final ref = _storage.ref(storagePath);
      await ref.putData(
        utf8.encode(jsonString),
        SettableMetadata(
          contentType: 'application/json',
          cacheControl: 'no-cache',
        ),
      );
      BackupLogger.info('JSON snapshot created: $storagePath');
      return true;
    } catch (e, st) {
      BackupLogger.warning('JSON snapshot upload failed: $e', report: false);
      BackupLogger.error('JSON snapshot detail', e, st, false);
      return false;
    }
  }

  /// List available JSON snapshots (sorted descending by name/timestamp)
  Future<List<Reference>> listJsonSnapshots() async {
    if (_userId == null) return [];

    final storagePath = 'users/$_userId/snapshots/';

    try {
      final ref = _storage.ref(storagePath);
      final result = await ref.listAll();
      final items = result.items.toList();
      items.sort((a, b) => b.name.compareTo(a.name));
      return items;
    } catch (e) {
      BackupLogger.warning('listJsonSnapshots failed: $e', report: false);
      return [];
    }
  }

  /// Download a specific JSON snapshot
  Future<String> downloadJsonSnapshot(Reference ref) async {
    BackupLogger.info('Downloading JSON snapshot: ${ref.fullPath}');

    // 1) writeToFile — most reliable on Android (getData often throws unknown)
    try {
      final content = await _downloadSnapshotViaTempFile(ref);
      if (content.isNotEmpty) return content;
    } catch (e, st) {
      BackupLogger.warning('Snapshot writeToFile failed: $e', report: false);
      BackupLogger.error('Snapshot writeToFile detail', e, st);
    }

    // 2) getData with generous limit
    try {
      final data = await ref.getData(100 * 1024 * 1024);
      if (data != null && data.isNotEmpty) {
        return utf8.decode(data, allowMalformed: true);
      }
    } catch (e, st) {
      BackupLogger.warning('Snapshot getData failed: $e', report: false);
      BackupLogger.error('Snapshot getData detail', e, st);
    }

    throw Exception(
      'Snapshot okunamadı (${ref.name}). Storage kurallarını kontrol edin.',
    );
  }

  Future<String> _downloadSnapshotViaTempFile(Reference ref) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = ref.name.replaceAll(RegExp(r'[^\w\.\-]'), '_');
    final tempFile = File('${tempDir.path}/snapshot_$safeName');

    try {
      await ref.writeToFile(tempFile);
      if (!await tempFile.exists()) {
        throw Exception('Temp snapshot file was not created');
      }
      final bytes = await tempFile.readAsBytes();
      if (bytes.isEmpty) throw Exception('Snapshot file is empty');
      return utf8.decode(bytes, allowMalformed: true);
    } finally {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }
  
  /// Delete a snapshot
  Future<void> deleteSnapshot(Reference ref) async {
    await _retryHandler.execute(
      operation: () async {
        await ref.delete();
      },
      operationName: 'deleteSnapshot',
    );
  }
}
