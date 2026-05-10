import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';

class ChunkDownloader {
  static const int chunkSize = 1024 * 1024; // 1MB chunks

  /// Download file in chunks
  Future<File> downloadInChunks({
    required String storageUrl,
    required String localPath,
    required ProgressCallback onProgress,
  }) async {
    final ref = FirebaseStorage.instance.refFromURL(storageUrl);
    final file = File(localPath);

    // Get file metadata to know total size
    final metadata = await ref.getMetadata();
    final totalBytes = metadata.size ?? 0;

    // Download file
    final downloadTask = ref.writeToFile(file);

    downloadTask.snapshotEvents.listen((snapshot) {
      onProgress(ProgressInfo(
        operation: 'download',
        current: snapshot.bytesTransferred,
        total: snapshot.totalBytes,
        currentItem: localPath,
      ));
    });

    await downloadTask;
    return file;
  }

  /// Download chunks as stream
  Stream<ChunkDownloadProgress> downloadChunksStream({
    required String storageUrl,
    required String localPath,
  }) async* {
    final ref = FirebaseStorage.instance.refFromURL(storageUrl);
    final file = File(localPath);
    final downloadTask = ref.writeToFile(file);

    await for (final snapshot in downloadTask.snapshotEvents) {
      yield ChunkDownloadProgress(
        bytesTransferred: snapshot.bytesTransferred,
        totalBytes: snapshot.totalBytes,
        percentage: (snapshot.bytesTransferred / snapshot.totalBytes) * 100,
      );
    }
  }
}

class ChunkDownloadProgress {
  final int bytesTransferred;
  final int totalBytes;
  final double percentage;

  const ChunkDownloadProgress({
    required this.bytesTransferred,
    required this.totalBytes,
    required this.percentage,
  });
}
