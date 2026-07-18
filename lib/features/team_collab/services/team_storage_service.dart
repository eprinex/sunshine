import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

/// Isolate'e taşınan sıkıştırma parametreleri.
class _CompressArgs {
  final Uint8List bytes;
  final int maxDimension;
  final int quality;
  const _CompressArgs(this.bytes, this.maxDimension, this.quality);
}

/// Ana isolate'i bloklamadan (compute ile) çalışan sıkıştırma.
Uint8List _compressInIsolate(_CompressArgs args) {
  final decoded = img.decodeImage(args.bytes);
  if (decoded == null) return args.bytes;

  img.Image out = decoded;
  final longest =
      decoded.width > decoded.height ? decoded.width : decoded.height;
  if (longest > args.maxDimension) {
    if (decoded.width >= decoded.height) {
      out = img.copyResize(decoded, width: args.maxDimension);
    } else {
      out = img.copyResize(decoded, height: args.maxDimension);
    }
  }
  return Uint8List.fromList(img.encodeJpg(out, quality: args.quality));
}

class TeamStorageService {
  final _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  /// Büyük fotoğrafları yüklemeden önce yeniden boyutlandırıp JPEG'e sıkıştırır.
  /// Böylece 5-12 MB'lık galeri fotoğrafları ~200-600 KB'a iner ve yükleme
  /// çok daha hızlı tamamlanır.
  Future<Uint8List> _prepareImageBytes(
    File file, {
    int maxDimension = 2000,
    int quality = 80,
  }) async {
    final bytes = await file.readAsBytes();
    try {
      return await compute(
        _compressInIsolate,
        _CompressArgs(bytes, maxDimension, quality),
      );
    } catch (_) {
      // Sıkıştırma başarısız olursa orijinali kullan.
      return bytes;
    }
  }

  /// Uploads an image to team storage. For measurement backgrounds (PDF page
  /// renders) pass a higher [maxDimension]/[quality] so zooming stays sharp;
  /// gallery photos keep the smaller default for faster uploads.
  Future<String> uploadImage(
    String teamId,
    File file, {
    int maxDimension = 2000,
    int quality = 80,
  }) async {
    final data = await _prepareImageBytes(
      file,
      maxDimension: maxDimension,
      quality: quality,
    );
    final fileName = '${_uuid.v4()}.jpg';
    final ref = _storage.ref('teams/$teamId/images/$fileName');
    await ref.putData(
      data,
      SettableMetadata(
        contentType: 'image/jpeg',
        cacheControl: 'public,max-age=31536000',
      ),
    );
    return await ref.getDownloadURL();
  }

  Future<String> uploadPdf(String teamId, File file) async {
    final fileName = '${_uuid.v4()}.pdf';
    final ref = _storage.ref('teams/$teamId/pdfs/$fileName');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<String> uploadChatImage(String teamId, File file) async {
    final data = await _prepareImageBytes(file, maxDimension: 1600, quality: 78);
    final fileName = '${_uuid.v4()}.jpg';
    final ref = _storage.ref('teams/$teamId/chat_images/$fileName');
    await ref.putData(
      data,
      SettableMetadata(
        contentType: 'image/jpeg',
        cacheControl: 'public,max-age=31536000',
      ),
    );
    return await ref.getDownloadURL();
  }
}
