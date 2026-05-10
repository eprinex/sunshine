import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';

/// A magnifying glass widget that follows touch position and shows
/// magnified content — including the image AND all existing annotation lines.
class TouchMagnifier extends StatelessWidget {
  final Offset touchPosition;
  final ui.Image? image;
  final Size canvasSize;
  final Offset pan;
  final double zoom;
  final Rect? imageBounds;
  final Size? imageSize;
  final double magnification;
  final double size;
  /// Completed annotations drawn into the magnifier so the user can snap to
  /// existing endpoints precisely.
  final List<Annotation> annotations;

  const TouchMagnifier({
    super.key,
    required this.touchPosition,
    required this.image,
    required this.canvasSize,
    required this.pan,
    required this.zoom,
    this.imageBounds,
    this.imageSize,
    this.magnification = 2.5,
    this.size = 130,
    this.annotations = const [],
  });

  @override
  Widget build(BuildContext context) {
    final magnifierOffset = Offset(
      touchPosition.dx.clamp(size / 2, canvasSize.width - size / 2),
      (touchPosition.dy - size - 24).clamp(size / 2, canvasSize.height - size / 2),
    );

    return Positioned(
      left: magnifierOffset.dx - size / 2,
      top: magnifierOffset.dy - size / 2,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFF59E0B), width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 14,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipOval(
            child: CustomPaint(
              painter: _MagnifierPainter(
                image: image,
                touchPosition: touchPosition,
                pan: pan,
                zoom: zoom,
                imageBounds: imageBounds,
                imageSize: imageSize,
                magnification: magnification,
                canvasSize: canvasSize,
                annotations: annotations,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MagnifierPainter extends CustomPainter {
  final ui.Image? image;
  final Offset touchPosition;
  final Offset pan;
  final double zoom;
  final Rect? imageBounds;
  final Size? imageSize;
  final double magnification;
  final Size canvasSize;
  final List<Annotation> annotations;

  _MagnifierPainter({
    required this.image,
    required this.touchPosition,
    required this.pan,
    required this.zoom,
    this.imageBounds,
    this.imageSize,
    required this.magnification,
    required this.canvasSize,
    this.annotations = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Checkerboard background (shows when outside image)
    _drawCheckerboard(canvas, size);

    // Compute the world-space point under the touch
    final wx = (touchPosition.dx - pan.dx) / zoom;
    final wy = (touchPosition.dy - pan.dy) / zoom;
    final worldTouch = Offset(wx, wy);

    // ── Image layer ──────────────────────────────────────────────────────────
    if (image != null && imageBounds != null && imageSize != null &&
        imageBounds!.contains(worldTouch)) {
      final nx = (wx - imageBounds!.left) / imageBounds!.width;
      final ny = (wy - imageBounds!.top) / imageBounds!.height;
      final ipx = nx * image!.width;
      final ipy = ny * image!.height;
      final magR = (size.width / 2) / magnification;
      final src = Rect.fromCenter(center: Offset(ipx, ipy), width: magR * 2, height: magR * 2);
      final dst = Rect.fromCenter(center: Offset(size.width/2, size.height/2), width: size.width, height: size.height);
      canvas.drawImageRect(image!, src, dst, Paint()..filterQuality = FilterQuality.high);
    }

    // ── Annotation layer ─────────────────────────────────────────────────────
    // Scale so the magnifier's world maps to the circular viewport
    final magScale = magnification;
    final halfW = size.width / 2;
    final halfH = size.height / 2;

    canvas.save();
    canvas.translate(halfW, halfH);
    canvas.scale(magScale);
    canvas.translate(-worldTouch.dx, -worldTouch.dy);

    for (final ann in annotations.where((a) => a.deletedAt == null)) {
      // Transform annotation points from normalized to world space
      List<Offset> worldPts;
      if (imageBounds != null && imageSize != null) {
        worldPts = ann.points.map((p) => Offset(
          imageBounds!.left + (p.dx / 1000) * imageBounds!.width,
          imageBounds!.top  + (p.dy / 1000) * imageBounds!.height,
        )).toList();
      } else {
        worldPts = ann.points;
      }

      final paint = Paint()
        ..color = Color(ann.colorValue)
        ..strokeWidth = ann.strokeWidth / magnification
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      if (worldPts.length >= 2) {
        switch (ann.type) {
          case AnnotationType.freehand:
          case AnnotationType.polyline:
            final path = Path()..moveTo(worldPts.first.dx, worldPts.first.dy);
            for (int i = 1; i < worldPts.length; i++) path.lineTo(worldPts[i].dx, worldPts[i].dy);
            canvas.drawPath(path, paint);
          case AnnotationType.rectangle:
            canvas.drawRect(Rect.fromPoints(worldPts[0], worldPts[1]), paint);
          case AnnotationType.circle:
            canvas.drawCircle(worldPts[0], (worldPts[1]-worldPts[0]).distance, paint);
          case AnnotationType.triangle:
            if (worldPts.length >= 3) {
              canvas.drawPath(Path()..moveTo(worldPts[0].dx,worldPts[0].dy)..lineTo(worldPts[1].dx,worldPts[1].dy)..lineTo(worldPts[2].dx,worldPts[2].dy)..close(), paint);
            }
          default:
            canvas.drawLine(worldPts.first, worldPts.last, paint);
        }
        // Draw endpoint dots to make snapping obvious
        for (final pt in [worldPts.first, worldPts.last]) {
          canvas.drawCircle(pt, 3 / magnification, Paint()..color = Color(ann.colorValue)..style = PaintingStyle.fill);
        }
      }
    }
    canvas.restore();

    // ── Crosshair ────────────────────────────────────────────────────────────
    final cx = size.width / 2;
    final cy = size.height / 2;
    final cp = Paint()..color = const Color(0xFFF59E0B)..strokeWidth = 1.5;
    canvas.drawLine(Offset(cx - 10, cy), Offset(cx + 10, cy), cp);
    canvas.drawLine(Offset(cx, cy - 10), Offset(cx, cy + 10), cp);
    // Center gap
    canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = const Color(0xFFF59E0B)..style = PaintingStyle.stroke..strokeWidth = 1.2);
  }

  void _drawCheckerboard(Canvas canvas, Size size) {
    const sq = 8.0;
    final p1 = Paint()..color = const Color(0xFFE8E8E8);
    final p2 = Paint()..color = const Color(0xFFCCCCCC);
    for (double x = 0; x < size.width; x += sq) {
      for (double y = 0; y < size.height; y += sq) {
        final even = ((x / sq).floor() + (y / sq).floor()) % 2 == 0;
        canvas.drawRect(Rect.fromLTWH(x, y, sq, sq), even ? p1 : p2);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MagnifierPainter old) =>
    old.touchPosition != touchPosition || old.pan != pan ||
    old.zoom != zoom || old.image != image ||
    old.imageBounds != imageBounds || old.annotations != annotations;
}
