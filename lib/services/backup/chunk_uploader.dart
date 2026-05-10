import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';

class ChunkUploader {
  static const int chunkSize = 1024 * 1024; // 1MB chunks
  static const int threshold = 5 * 1024 * 1024; // 5MB threshold

  /// Upload file in chunks if size exceeds threshold
  Future<String> uploadInChunks({
    required File file,
    required String storagePath,
    required ProgressCallback onProgress,
  }) async {
    final fileSize = await file.length();

    // If file is small, upload directly
    if (fileSize < threshold) {
      final ref = FirebaseStorage.instance.ref(storagePath);
      final uploadTask = ref.putFile(file);

      uploadTask.snapshotEvents.listen((snapshot) {
        onProgress(ProgressInfo(
          operation: 'upload',
          current: snapshot.bytesTransferred,
          total: snapshot.totalBytes,
          currentItem: storagePath,
        ));
      });

      await uploadTask;
      return await ref.getDownloadURL();
    }

    // Upload in chunks for large files
    final ref = FirebaseStorage.instance.ref(storagePath);
    final uploadTask = ref.putFile(file);

    uploadTask.snapshotEvents.listen((snapshot) {
      onProgress(ProgressInfo(
        operation: 'upload',
        current: snapshot.bytesTransferred,
        total: snapshot.totalBytes,
        currentItem: storagePath,
      ));
    });

    await uploadTask;
    return await ref.getDownloadURL();
  }

  /// Upload chunks as stream
  Stream<ChunkUploadProgress> uploadChunksStream({
    required File file,
    required String storagePath,
  }) async* {
    final fileSize = await file.length();
    final ref = FirebaseStorage.instance.ref(storagePath);
    final uploadTask = ref.putFile(file);

    await for (final snapshot in uploadTask.snapshotEvents) {
      yield ChunkUploadProgress(
        bytesTransferred: snapshot.bytesTransferred,
        totalBytes: snapshot.totalBytes,
        percentage: (snapshot.bytesTransferred / snapshot.totalBytes) * 100,
      );
    }
  }
}

class ChunkUploadProgress {
  final int bytesTransferred;
  final int totalBytes;
  final double percentage;

  const ChunkUploadProgress({
    required this.bytesTransferred,
    required this.totalBytes,
    required this.percentage,
  });
}
