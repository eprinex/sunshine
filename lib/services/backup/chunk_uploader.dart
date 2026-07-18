import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/firebase_options.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';

class ChunkUploader {
  static final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: DefaultFirebaseOptions.currentPlatform.storageBucket,
  );
  static const int threshold = 5 * 1024 * 1024; // 5MB threshold

  /// Upload file to Firebase Storage (no snapshot stream listeners — avoids zone errors).
  Future<String> uploadInChunks({
    required File file,
    required String storagePath,
    required ProgressCallback onProgress,
  }) async {
    final ref = _storage.ref(storagePath);
    final metadata = SettableMetadata(
      contentType: _contentTypeFor(file.path),
      cacheControl: 'public,max-age=31536000',
    );

    onProgress(ProgressInfo(
      operation: 'upload',
      current: 0,
      total: 1,
      currentItem: storagePath,
    ));

    await ref.putFile(file, metadata);

    onProgress(ProgressInfo(
      operation: 'upload',
      current: 1,
      total: 1,
      currentItem: storagePath,
    ));

    return ref.getDownloadURL();
  }

  static String _contentTypeFor(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'pdf' => 'application/pdf',
      _ => 'image/jpeg',
    };
  }
}
