import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';

/// PDF sayfasını yüksek DPI bitmap'e çevirir (zoom kalitesi için).
class PdfPageRenderer {
  PdfPageRenderer._();

  /// Uzun kenar hedefi — yakınlaştırmada net kalsın.
  static const int targetLongEdgePx = 3200;
  static const double renderDpi = 300;

  static Future<PdfRenderResult> renderPage({
    required File pdfFile,
    int pageIndex = 0,
  }) async {
    final bytes = await pdfFile.readAsBytes();
    var index = 0;
    Uint8List? pngBytes;
    var pageCount = 0;

    await for (final page in Printing.raster(bytes, dpi: renderDpi)) {
      if (index == pageIndex) {
        pngBytes = await page.toPng();
      }
      index++;
    }
    pageCount = index;

    if (pngBytes == null) {
      throw Exception(
        pageCount == 0
            ? 'PDF sayfası okunamadı'
            : 'Sayfa ${pageIndex + 1} bulunamadı (toplam $pageCount)',
      );
    }

    // PDF sayfaları genelde şeffaf arka planlıdır; koyu temada "karanlık delik"
    // gibi görünmesin diye beyaz zemin üzerine bastır.
    final flattened = _flattenOntoWhite(pngBytes);

    final dir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${dir.path}/sunshine_annotations/pdf_renders');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final out = File('${outDir.path}/${const Uuid().v4()}.png');
    await out.writeAsBytes(flattened, flush: true);

    // Kaynak PDF'i de sakla
    final pdfDir = Directory('${dir.path}/sunshine_annotations/pdf_sources');
    if (!await pdfDir.exists()) {
      await pdfDir.create(recursive: true);
    }
    final savedPdf = File('${pdfDir.path}/${const Uuid().v4()}.pdf');
    await pdfFile.copy(savedPdf.path);

    return PdfRenderResult(
      imagePath: out.path,
      pdfPath: savedPdf.path,
      pageIndex: pageIndex,
      pageCount: pageCount,
    );
  }

  /// Şeffaf PNG → opak beyaz zemin + içerik.
  static Uint8List _flattenOntoWhite(Uint8List pngBytes) {
    final decoded = img.decodeImage(pngBytes);
    if (decoded == null) return pngBytes;

    final canvas = img.Image(
      width: decoded.width,
      height: decoded.height,
      numChannels: 4,
    );
    img.fill(canvas, color: img.ColorRgba8(255, 255, 255, 255));
    img.compositeImage(canvas, decoded);
    return Uint8List.fromList(img.encodePng(canvas));
  }

  static Future<int> countPages(File pdfFile) async {
    final bytes = await pdfFile.readAsBytes();
    var count = 0;
    await for (final _ in Printing.raster(bytes, dpi: 72)) {
      count++;
      if (count > 200) break;
    }
    return count;
  }
}

class PdfRenderResult {
  final String imagePath;
  final String pdfPath;
  final int pageIndex;
  final int pageCount;

  const PdfRenderResult({
    required this.imagePath,
    required this.pdfPath,
    required this.pageIndex,
    required this.pageCount,
  });
}
