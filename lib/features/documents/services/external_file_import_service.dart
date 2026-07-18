import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

enum ExternalFileKind { image, pdf }

class ExternalImportFile {
  final File file;
  final String name;
  final String mimeType;
  final ExternalFileKind kind;

  const ExternalImportFile({
    required this.file,
    required this.name,
    required this.mimeType,
    required this.kind,
  });
}

/// Converts Android shared/opened URIs into app-owned temporary files.
///
/// Receiving a file grants only temporary URI access. Copying it before the
/// user navigates away prevents data loss when Android revokes that grant.
class ExternalFileImportService {
  ExternalFileImportService._();

  static final instance = ExternalFileImportService._();

  static const _maxFileSizeBytes = 100 * 1024 * 1024;
  final _controller = StreamController<List<ExternalImportFile>>.broadcast();
  StreamSubscription<List<SharedMediaFile>>? _subscription;
  bool _started = false;

  Stream<List<ExternalImportFile>> get files => _controller.stream;

  Future<void> start() async {
    if (_started || kIsWeb || !Platform.isAndroid) return;
    _started = true;
    _subscription = ReceiveSharingIntent.instance.getMediaStream().listen(
      _receive,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('External file share could not be received: $error');
      },
    );

    try {
      final initial = await ReceiveSharingIntent.instance.getInitialMedia();
      if (initial.isNotEmpty) {
        await _receive(initial);
        await ReceiveSharingIntent.instance.reset();
      }
    } catch (error) {
      debugPrint('Initial external file share could not be received: $error');
    }
  }

  Future<void> _receive(List<SharedMediaFile> files) async {
    final accepted = <ExternalImportFile>[];
    for (final shared in files) {
      final imported = await _copySupportedFile(shared);
      if (imported != null) accepted.add(imported);
    }
    if (accepted.isNotEmpty && !_controller.isClosed) {
      _controller.add(accepted);
    }
  }

  Future<ExternalImportFile?> _copySupportedFile(SharedMediaFile shared) async {
    final sourcePath = shared.path;
    if (sourcePath.isEmpty) return null;
    final source = File(sourcePath);
    if (!await source.exists()) return null;

    final extension = _extension(sourcePath);
    final mimeType = _normalizeMimeType(shared.mimeType, extension);
    final kind = _kindFor(mimeType, extension);
    if (kind == null) return null;
    if (await source.length() > _maxFileSizeBytes) return null;

    final cache = await getTemporaryDirectory();
    final targetDir = Directory(
      '${cache.path}${Platform.pathSeparator}external_imports',
    );
    if (!await targetDir.exists()) await targetDir.create(recursive: true);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final name = _fileName(sourcePath, extension);
    final target = File(
      '${targetDir.path}${Platform.pathSeparator}${stamp}_$name',
    );
    await source.copy(target.path);
    return ExternalImportFile(
      file: target,
      name: name,
      mimeType: mimeType,
      kind: kind,
    );
  }

  String _normalizeMimeType(String? mimeType, String extension) {
    if (mimeType != null && mimeType.isNotEmpty) return mimeType.toLowerCase();
    if (extension == 'pdf') return 'application/pdf';
    if (extension == 'png') return 'image/png';
    if (extension == 'gif') return 'image/gif';
    if (extension == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  ExternalFileKind? _kindFor(String mimeType, String extension) {
    if (mimeType == 'application/pdf' || extension == 'pdf') {
      return ExternalFileKind.pdf;
    }
    if (mimeType.startsWith('image/') ||
        const {
          'jpg',
          'jpeg',
          'png',
          'gif',
          'webp',
          'heic',
        }.contains(extension)) {
      return ExternalFileKind.image;
    }
    return null;
  }

  String _extension(String path) {
    final lastDot = path.lastIndexOf('.');
    return lastDot == -1 ? '' : path.substring(lastDot + 1).toLowerCase();
  }

  String _fileName(String path, String extension) {
    final normalized = path.replaceAll('\\', '/');
    final rawName = normalized.substring(normalized.lastIndexOf('/') + 1);
    if (rawName.isNotEmpty && rawName.contains('.')) return rawName;
    return 'aktarılan_dosya.${extension.isEmpty ? 'jpg' : extension}';
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();
  }
}
