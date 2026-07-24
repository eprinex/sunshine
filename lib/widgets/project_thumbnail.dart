import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';

/// Compact project/file thumbnail used across hub, folders, and lists.
///
/// Shows local/network images (including PDF page renders) and draws a
/// simplified annotation overlay when [annotations] are provided so
/// measurements are visible even at thumbnail size.
class ProjectThumbnail extends StatelessWidget {
  final String? imagePath;
  final FolderItemType? personalType;
  final bool isCanvas;
  final bool isPdf;
  final bool isFolder;
  final List<Annotation>? annotations;
  final Color accent;
  final BorderRadius borderRadius;
  final IconData? fallbackIcon;

  const ProjectThumbnail({
    super.key,
    this.imagePath,
    this.personalType,
    this.isCanvas = false,
    this.isPdf = false,
    this.isFolder = false,
    this.annotations,
    required this.accent,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.fallbackIcon,
  });

  factory ProjectThumbnail.personal({
    Key? key,
    required FolderItemType type,
    String? imagePath,
    List<Annotation>? annotations,
    required Color accent,
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(12)),
  }) {
    return ProjectThumbnail(
      key: key,
      imagePath: imagePath,
      personalType: type,
      isCanvas: type == FolderItemType.canvas,
      isPdf: type == FolderItemType.pdf,
      isFolder: type == FolderItemType.folder,
      annotations: annotations,
      accent: accent,
      borderRadius: borderRadius,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasNetwork = imagePath != null &&
        (imagePath!.startsWith('http://') || imagePath!.startsWith('https://'));
    final hasLocal = imagePath != null &&
        imagePath!.isNotEmpty &&
        !hasNetwork &&
        File(imagePath!).existsSync();
    final activeAnnotations = (annotations ?? const <Annotation>[])
        .where((a) => a.deletedAt == null)
        .toList();

    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasNetwork)
            Image.network(
              imagePath!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  _fallback(context, isDark: isDark),
            )
          else if (hasLocal)
            Image.file(
              File(imagePath!),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  _fallback(context, isDark: isDark),
            )
          else
            _fallback(context, isDark: isDark),
          if (activeAnnotations.isNotEmpty)
            CustomPaint(
              painter: _ThumbnailAnnotationPainter(
                annotations: activeAnnotations,
                accent: accent,
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallback(BuildContext context, {required bool isDark}) {
    final icon = fallbackIcon ??
        (isFolder
            ? Icons.folder_rounded
            : isCanvas
                ? Icons.grid_on_rounded
                : isPdf
                    ? Icons.picture_as_pdf_rounded
                    : Icons.photo_rounded);
    return CustomPaint(
      painter: isCanvas
          ? _GridPreviewPainter(isDark: isDark, accent: accent)
          : null,
      child: Container(
        color: isCanvas
            ? null
            : (isDark ? const Color(0xFF2A2A2A) : const Color(0xFFE5E7EB)),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: isDark ? Colors.grey[600] : Colors.grey[500],
          size: 28,
        ),
      ),
    );
  }
}

class _GridPreviewPainter extends CustomPainter {
  final bool isDark;
  final Color accent;

  _GridPreviewPainter({required this.isDark, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..color = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF3F4F6);
    canvas.drawRect(Offset.zero & size, bg);

    final grid = Paint()
      ..color = accent.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    const step = 14.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPreviewPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.accent != accent;
}

/// Draws normalized (0–1000) annotation strokes onto the thumbnail.
class _ThumbnailAnnotationPainter extends CustomPainter {
  final List<Annotation> annotations;
  final Color accent;

  _ThumbnailAnnotationPainter({
    required this.annotations,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final ann in annotations.take(40)) {
      if (ann.points.isEmpty) continue;
      final color = Color(ann.colorValue);
      final paint = Paint()
        ..color = color.withValues(alpha: 0.92)
        ..strokeWidth = math.max(1.2, ann.strokeWidth * 0.35)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      Offset map(Offset p) => Offset(
            (p.dx / 1000) * size.width,
            (p.dy / 1000) * size.height,
          );

      if (ann.points.length == 1) {
        canvas.drawCircle(map(ann.points.first), 2.5, paint..style = PaintingStyle.fill);
        continue;
      }

      final path = Path()..moveTo(map(ann.points.first).dx, map(ann.points.first).dy);
      for (var i = 1; i < ann.points.length; i++) {
        final p = map(ann.points[i]);
        path.lineTo(p.dx, p.dy);
      }

      if (ann.type == AnnotationType.rectangle ||
          ann.type == AnnotationType.circle ||
          ann.type == AnnotationType.polygon) {
        path.close();
      }
      canvas.drawPath(path, paint);

      if (ann.label != null && ann.label!.isNotEmpty && ann.points.isNotEmpty) {
        final center = map(ann.center);
        final tp = TextPainter(
          text: TextSpan(
            text: ann.label!,
            style: TextStyle(
              color: Colors.white,
              fontSize: 8,
              fontWeight: FontWeight.w600,
              shadows: const [
                Shadow(blurRadius: 2, color: Colors.black54),
              ],
            ),
          ),
          textDirection: ui.TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: size.width * 0.9);
        tp.paint(
          canvas,
          Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ThumbnailAnnotationPainter oldDelegate) =>
      oldDelegate.annotations != annotations || oldDelegate.accent != accent;
}
