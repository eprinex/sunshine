import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'dart:math';

class InteractivePainter extends CustomPainter {
  final List<Annotation> annotations;
  final Annotation? inProgress;
  final double? unitsPerPixel;
  final UnitType unit;
  final Offset pan;
  final double zoom;
  final Rect? imageBounds;
  final Size? imageSize;
  final double animPhase;

  InteractivePainter({
    required this.annotations,
    required this.inProgress,
    this.unitsPerPixel,
    required this.unit,
    required this.pan,
    required this.zoom,
    this.imageBounds,
    this.imageSize,
    this.animPhase = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(pan.dx, pan.dy);
    canvas.scale(zoom);
    final activeAnnotations = annotations.where((a) => a.deletedAt == null).toList();
    final allAnnotations = [...activeAnnotations];
    if (inProgress != null) allAnnotations.add(inProgress!);
    for (final ann in allAnnotations) {
      final transformedAnnotation = _transformAnnotation(ann);
      _drawAnnotation(canvas, transformedAnnotation);
      _drawHandles(canvas, transformedAnnotation);
    }
    canvas.restore();
  }

  Annotation _transformAnnotation(Annotation ann) {
    if (imageBounds == null || imageSize == null) return ann;
    final transformedPoints = ann.points.map((p) {
      final normalizedX = p.dx / 1000;
      final normalizedY = p.dy / 1000;
      return Offset(
        imageBounds!.left + normalizedX * imageBounds!.width,
        imageBounds!.top + normalizedY * imageBounds!.height,
      );
    }).toList();
    return ann.copyWith(points: transformedPoints);
  }

  void _drawAnnotation(Canvas canvas, Annotation ann) {
    final paint = Paint()
      ..color = Color(ann.colorValue)
      ..strokeWidth = ann.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    switch (ann.type) {
      case AnnotationType.triangle:
        _drawTriangle(canvas, ann, paint);
        break;
      case AnnotationType.rectangle:
        _drawRectangle(canvas, ann, paint);
        break;
      case AnnotationType.circle:
        _drawCircle(canvas, ann, paint);
        break;
      case AnnotationType.arrow:
        _drawArrow(canvas, ann, paint);
        break;
      default:
        if (ann.points.length >= 2) {
          canvas.drawLine(ann.points.first, ann.points.last, paint);
        }
        break;
    }
  }

  void _drawTriangle(Canvas canvas, Annotation ann, Paint paint) {
    if (ann.points.length < 3) return;
    final path = Path()
      ..moveTo(ann.points[0].dx, ann.points[0].dy)
      ..lineTo(ann.points[1].dx, ann.points[1].dy)
      ..lineTo(ann.points[2].dx, ann.points[2].dy)
      ..close();
    if (ann.selected) {
      final highlightPaint = Paint()
        ..color = Color(ann.colorValue).withValues(alpha: 0.2)
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, highlightPaint);
    }
    canvas.drawPath(path, paint);
  }

