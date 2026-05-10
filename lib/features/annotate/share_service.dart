import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/pdf_export_service.dart';

class ShareService {
  static Future<void> shareAsImage({
    required GlobalKey canvasKey,
    required String projectName,
  }) async {
    try {
      // Capture canvas as image
      final RenderRepaintBoundary boundary = 
          canvasKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      
      if (byteData == null) {
        throw Exception('Resim oluşturulamadı');
      }
      
      final Uint8List pngBytes = byteData.buffer.asUint8List();
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/${projectName}_olcum.png');
      await file.writeAsBytes(pngBytes);
      
      // Share the image
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$projectName - Ölçüm Resmi',
      );
      
    } catch (e) {
      throw Exception('Resim paylaşılırken hata: $e');
    }
  }
  
  static Future<void> shareAsPDF({
    required List<Annotation> annotations,
    required String projectName,
    File? backgroundImage,
  }) async {
    try {
      final file = await PDFExportService.exportToPDF(
        annotations: annotations,
        projectName: projectName,
        backgroundImage: backgroundImage,
      );
      
      // Share the PDF file
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$projectName - Ölçüm Raporu (PDF)',
      );
    } catch (e) {
      throw Exception('PDF paylaşılırken hata: $e');
    }
  }
  
  static Future<void> shareAsJSON({
    required List<Annotation> annotations,
    required String projectName,
  }) async {
    try {
      // Filter out deleted annotations
      final activeAnnotations = annotations.where((a) => a.deletedAt == null).toList();
      
      // Create JSON data
      final jsonData = {
        'projectName': projectName,
        'exportDate': DateTime.now().toIso8601String(),
        'annotationCount': activeAnnotations.length,
        'annotations': activeAnnotations.map((a) => a.toJson()).toList(),
      };
      
      // Convert to pretty JSON string
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonData);
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/${projectName}_olcumler.json');
      await file.writeAsString(jsonString);
      
      // Share the JSON file
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$projectName - Ölçüm Verileri (JSON)',
      );
      
    } catch (e) {
      throw Exception('JSON paylaşılırken hata: $e');
    }
  }
  
  static Future<void> shareAsText({
    required List<Annotation> annotations,
    required String projectName,
  }) async {
    try {
      // Filter out deleted annotations
      final activeAnnotations = annotations.where((a) => a.deletedAt == null).toList();
      
      // Create text report
      final buffer = StringBuffer();
      buffer.writeln('$projectName - Ölçüm Raporu');
      buffer.writeln('=' * 40);
      buffer.writeln('Tarih: ${DateTime.now().toString().split(' ')[0]}');
      buffer.writeln('Toplam Ölçüm: ${activeAnnotations.length}');
      buffer.writeln();
      
      for (int i = 0; i < activeAnnotations.length; i++) {
        final annotation = activeAnnotations[i];
        buffer.writeln('${i + 1}. ${annotation.name ?? 'Ölçüm ${i + 1}'}');
        if (annotation.label != null) {
          buffer.writeln('   Değer: ${annotation.label}');
        }
        buffer.writeln('   Tür: ${_getTypeString(annotation.type)}');
        if (annotation.locked) {
          buffer.writeln('   Durum: Kilitli');
        }
        buffer.writeln();
      }
      
      buffer.writeln('Bu rapor Sunshine Life Hub uygulaması ile oluşturulmuştur.');
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/${projectName}_rapor.txt');
      await file.writeAsString(buffer.toString());
      
      // Share the text file
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$projectName - Ölçüm Raporu',
      );
      
    } catch (e) {
      throw Exception('Metin paylaşılırken hata: $e');
    }
  }
  
  static String _getTypeString(AnnotationType type) {
    switch (type) {
      case AnnotationType.line:
        return 'Çizgi Ölçümü';
      case AnnotationType.rectangle:
        return 'Dikdörtgen Ölçümü';
      case AnnotationType.circle:
        return 'Daire Ölçümü';
      case AnnotationType.polygon:
        return 'Çokgen Ölçümü';
      case AnnotationType.arrow:
        return 'Ok İşareti';
      case AnnotationType.freehand:
        return 'Serbest Çizim';
      case AnnotationType.counter:
        return 'Sayaç İşareti';
      case AnnotationType.note:
        return 'Metin Notu';
      case AnnotationType.triangle:
        return 'Üçgen Ölçümü';
      case AnnotationType.dashedLine:
        return 'Kesikli Çizgi';
      case AnnotationType.dimension:
        return 'Ölçü Çizgisi';
      case AnnotationType.polyline:
        return 'Çoklu Çizgi';
      case AnnotationType.point:
        return 'Nokta İşareti';
      case AnnotationType.angle:
        return 'Açı Ölçümü';
      case AnnotationType.text:
        return 'Metin';
    }
  }
}
