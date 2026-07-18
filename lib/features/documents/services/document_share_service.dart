import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DocumentShareService {
  const DocumentShareService._();

  static Future<void> shareLocalFile(File file, {String? subject}) async {
    if (!await file.exists()) {
      throw StateError('Paylaşılacak dosya bulunamadı.');
    }
    await Share.shareXFiles([XFile(file.path)], subject: subject);
  }

  static Future<File> downloadToTemporaryFile(
    String url, {
    required String fileName,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Dosya indirilemedi (${response.statusCode})');
      }
      final cache = await getTemporaryDirectory();
      final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final file = File(
        '${cache.path}${Platform.pathSeparator}shared_$safeName',
      );
      await response.pipe(file.openWrite());
      return file;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> shareRemoteFile(
    String url, {
    required String fileName,
    String? subject,
  }) async {
    final file = await downloadToTemporaryFile(url, fileName: fileName);
    await shareLocalFile(file, subject: subject);
  }
}
