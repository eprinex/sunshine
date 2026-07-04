import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/core/units/units.dart';

class AnnotationPainter extends CustomPainter {
  final List<Annotation> annotations;
  final Annotation? inProgress;
  final double? unitsPerPixel;
  final UnitType unit;

  AnnotationPainter({
    required this.annotations,
    required this.inProgress,
    required this.unitsPerPixel,
    required this.unit,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final a in [...annotations, if (inProgress != null) inProgress!]) {
      final paint = Paint()
        ..color = Color(a.colorValue)
        ..strokeWidth = a.strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;

      switch (a.type) {
        case AnnotationType.freehand:
          if (a.points.length < 2) break;
          final path = Path()..moveTo(a.points.first.dx, a.points.first.dy);
          for (int i = 1; i < a.points.length; i++) {
            path.lineTo(a.points[i].dx, a.points[i].dy);
          }
          canvas.drawPath(path, paint);
          break;

        case AnnotationType.line:
        case AnnotationType.dimension:
          if (a.points.isEmpty) break;
          final p0 = a.points.first;
          final p1 = a.points.length > 1 ? a.points.last : a.points.first;
          canvas.drawLine(p0, p1, paint);

          // Show label if exists (manual or calculated)
          String? displayLabel = a.label;
          if (displayLabel == null && unitsPerPixel != null) {
            final dx = p1.dx - p0.dx;
            final dy = p1.dy - p0.dy;
            final distPx = math.sqrt(dx * dx + dy * dy);
            final distUnits = distPx * unitsPerPixel!;
            displayLabel =
                '${distUnits.toStringAsFixed(distUnits < 10 ? 2 : 1)} ${unit.label}';
          }

          if (displayLabel != null) {
            final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
            final tp = TextPainter(
              text: TextSpan(
                text: displayLabel,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();

            final bgRect = RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: mid,
                width: tp.width + 12,
                height: tp.height + 6,
              ),
              const Radius.circular(8),
            );
            final bgPaint = Paint()
              ..color = Colors.white.withValues(alpha: 0.95);
            final borderPaint = Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = Color(a.colorValue).withValues(alpha: 0.3);
            canvas.drawRRect(bgRect, bgPaint);
            canvas.drawRRect(bgRect, borderPaint);
            tp.paint(
              canvas,
              Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2),
            );
          }
          break;

        case AnnotationType.rectangle:
          if (a.points.length < 2) break;
          final rect = Rect.fromPoints(a.points[0], a.points[1]);
          canvas.drawRect(rect, paint);
          break;

        case AnnotationType.circle:
          if (a.points.length < 2) break;
          final center = a.points[0];
          final edge = a.points[1];
          final radius = (edge - center).distance;
          canvas.drawCircle(center, radius, paint);
          break;

        case AnnotationType.triangle:
          if (a.points.length < 3) break;
          final path = Path()
            ..moveTo(a.points[0].dx, a.points[0].dy)
            ..lineTo(a.points[1].dx, a.points[1].dy)
            ..lineTo(a.points[2].dx, a.points[2].dy)
            ..close();
          canvas.drawPath(path, paint);
          break;

        case AnnotationType.arrow:
          if (a.points.length < 2) break;
          final p0 = a.points[0];
          final p1 = a.points[1];
          canvas.drawLine(p0, p1, paint);

          // Draw arrowhead
          final dx = p1.dx - p0.dx;
          final dy = p1.dy - p0.dy;
          final angle = math.atan2(dy, dx);
          final arrowSize = a.strokeWidth * 3;

          final arrowPath = Path()
            ..moveTo(p1.dx, p1.dy)
            ..lineTo(
              p1.dx - arrowSize * math.cos(angle - 0.5),
              p1.dy - arrowSize * math.sin(angle - 0.5),
            )
            ..lineTo(
              p1.dx - arrowSize * math.cos(angle + 0.5),
              p1.dy - arrowSize * math.sin(angle + 0.5),
            )
            ..close();
          canvas.drawPath(arrowPath, paint..style = PaintingStyle.fill);
          paint.style = PaintingStyle.stroke;
          break;

        case AnnotationType.dashedLine:
          if (a.points.length < 2) break;
          final p0 = a.points[0];
          final p1 = a.points[1];
          _drawDashedLine(canvas, p0, p1, paint);
          break;

        case AnnotationType.polygon:
          if (a.points.length < 3) break;
          final path = Path()..moveTo(a.points.first.dx, a.points.first.dy);
          for (int i = 1; i < a.points.length; i++) {
            path.lineTo(a.points[i].dx, a.points[i].dy);
          }
          path.close();
          canvas.drawPath(path, paint);
          break;

        case AnnotationType.polyline:
          if (a.points.length < 2) break;
          final polyPath = Path()..moveTo(a.points.first.dx, a.points.first.dy);
          for (int i = 1; i < a.points.length; i++) {
            polyPath.lineTo(a.points[i].dx, a.points[i].dy);
          }
          canvas.drawPath(polyPath, paint);
          break;

        case AnnotationType.point:
          if (a.points.isEmpty) break;
          final pointPaint = Paint()
            ..color = Color(a.colorValue)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(a.points[0], a.strokeWidth * 1.5, pointPaint);
          break;

        case AnnotationType.angle:
          if (a.points.length < 3) break;
          canvas.drawLine(a.points[1], a.points[0], paint);
          canvas.drawLine(a.points[1], a.points[2], paint);

          // Draw arc
          final v1 = a.points[0] - a.points[1];
          final v2 = a.points[2] - a.points[1];
          final angle = math.atan2(v2.dy, v2.dx) - math.atan2(v1.dy, v1.dx);
          final startAngle = math.atan2(v1.dy, v1.dx);

          canvas.drawArc(
            Rect.fromCircle(center: a.points[1], radius: 30),
            startAngle,
            angle,
            false,
            paint,
          );
          break;

        case AnnotationType.counter:
          // Counter will be drawn in InteractivePainter
          break;

        case AnnotationType.note:
          // Note will be drawn in InteractivePainter
          break;

        case AnnotationType.text:
          if (a.points.isEmpty) break;
          final base = a.points[0];
          final text = a.name ?? a.label ?? '';
          if (text.isEmpty) break;
          final tp = TextPainter(
            text: TextSpan(
              text: text,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final bg = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: base,
              width: tp.width + 12,
              height: tp.height + 8,
            ),
            const Radius.circular(6),
          );
          final bgPaint = Paint()..color = Colors.white.withValues(alpha: 0.95);
          final border = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Color(a.colorValue).withValues(alpha: 0.6);
          canvas.drawRRect(bg, bgPaint);
          canvas.drawRRect(bg, border);
          tp.paint(
            canvas,
            Offset(base.dx - tp.width / 2, base.dy - tp.height / 2),
          );
          break;
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dashWidth = 5.0;
    const dashSpace = 3.0;
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    final unitX = dx / distance;
    final unitY = dy / distance;

    double currentDistance = 0;
    while (currentDistance < distance) {
      final startX = p1.dx + unitX * currentDistance;
      final startY = p1.dy + unitY * currentDistance;
      currentDistance += dashWidth;
      final endX = p1.dx + unitX * math.min(currentDistance, distance);
      final endY = p1.dy + unitY * math.min(currentDistance, distance);
      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), paint);
      currentDistance += dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant AnnotationPainter oldDelegate) {
    return oldDelegate.annotations != annotations ||
        oldDelegate.inProgress != inProgress;
  }
}
