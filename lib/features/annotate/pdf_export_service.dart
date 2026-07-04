import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:path_provider/path_provider.dart';

class PDFExportService {
  static Future<File> exportToPDF({
    required String projectName,
    required List<Annotation> annotations,
    File? backgroundImage,
    Size? canvasSize,
  }) async {
    final pdf = pw.Document();

    // Add page with measurements
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Title
              pw.Header(
                level: 0,
                child: pw.Text(
                  projectName,
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 20),

              // Date
              pw.Text(
                'Tarih: ${DateTime.now().toString().split('.')[0]}',
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
              ),
              pw.SizedBox(height: 10),

              // Stats
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(8),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                  children: [
                    _buildStat('Toplam Ölçüm', '${annotations.length}'),
                    _buildStat(
                      'Çizim',
                      '${annotations.where((a) => a.type == AnnotationType.freehand).length}',
                    ),
                    _buildStat(
                      'Ölçü',
                      '${annotations.where((a) => a.type == AnnotationType.dimension || a.type == AnnotationType.line).length}',
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // Measurements list
              pw.Text(
                'Ölçümler',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),

              ...annotations.asMap().entries.map((entry) {
                final index = entry.key;
                final annotation = entry.value;
                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 8),
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(6),
                    ),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Container(
                        width: 30,
                        height: 30,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromInt(annotation.colorValue),
                          shape: pw.BoxShape.circle,
                        ),
                        child: pw.Text(
                          '${index + 1}',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 12),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              annotation.name ??
                                  annotation.type.name.toUpperCase(),
                              style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            if (annotation.label != null)
                              pw.Text(
                                annotation.label!,
                                style: const pw.TextStyle(fontSize: 12),
                              ),
                            if (annotation.description != null)
                              pw.Text(
                                annotation.description!,
                                style: const pw.TextStyle(
                                  fontSize: 10,
                                  color: PdfColors.grey600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (annotation.locked)
                        pw.Icon(
                          const pw.IconData(0xe897), // lock icon
                          size: 16,
                          color: PdfColors.grey600,
                        ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );

    // Save to temp file
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/${projectName}_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static pw.Widget _buildStat(String label, String value) {
    return pw.Column(
      children: [
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
        ),
      ],
    );
  }

  static Future<void> sharePdf(File pdfFile) async {
    await Printing.sharePdf(
      bytes: await pdfFile.readAsBytes(),
      filename: pdfFile.path.split('/').last,
    );
  }

  static Future<void> printPdf(File pdfFile) async {
    await Printing.layoutPdf(
      onLayout: (format) async => await pdfFile.readAsBytes(),
    );
  }
}