  void _drawRectangle(Canvas canvas, Annotation ann, Paint paint) {
    if (ann.points.length < 2) return;
    final rect = Rect.fromPoints(ann.points[0], ann.points[1]);
    if (ann.selected) {
      final highlightPaint = Paint()
        ..color = Color(ann.colorValue).withValues(alpha: 0.2)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, highlightPaint);
    }
    canvas.drawRect(rect, paint);
  }

  void _drawCircle(Canvas canvas, Annotation ann, Paint paint) {
    if (ann.points.length < 2) return;
    final center = ann.points[0];
    final edge = ann.points[1];
    final radius = (edge - center).distance;
    if (ann.selected) {
      final highlightPaint = Paint()
        ..color = Color(ann.colorValue).withValues(alpha: 0.2)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, highlightPaint);
    }
    canvas.drawCircle(center, radius, paint);
  }

  void _drawArrow(Canvas canvas, Annotation ann, Paint paint) {
    if (ann.points.length < 2) return;
    final start = ann.points[0];
    final end = ann.points[1];

    canvas.drawLine(start, end, paint);

    _drawArrowEndpoint(canvas, start, end, ann.arrowStartStyle, paint);
    _drawArrowEndpoint(canvas, end, start, ann.arrowEndStyle, paint);
  }

  void _drawArrowEndpoint(
    Canvas canvas,
    Offset position,
    Offset direction,
    ArrowEndStyle style,
    Paint paint,
  ) {
    const arrowSize = 12.0;
    final angle = (direction - position).direction;

    switch (style) {
      case ArrowEndStyle.arrow:
        final p1 = Offset(
          position.dx - arrowSize * 1.5 * cos(angle - pi / 6),
          position.dy - arrowSize * 1.5 * sin(angle - pi / 6),
        );
        final p2 = Offset(
          position.dx - arrowSize * 1.5 * cos(angle + pi / 6),
          position.dy - arrowSize * 1.5 * sin(angle + pi / 6),
        );
        final arrowPaint = Paint()
          ..color = paint.color
          ..strokeWidth = paint.strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawLine(position, p1, arrowPaint);
        canvas.drawLine(position, p2, arrowPaint);
        break;
      case ArrowEndStyle.line:
        final perpAngle = angle + pi / 2;
        final p1 = Offset(
          position.dx + arrowSize * cos(perpAngle),
          position.dy + arrowSize * sin(perpAngle),
        );
        final p2 = Offset(
          position.dx - arrowSize * cos(perpAngle),
          position.dy - arrowSize * sin(perpAngle),
        );
        canvas.drawLine(p1, p2, paint);
        break;
      case ArrowEndStyle.circle:
        final circlePaint = Paint()
          ..color = paint.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = paint.strokeWidth;
        canvas.drawCircle(position, arrowSize / 2, circlePaint);
        break;
      case ArrowEndStyle.filledCircle:
        final circlePaint = Paint()
          ..color = paint.color
          ..style = PaintingStyle.fill;
        canvas.drawCircle(position, arrowSize / 2, circlePaint);
        break;
      case ArrowEndStyle.none:
        break;
    }
  }

  void _drawHandles(Canvas canvas, Annotation ann) {
    if (!ann.showHandles) return;
    final handleSize = 12.0 / zoom;
    final borderWidth = 2.0 / zoom;
    switch (ann.type) {
      case AnnotationType.triangle:
        if (ann.points.length < 3) return;
        for (int i = 0; i < 3; i++) {
          _drawHandle(canvas, ann.points[i], handleSize, borderWidth,
              Colors.white, Colors.red, '${i + 1}');
        }
        final triCenter = Offset(
          (ann.points[0].dx + ann.points[1].dx + ann.points[2].dx) / 3,
          (ann.points[0].dy + ann.points[1].dy + ann.points[2].dy) / 3,
        );
        _drawHandle(canvas, triCenter, handleSize * 1.2, borderWidth,
            Colors.white, Colors.blue, 'S');
        break;
      case AnnotationType.rectangle:
        if (ann.points.length < 2) return;
        final rect = Rect.fromPoints(ann.points[0], ann.points[1]);
        final corners = [
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ];
        for (int i = 0; i < corners.length; i++) {
          _drawHandle(canvas, corners[i], handleSize, borderWidth,
              Colors.white, Colors.red, '${i + 1}');
        }
        _drawHandle(canvas, rect.center, handleSize * 1.2, borderWidth,
            Colors.white, Colors.blue, 'S');
        break;
      case AnnotationType.circle:
        if (ann.points.length < 2) return;
        final center = ann.points[0];
        final radius = (ann.points[1] - center).distance;
        final handles = [
          Offset(center.dx, center.dy - radius),
          Offset(center.dx + radius, center.dy),
          Offset(center.dx, center.dy + radius),
          Offset(center.dx - radius, center.dy),
        ];
        for (int i = 0; i < handles.length; i++) {
          _drawHandle(canvas, handles[i], handleSize, borderWidth,
              Colors.white, Colors.red, '${i + 1}');
        }
        _drawHandle(canvas, center, handleSize * 1.2, borderWidth,
            Colors.white, Colors.blue, 'S');
        break;
      default:
        if (ann.points.length >= 2) {
          _drawHandle(canvas, ann.points[0], handleSize, borderWidth,
              Colors.white, Colors.red, '1');
          _drawHandle(canvas, ann.points[1], handleSize, borderWidth,
              Colors.white, Colors.red, '2');
        }
        break;
    }
  }

  void _drawHandle(
    Canvas canvas,
    Offset position,
    double size,
    double borderWidth,
    Color fillColor,
    Color borderColor,
    String label,
  ) {
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(position, size, borderPaint);
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(position, size - borderWidth, fillPaint);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: borderColor,
          fontSize: size * 1.2,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(position.dx - tp.width / 2, position.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant InteractivePainter oldDelegate) {
    return oldDelegate.annotations != annotations ||
        oldDelegate.inProgress != inProgress ||
        oldDelegate.pan != pan ||
        oldDelegate.zoom != zoom ||
        oldDelegate.imageBounds != imageBounds ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.animPhase != animPhase;
  }

  static String? getTappedHandle(
    Offset tapPos,
    Annotation annotation,
    double zoom,
  ) {
    if (annotation.points.isEmpty) return null;
    final touchRadius = 35.0 / zoom;
    switch (annotation.type) {
      case AnnotationType.triangle:
        if (annotation.points.length < 3) return null;
        for (int i = 0; i < 3; i++) {
          if ((tapPos - annotation.points[i]).distance < touchRadius) {
            return 'point_$i';
          }
        }
        final triCenter = Offset(
          (annotation.points[0].dx +
                  annotation.points[1].dx +
                  annotation.points[2].dx) /
              3,
          (annotation.points[0].dy +
                  annotation.points[1].dy +
                  annotation.points[2].dy) /
              3,
        );
        if ((tapPos - triCenter).distance < touchRadius * 1.2) return 'center';
        return null;
      case AnnotationType.rectangle:
        if (annotation.points.length < 2) return null;
        final rect =
            Rect.fromPoints(annotation.points[0], annotation.points[1]);
        final corners = [
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ];
        for (int i = 0; i < corners.length; i++) {
          if ((tapPos - corners[i]).distance < touchRadius) return 'point_$i';
        }
        if ((tapPos - rect.center).distance < touchRadius * 1.2) {
          return 'center';
        }
        return null;
      case AnnotationType.circle:
        if (annotation.points.length < 2) return null;
        final c = annotation.points[0];
        final r = (annotation.points[1] - c).distance;
        final handles = [
          Offset(c.dx, c.dy - r),
          Offset(c.dx + r, c.dy),
          Offset(c.dx, c.dy + r),
          Offset(c.dx - r, c.dy),
        ];
        for (int i = 0; i < handles.length; i++) {
          if ((tapPos - handles[i]).distance < touchRadius) return 'point_$i';
        }
        if ((tapPos - c).distance < touchRadius * 1.2) return 'center';
        return null;
      default:
        if (annotation.points.length >= 2) {
          final p0 = annotation.points[0];
          final p1 = annotation.points[1];
          final center = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
          if ((tapPos - p0).distance < touchRadius) return 'point_0';
          if ((tapPos - p1).distance < touchRadius) return 'point_1';
          if ((tapPos - center).distance < touchRadius * 1.2) return 'center';
        }
        return null;
    }
  }
}
