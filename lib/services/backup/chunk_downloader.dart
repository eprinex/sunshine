import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/firebase_options.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';

class ChunkDownloader {
  static final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: DefaultFirebaseOptions.currentPlatform.storageBucket,
  );
  /// Download file from a Firebase Storage download URL.
  Future<File> downloadInChunks({
    required String storageUrl,
    required String localPath,
    required ProgressCallback onProgress,
  }) async {
    final ref = _storage.refFromURL(storageUrl);
    final file = File(localPath);

    onProgress(ProgressInfo(
      operation: 'download',
      current: 0,
      total: 1,
      currentItem: localPath,
    ));

    await ref.writeToFile(file);

    onProgress(ProgressInfo(
      operation: 'download',
      current: 1,
      total: 1,
      currentItem: localPath,
    ));

    return file;
  }
}
