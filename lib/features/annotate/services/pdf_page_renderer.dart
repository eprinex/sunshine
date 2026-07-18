import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';

/// PDF sayfasını yüksek kaliteli bitmap'e çevirir (yakınlaştırmada net kalsın).
class PdfPageRenderer {
  PdfPageRenderer._();

  /// A4 ~3508 px uzun kenar — ölçümde zoom bozulmasın.
  /// Hız için yalnızca seçilen sayfa render edilir (tüm sayfalar değil).
  static const double renderDpi = 300;

  static Future<PdfRenderResult> renderPage({
    required File pdfFile,
    int pageIndex = 0,
    int? knownPageCount,
    bool copySource = true,
  }) async {
    final bytes = await pdfFile.readAsBytes();
    final pageCount = knownPageCount ?? await countPagesFromBytes(bytes);

    if (pageIndex < 0 || pageIndex >= pageCount) {
      throw Exception(
        pageCount == 0
            ? 'PDF sayfası okunamadı'
            : 'Sayfa ${pageIndex + 1} bulunamadı (toplam $pageCount)',
      );
    }

    // Sadece seçilen sayfa — eski kod tüm sayfaları 300 DPI çizerdi (~1 dk).
    PdfRaster? raster;
    await for (final page in Printing.raster(
      bytes,
      pages: [pageIndex],
      dpi: renderDpi,
    )) {
      raster = page;
      break;
    }

    if (raster == null) {
      throw Exception('Sayfa ${pageIndex + 1} render edilemedi');
    }

    final pngBytes = await _flattenRasterOntoWhite(raster);

    final dir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${dir.path}/sunshine_annotations/pdf_renders');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final out = File('${outDir.path}/${const Uuid().v4()}.png');
    await out.writeAsBytes(pngBytes, flush: true);

    // For page navigation we render only; the raw PDF is already stored, so
    // avoid duplicating it. When importing (copySource=true) keep a private copy.
    String pdfPath = pdfFile.path;
    if (copySource) {
      final pdfDir = Directory('${dir.path}/sunshine_annotations/pdf_sources');
      if (!await pdfDir.exists()) {
        await pdfDir.create(recursive: true);
      }
      final savedPdf = File('${pdfDir.path}/${const Uuid().v4()}.pdf');
      await pdfFile.copy(savedPdf.path);
      pdfPath = savedPdf.path;
    }

    return PdfRenderResult(
      imagePath: out.path,
      pdfPath: pdfPath,
      pageIndex: pageIndex,
      pageCount: pageCount,
    );
  }

  /// Şeffaf PDF → opak beyaz zemin. Orijinal çözünürlük korunur (küçültme yok).
  static Future<Uint8List> _flattenRasterOntoWhite(PdfRaster raster) async {
    final src = await raster.toImage();
    try {
      final w = src.width;
      final h = src.height;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      canvas.drawImage(src, ui.Offset.zero, ui.Paint());
      final picture = recorder.endRecording();
      final flat = await picture.toImage(w, h);
      try {
        final data = await flat.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) {
          throw Exception('PNG encode başarısız');
        }
        return data.buffer.asUint8List();
      } finally {
        flat.dispose();
      }
    } finally {
      src.dispose();
    }
  }

  static Future<int> countPages(File pdfFile) async {
    final bytes = await pdfFile.readAsBytes();
    return countPagesFromBytes(bytes);
  }

  /// Sayfa sayısı: PDF meta verisinden (anında). Fallback: düşük DPI tarama.
  static Future<int> countPagesFromBytes(Uint8List bytes) async {
    final parsed = _tryParsePageCount(bytes);
    if (parsed != null && parsed > 0) return parsed;

    var count = 0;
    await for (final _ in Printing.raster(bytes, dpi: 72)) {
      count++;
      if (count > 200) break;
    }
    return count;
  }

  static int? _tryParsePageCount(Uint8List bytes) {
    final text = latin1.decode(bytes, allowInvalid: true);
    var best = 0;

    for (final m in RegExp(
      r'/Type\s*/Pages\b(?:(?!>>).)*?/Count\s+(\d+)',
      dotAll: true,
    ).allMatches(text)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n > best) best = n;
    }
    for (final m in RegExp(
      r'/Count\s+(\d+)(?:(?!>>).)*?/Type\s*/Pages\b',
      dotAll: true,
    ).allMatches(text)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n > best) best = n;
    }

    return best > 0 ? best : null;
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
