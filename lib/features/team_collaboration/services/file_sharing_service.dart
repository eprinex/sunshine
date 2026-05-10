import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';

class FileUploadState {
  final String id;
  final String fileName;
  final double progress;
  final TaskState state;
  final String? downloadUrl;
  final String? error;
  final UploadTask? task;

  FileUploadState({
    required this.id,
    required this.fileName,
    this.progress = 0.0,
    this.state = TaskState.running,
    this.downloadUrl,
    this.error,
    this.task,
  });

  FileUploadState copyWith({
    double? progress,
    TaskState? state,
    String? downloadUrl,
    String? error,
    UploadTask? task,
  }) {
    return FileUploadState(
      id: id,
      fileName: fileName,
      progress: progress ?? this.progress,
      state: state ?? this.state,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      error: error ?? this.error,
      task: task ?? this.task,
    );
  }
}

class FileSharingService {
  final FirebaseStorage _storage;
  final Uuid _uuid = const Uuid();

  FileSharingService(this._storage);

  /// Yüksek boyutlu dosyaları progress ve resume desteği ile yükler
  Stream<FileUploadState> uploadFileWithProgress({
    required String channelId,
    required File file,
  }) async* {
    final fileName = '${_uuid.v4()}_${path.basename(file.path)}';
    final ref = _storage.ref('channels/$channelId/attachments/$fileName');
    
    // Metadata ekle (PDF, Video vs tanımak için)
    final ext = path.extension(file.path).toLowerCase();
    String contentType = 'application/octet-stream';
    if (ext == '.jpg' || ext == '.jpeg' || ext == '.png') {
      contentType = 'image/${ext.replaceAll('.', '')}';
    } else if (ext == '.pdf') {
      contentType = 'application/pdf';
    } else if (ext == '.mp4' || ext == '.mov' || ext == '.avi') {
      contentType = 'video/${ext.replaceAll('.', '')}';
    }

    final uploadTask = ref.putFile(
      file, 
      SettableMetadata(contentType: contentType),
    );

    final uploadState = FileUploadState(
      id: fileName,
      fileName: path.basename(file.path),
      task: uploadTask,
    );

    yield uploadState;

    await for (final snapshot in uploadTask.snapshotEvents) {
      final progress = snapshot.totalBytes > 0 
          ? snapshot.bytesTransferred / snapshot.totalBytes 
          : 0.0;

      if (snapshot.state == TaskState.success) {
        final downloadUrl = await ref.getDownloadURL();
        yield uploadState.copyWith(
          progress: 1.0,
          state: TaskState.success,
          downloadUrl: downloadUrl,
        );
      } else if (snapshot.state == TaskState.error) {
        yield uploadState.copyWith(
          state: TaskState.error,
          error: 'Dosya yükleme başarısız oldu',
        );
      } else {
        yield uploadState.copyWith(
          progress: progress,
          state: snapshot.state,
        );
      }
    }
  }

  /// Dosyayı Storage'dan siler
  Future<void> deleteFile(String fileUrl) async {
    try {
      final ref = _storage.refFromURL(fileUrl);
      await ref.delete();
    } catch (e) {
      throw Exception('Dosya silinemedi: $e');
    }
  }
}

// Provider
final fileSharingServiceProvider = Provider<FileSharingService>((ref) {
  return FileSharingService(FirebaseStorage.instance);
});
