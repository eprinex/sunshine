import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/perspective_circle_geom.dart';

/// A magnifying glass widget fixed at the top-left corner of the screen.
/// Shows a magnified view of the area around the user's finger position,
/// including the image, grid lines, and all existing annotations.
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
  final List<Annotation> annotations;
  final bool showGrid;
  final double gridStep;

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
    this.size = 140,
    this.annotations = const [],
    this.showGrid = true,
    this.gridStep = 30,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 12,
      top: 56,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.7),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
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
                showGrid: showGrid,
                gridStep: gridStep,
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
  final bool showGrid;
  final double gridStep;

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
    this.showGrid = true,
    this.gridStep = 30,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Solid background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFFF0F0F0),
    );

    // World-space point under the touch
    final wx = (touchPosition.dx - pan.dx) / zoom;
    final wy = (touchPosition.dy - pan.dy) / zoom;
    final worldTouch = Offset(wx, wy);

    final halfW = size.width / 2;
    final halfH = size.height / 2;
    
    // Effective magnification includes the current canvas zoom
    final effectiveMag = magnification * zoom;

    // ── Image layer (safe: only render the small visible portion) ──────────
    if (image != null && imageBounds != null && imageSize != null) {
      // Calculate the ratio from image pixels to imageBounds (world space)
      final imgScaleX = image!.width / imageBounds!.width;
      final imgScaleY = image!.height / imageBounds!.height;

      // The visible radius in world space
      final visRadiusW = halfW / effectiveMag;
      final visRadiusH = halfH / effectiveMag;

      // Source rect in image pixel coordinates
      final srcCenterX = (wx - imageBounds!.left) * imgScaleX;
      final srcCenterY = (wy - imageBounds!.top) * imgScaleY;
      final srcHalfW = visRadiusW * imgScaleX;
      final srcHalfH = visRadiusH * imgScaleY;

      final src = Rect.fromCenter(
        center: Offset(srcCenterX, srcCenterY),
        width: srcHalfW * 2,
        height: srcHalfH * 2,
      );
      final dst = Rect.fromLTWH(0, 0, size.width, size.height);
      canvas.drawImageRect(image!, src, dst, Paint()..filterQuality = FilterQuality.medium);
    }

    // ── Grid layer (in world space via transform) ─────────────────────────
    if (showGrid) {
      canvas.save();
      canvas.translate(halfW, halfH);
      canvas.scale(effectiveMag);
      canvas.translate(-worldTouch.dx, -worldTouch.dy);

      final visR = halfW / effectiveMag;
      final left = worldTouch.dx - visR;
      final top = worldTouch.dy - visR;
      final right = worldTouch.dx + visR;
      final bottom = worldTouch.dy + visR;

      final gridPaint = Paint()
        ..color = Colors.indigo.withValues(alpha: 0.18)
        ..strokeWidth = 0.4 / effectiveMag;

      final startX = (left / gridStep).floor() * gridStep;
      for (double x = startX; x <= right; x += gridStep) {
        canvas.drawLine(Offset(x, top), Offset(x, bottom), gridPaint);
      }
      final startY = (top / gridStep).floor() * gridStep;
      for (double y = startY; y <= bottom; y += gridStep) {
        canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      }
      canvas.restore();
    }

    // ── Annotation layer (in world space via transform) ───────────────────
    canvas.save();
    canvas.translate(halfW, halfH);
    canvas.scale(effectiveMag);
    canvas.translate(-worldTouch.dx, -worldTouch.dy);

    for (final ann in annotations.where((a) => a.deletedAt == null)) {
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
        ..strokeWidth = ann.strokeWidth / effectiveMag
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      if (worldPts.length >= 2) {
        switch (ann.type) {
          case AnnotationType.freehand:
          case AnnotationType.polyline:
            final path = Path()..moveTo(worldPts.first.dx, worldPts.first.dy);
            for (int i = 1; i < worldPts.length; i++) {
              path.lineTo(worldPts[i].dx, worldPts[i].dy);
            }
            canvas.drawPath(path, paint);
          case AnnotationType.rectangle:
            if (ann.perspectiveCircle && worldPts.length >= 4) {
              final path = Path()
                ..moveTo(worldPts[0].dx, worldPts[0].dy)
                ..lineTo(worldPts[1].dx, worldPts[1].dy)
                ..lineTo(worldPts[2].dx, worldPts[2].dy)
                ..lineTo(worldPts[3].dx, worldPts[3].dy)
                ..close();
              canvas.drawPath(path, paint);
            } else {
              canvas.drawRect(Rect.fromPoints(worldPts[0], worldPts[1]), paint);
            }
          case AnnotationType.circle:
            if (ann.perspectiveCircle && worldPts.length >= 3) {
              final geom = PerspectiveCircleGeom.fromPoints(worldPts);
              canvas.save();
              canvas.translate(geom.center.dx, geom.center.dy);
              canvas.rotate(geom.rotation);
              canvas.drawOval(
                Rect.fromCenter(
                  center: Offset.zero,
                  width: geom.majorRadius * 2,
                  height: geom.minorRadius * 2,
                ),
                paint,
              );
              canvas.restore();
            } else {
              canvas.drawCircle(
                worldPts[0],
                (worldPts[1] - worldPts[0]).distance,
                paint,
              );
            }
          case AnnotationType.triangle:
            if (worldPts.length >= 3) {
              canvas.drawPath(Path()..moveTo(worldPts[0].dx,worldPts[0].dy)..lineTo(worldPts[1].dx,worldPts[1].dy)..lineTo(worldPts[2].dx,worldPts[2].dy)..close(), paint);
            }
          default:
            canvas.drawLine(worldPts.first, worldPts.last, paint);
        }
        // Endpoint dots
        final dotR = 2.0 / effectiveMag;
        final dotPaint = Paint()..color = Color(ann.colorValue);
        canvas.drawCircle(worldPts.first, dotR, dotPaint);
        canvas.drawCircle(worldPts.last, dotR, dotPaint);
      }
    }
    canvas.restore();

    // ── Crosshair (widget space, always at exact center) ──────────────────
    final cx = halfW;
    final cy = halfH;
    final cp = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.85)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(cx - 12, cy), Offset(cx - 3, cy), cp);
    canvas.drawLine(Offset(cx + 3, cy), Offset(cx + 12, cy), cp);
    canvas.drawLine(Offset(cx, cy - 12), Offset(cx, cy - 3), cp);
    canvas.drawLine(Offset(cx, cy + 3), Offset(cx, cy + 12), cp);
    canvas.drawCircle(Offset(cx, cy), 1.5, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx, cy), 1.5, Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8);
  }

  @override
  bool shouldRepaint(covariant _MagnifierPainter old) =>
    old.touchPosition != touchPosition || old.pan != pan ||
    old.zoom != zoom || old.image != image ||
    old.imageBounds != imageBounds || old.annotations != annotations;
}
