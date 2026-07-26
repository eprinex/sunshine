import 'dart:math';
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/core/units/units.dart';

class InteractivePainter extends CustomPainter {
  final List<Annotation> annotations;
  final Annotation? inProgress;
  final double? unitsPerPixel;
  final UnitType unit;
  final Offset pan;
  final double zoom;
  final Rect? imageBounds;
  final Size? imageSize;
  final double? liveRotationAngle;
  final String? rotatingAnnotationId;
  /// Gear spin tick – increment to animate gears. Pass a Listenable for repaint.
  final double gearAngle;
  /// Only annotations on this PDF page are drawn (0 for single-page/image).
  final int currentPageIndex;

  InteractivePainter({
    required this.annotations,
    required this.inProgress,
    this.unitsPerPixel,
    required this.unit,
    required this.pan,
    required this.zoom,
    this.imageBounds,
    this.imageSize,
    this.liveRotationAngle,
    this.rotatingAnnotationId,
    this.gearAngle = 0.0,
    this.currentPageIndex = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(pan.dx, pan.dy);
    canvas.scale(zoom);
    final active = annotations
        .where((a) => a.deletedAt == null && a.pageIndex == currentPageIndex)
        .toList();
    final all = [...active, if (inProgress != null) inProgress!];
    for (final ann in all) {
      final t = _transform(ann);
      _drawAnnotation(canvas, t);
      _drawHandles(canvas, t);
    }
    canvas.restore();
  }

  Annotation _transform(Annotation ann) {
    if (imageBounds == null || imageSize == null) return ann;
    return ann.copyWith(points: ann.points.map((p) => Offset(
      imageBounds!.left + (p.dx / 1000) * imageBounds!.width,
      imageBounds!.top  + (p.dy / 1000) * imageBounds!.height,
    )).toList());
  }

  // Static version for external use (hit testing)
  static Annotation transformAnnotation(Annotation ann, Rect? imageBounds, Size? imageSize) {
    if (imageBounds == null || imageSize == null) return ann;
    return ann.copyWith(points: ann.points.map((p) => Offset(
      imageBounds.left + (p.dx / 1000) * imageBounds.width,
      imageBounds.top  + (p.dy / 1000) * imageBounds.height,
    )).toList());
  }

  // ─── ANNOTATION DRAWING ──────────────────────────────────────────────────

  void _drawAnnotation(Canvas canvas, Annotation ann) {
    final paint = Paint()
      ..color = Color(ann.colorValue)
      ..strokeWidth = ann.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    switch (ann.type) {
      case AnnotationType.triangle:    _drawTriangle(canvas, ann, paint);
      case AnnotationType.rectangle:   _drawRectangle(canvas, ann, paint);
      case AnnotationType.circle:      _drawCircle(canvas, ann, paint);
      case AnnotationType.arrow:       _drawArrow(canvas, ann, paint);
      case AnnotationType.freehand:
        if (ann.points.length >= 2) {
          final path = Path()..moveTo(ann.points.first.dx, ann.points.first.dy);
          for (int i = 1; i < ann.points.length; i++) {
            path.lineTo(ann.points[i].dx, ann.points[i].dy);
          }
          canvas.drawPath(path, paint);
        }
      case AnnotationType.dashedLine:
        if (ann.points.length >= 2) _drawDashed(canvas, ann.points.first, ann.points.last, paint);
      case AnnotationType.angle:
        if (ann.points.length >= 3) {
          canvas.drawLine(ann.points[1], ann.points[0], paint);
          canvas.drawLine(ann.points[1], ann.points[2], paint);
          final v1 = ann.points[0] - ann.points[1];
          final v2 = ann.points[2] - ann.points[1];
          final sa = atan2(v1.dy, v1.dx);
          canvas.drawArc(Rect.fromCircle(center: ann.points[1], radius: 30 / zoom), sa, atan2(v2.dy, v2.dx) - sa, false, paint);
        } else if (ann.points.length == 2) {
          canvas.drawLine(ann.points[0], ann.points[1], paint);
        }
      case AnnotationType.polyline:
        if (ann.points.length >= 2) {
          final path = Path()..moveTo(ann.points.first.dx, ann.points.first.dy);
          for (int i = 1; i < ann.points.length; i++) {
            path.lineTo(ann.points[i].dx, ann.points[i].dy);
          }
          canvas.drawPath(path, paint);
        }
      case AnnotationType.line:
      case AnnotationType.dimension:
        if (ann.points.length >= 2) canvas.drawLine(ann.points.first, ann.points.last, paint);
      case AnnotationType.text:
        if (ann.points.isNotEmpty) {
          final text = ann.name ?? ann.label ?? '';
          if (text.isNotEmpty) {
            final fs = (ann.labelFontSize / zoom).clamp(8.0, 72.0);
            final tp = TextPainter(text: TextSpan(text: text, style: TextStyle(color: Color(ann.colorValue), fontSize: fs, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
            final bg = RRect.fromRectAndRadius(Rect.fromCenter(center: ann.points[0], width: tp.width + 16/zoom, height: tp.height + 10/zoom), Radius.circular(6/zoom));
            canvas.drawRRect(bg, Paint()..color = Colors.white.withValues(alpha: 0.9));
            canvas.drawRRect(bg, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5/zoom..color = Color(ann.colorValue).withValues(alpha: 0.6));
            tp.paint(canvas, Offset(ann.points[0].dx - tp.width/2, ann.points[0].dy - tp.height/2));
          }
        }
      case AnnotationType.point:
        if (ann.points.isNotEmpty) canvas.drawCircle(ann.points[0], ann.strokeWidth * 1.5, paint..style = PaintingStyle.fill);
      case AnnotationType.counter:
        break;
      case AnnotationType.note:
        _drawNote(canvas, ann);
        break;
      default:
        if (ann.points.length >= 2) canvas.drawLine(ann.points.first, ann.points.last, paint);
    }
    _drawLabel(canvas, ann);
  }

  // ── Note drawing: anchor → line → box at tip ──────────────────────────────
  void _drawNote(Canvas canvas, Annotation ann) {
    if (ann.points.isEmpty) return;

    final anchor = ann.points[0];
    final tip = ann.points.length >= 2 ? ann.points[1] : anchor;
    final noteColor = Color(ann.colorValue);

    // 1. Draw parent→this branch connector line (if child note)
    if (ann.parentId != null) {
      final parent = annotations.where((a) => a.id == ann.parentId).firstOrNull;
      if (parent != null) {
        final parentTip = parent.points.length >= 2 ? parent.points.last : parent.points[0];
        canvas.drawLine(
          parentTip, anchor,
          Paint()
            ..color = noteColor.withValues(alpha: noteColor.a * 0.5)
            ..strokeWidth = 1.5 / zoom
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 2. Draw the drag-line from anchor to tip (if they differ)
    final dist = (tip - anchor).distance;
    if (dist > 2 / zoom) {
      canvas.drawLine(
        anchor, tip,
        Paint()
          ..color = noteColor.withValues(alpha: noteColor.a * 0.8)
          ..strokeWidth = 1.5 / zoom
          ..strokeCap = StrokeCap.round,
      );
      // Small filled circle at anchor
      canvas.drawCircle(anchor, 4 / zoom, Paint()..color = noteColor..style = PaintingStyle.fill);
    }

    // 3. Draw the white note box at the TIP
    final boxW = ann.boxWidth ?? 200.0;
    final boxH = ann.boxHeight ?? 80.0;
    // Box starts at tip (top-left corner = tip)
    final boxRect = Rect.fromLTWH(tip.dx, tip.dy, boxW, boxH);
    final rrect = RRect.fromRectAndRadius(boxRect, const Radius.circular(6));

    // Shadow
    canvas.drawRRect(
      rrect.shift(const Offset(2, 2) / zoom),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.15)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 / zoom),
    );
    // Fill note box using labelBoxOpacity
    canvas.drawRRect(rrect, Paint()..color = Colors.white.withValues(alpha: ann.labelBoxOpacity)..style = PaintingStyle.fill);
    // Border — highlight if selected
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = ann.selected ? noteColor : const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (ann.selected ? 2.0 : 1.0) / zoom,
    );

    // 4. Note text / placeholder
    final text = (ann.name != null && ann.name!.isNotEmpty && ann.name != 'click to enter text')
        ? ann.name!
        : (ann.label?.isNotEmpty == true ? ann.label! : null);
    final placeholder = text == null;
    final displayText = text ?? 'click to enter text';
    final fontSize = ann.labelFontSize;
    final textColor = placeholder
        ? const Color(0xFFADB5BD)
        : const Color(0xFF2D3748);
    final tp = TextPainter(
      text: TextSpan(
        text: displayText,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: placeholder ? FontWeight.w400 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: null,
    )..layout(maxWidth: boxW - 16);
    final textOffset = Offset(
      tip.dx + 8,
      tip.dy + (boxH - tp.height) / 2,
    );
    tp.paint(canvas, textOffset);

    // 5. Resize arrow handles (only when selected)
    if (ann.selected) {
      _drawNoteResizeHandles(canvas, tip, boxW, boxH, noteColor);
    }
  }

  void _drawNoteResizeHandles(Canvas canvas, Offset tip, double boxW, double boxH, Color color) {
    final hs = 10.0 / zoom;
    final arrowPaint = Paint()..color = color..style = PaintingStyle.fill;
    final bgPaint = Paint()..color = Colors.white.withValues(alpha: 0.9)..style = PaintingStyle.fill;

    // Left resize arrow ◄
    final leftPos = Offset(tip.dx - hs * 1.5, tip.dy + boxH / 2);
    canvas.drawCircle(leftPos, hs, bgPaint);
    canvas.drawCircle(leftPos, hs, Paint()..color = color.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeWidth = 1 / zoom);
    _drawArrowHead(canvas, leftPos, pi, hs * 0.55, arrowPaint);

    // Right resize arrow ►
    final rightPos = Offset(tip.dx + boxW + hs * 1.5, tip.dy + boxH / 2);
    canvas.drawCircle(rightPos, hs, bgPaint);
    canvas.drawCircle(rightPos, hs, Paint()..color = color.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeWidth = 1 / zoom);
    _drawArrowHead(canvas, rightPos, 0, hs * 0.55, arrowPaint);

    // Top resize arrow ▲
    final topPos = Offset(tip.dx + boxW / 2, tip.dy - hs * 1.5);
    canvas.drawCircle(topPos, hs, bgPaint);
    canvas.drawCircle(topPos, hs, Paint()..color = color.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeWidth = 1 / zoom);
    _drawArrowHead(canvas, topPos, -pi / 2, hs * 0.55, arrowPaint);

    // Bottom resize arrow ▼
    final bottomPos = Offset(tip.dx + boxW / 2, tip.dy + boxH + hs * 1.5);
    canvas.drawCircle(bottomPos, hs, bgPaint);
    canvas.drawCircle(bottomPos, hs, Paint()..color = color.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeWidth = 1 / zoom);
    _drawArrowHead(canvas, bottomPos, pi / 2, hs * 0.55, arrowPaint);
  }

  void _drawArrowHead(Canvas canvas, Offset pos, double angle, double sz, Paint paint) {
    final path = Path();
    path.moveTo(pos.dx + sz * cos(angle), pos.dy + sz * sin(angle));
    path.lineTo(pos.dx + sz * cos(angle + 2.4), pos.dy + sz * sin(angle + 2.4));
    path.lineTo(pos.dx + sz * cos(angle - 2.4), pos.dy + sz * sin(angle - 2.4));
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawLabel(Canvas canvas, Annotation ann) {
    if (ann.type == AnnotationType.text) return;
    if (ann.type == AnnotationType.note) return; // note draws its own text via _drawNote

    // ── Şekle özel kenar ölçümleri — kenarlara yerleştir ──────────────────
    if (ann.type == AnnotationType.triangle && ann.points.length >= 3) {
      _drawTriangleMeasurements(canvas, ann);
    } else if (ann.type == AnnotationType.rectangle && ann.points.length >= 2) {
      _drawRectMeasurements(canvas, ann);
    } else if (ann.type == AnnotationType.circle && ann.points.length >= 2) {
      _drawCircleMeasurements(canvas, ann);
    }

    // ── Etiket (name / label) — labelPlacement konumuna ──────────────────
    final parts = <String>[];
    if (ann.name != null && ann.name!.isNotEmpty) parts.add(ann.name!);
    if (ann.label != null && ann.label!.isNotEmpty) parts.add(ann.label!);
    if (parts.isEmpty) return;

    final pos = _labelPos(ann);
    if (pos == null) return;
    _drawTextBox(canvas, ann, parts.join('\n'), pos);
  }

  /// Dikdörtgen: genişlik alt kenara, yükseklik sağ kenara
  void _drawRectMeasurements(Canvas canvas, Annotation ann) {
    if (ann.points.length < 2) return;
    final r = Rect.fromPoints(ann.points[0], ann.points[1]);
    final unit = ann.unit?.label ?? '';

    if ((ann.side1Measurement ?? 0) > 0) {
      // Genişlik: alt kenar ortası, biraz aşağıya
      final pos = Offset(r.center.dx, r.bottom + 16 / zoom);
      _drawTextBox(canvas, ann, '${ann.side1Measurement!.toStringAsFixed(1)} $unit'.trim(), pos,
          small: true);
    }
    if ((ann.side2Measurement ?? 0) > 0) {
      // Yükseklik: sağ kenar ortası, biraz sağa
      final pos = Offset(r.right + 16 / zoom, r.center.dy);
      _drawTextBox(canvas, ann, '${ann.side2Measurement!.toStringAsFixed(1)} $unit'.trim(), pos,
          small: true);
    }
  }

  /// Üçgen: kenar ölçümleri her kenarın orta noktasına, açılar köşe yakınına
  void _drawTriangleMeasurements(Canvas canvas, Annotation ann) {
    if (ann.points.length < 3) return;
    final p0 = ann.points[0];
    final p1 = ann.points[1];
    final p2 = ann.points[2];
    final unit = ann.unit?.label ?? '';
    const offset = 14.0;

    // Kenar orta noktaları — kenarın dışına doğru kaydır
    void drawSide(Offset a, Offset b, double? val, String label) {
      if ((val ?? 0) <= 0) return;
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      // Merkeze göre dışa doğru normal
      final centroid = Offset((p0.dx + p1.dx + p2.dx) / 3, (p0.dy + p1.dy + p2.dy) / 3);
      final dir = mid - centroid;
      final len = dir.distance;
      final norm = len > 0 ? dir / len : const Offset(0, -1);
      final pos = mid + norm * (offset / zoom);
      _drawTextBox(canvas, ann, '${val!.toStringAsFixed(1)} $unit'.trim(), pos, small: true);
    }

    drawSide(p0, p1, ann.side1Measurement, 'K1');
    drawSide(p1, p2, ann.side2Measurement, 'K2');
    drawSide(p2, p0, ann.side3Measurement, 'K3');

    // Açılar köşe yakınına
    void drawAngle(Offset vertex, double? val) {
      if ((val ?? 0) <= 0) return;
      final centroid = Offset((p0.dx + p1.dx + p2.dx) / 3, (p0.dy + p1.dy + p2.dy) / 3);
      final dir = vertex - centroid;
      final len = dir.distance;
      final norm = len > 0 ? dir / len : const Offset(0, -1);
      final pos = vertex + norm * (18 / zoom);
      _drawTextBox(canvas, ann, '${val!.toStringAsFixed(1)}°', pos, small: true);
    }

    drawAngle(p0, ann.angle1Measurement);
    drawAngle(p1, ann.angle2Measurement);
    drawAngle(p2, ann.angle3Measurement);
  }

  /// Daire: yarıçap/çap/çevre/alan
  void _drawCircleMeasurements(Canvas canvas, Annotation ann) {
    if (ann.points.length < 2) return;
    final c = ann.points[0];
    final r = (ann.points[1] - c).distance;
    final unit = ann.unit?.label ?? '';

    if (ann.showRadius && (ann.radiusMeasurement ?? 0) > 0) {
      // Yarıçap: merkez-sağ üstü çizgisi ortası
      final midR = Offset(c.dx + r / 2, c.dy - 12 / zoom);
      _drawTextBox(canvas, ann, 'r=${ann.radiusMeasurement!.toStringAsFixed(1)} $unit'.trim(), midR, small: true);
      canvas.drawLine(c, Offset(c.dx + r, c.dy),
          Paint()..color = Color(ann.colorValue).withValues(alpha: 0.5)..strokeWidth = ann.strokeWidth * 0.6..style = PaintingStyle.stroke);
    }
    if (ann.showCircumference) {
      final circ = 2 * pi * r;
      _drawTextBox(canvas, ann, 'Ç=${circ.toStringAsFixed(1)} $unit'.trim(),
          Offset(c.dx, c.dy + r + 20 / zoom), small: true);
    }
    if (ann.showArea) {
      final area = pi * r * r;
      _drawTextBox(canvas, ann, 'A=${area.toStringAsFixed(1)} $unit²'.trim(),
          Offset(c.dx, c.dy + r + 36 / zoom), small: true);
    }
  }

  /// Ortak metin kutusu çizici
  void _drawTextBox(Canvas canvas, Annotation ann, String text, Offset pos, {bool small = false}) {
    if (text.isEmpty) return;
    final fontSize = small
        ? (ann.labelFontSize * 0.85 / zoom).clamp(7.0, 14.0)
        : (ann.labelFontSize / zoom).clamp(8.0, 24.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: ann.labelColor != null ? Color(ann.labelColor!) : Color(ann.colorValue),
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final pad = ann.labelBoxPadding / zoom;
    final box = Rect.fromCenter(center: pos, width: tp.width + pad * 2, height: tp.height + pad * 2);
    if (ann.labelBoxOpacity > 0) {
      final bg = ann.labelBoxColor != null
          ? Color(ann.labelBoxColor!).withValues(alpha: ann.labelBoxOpacity)
          : Colors.white.withValues(alpha: ann.labelBoxOpacity);
      canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(4 / zoom)), Paint()..color = bg);
    }
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  Offset? _labelPos(Annotation ann) {
    if (ann.points.isEmpty) return null;
    
    // Şekil merkezi/referans noktası
    Offset center;
    double halfW = 0, halfH = 0;
    switch (ann.type) {
      case AnnotationType.triangle:
        if (ann.points.length < 3) return null;
        center = Offset(
          (ann.points[0].dx + ann.points[1].dx + ann.points[2].dx) / 3,
          (ann.points[0].dy + ann.points[1].dy + ann.points[2].dy) / 3,
        );
        // bounding box half size for offset
        final xs = ann.points.map((p) => p.dx).toList();
        final ys = ann.points.map((p) => p.dy).toList();
        halfW = (xs.reduce((a,b)=>a>b?a:b) - xs.reduce((a,b)=>a<b?a:b)) / 2;
        halfH = (ys.reduce((a,b)=>a>b?a:b) - ys.reduce((a,b)=>a<b?a:b)) / 2;
      case AnnotationType.rectangle:
        if (ann.points.length < 2) return null;
        final r = Rect.fromPoints(ann.points[0], ann.points[1]);
        center = r.center; halfW = r.width / 2; halfH = r.height / 2;
      case AnnotationType.circle:
        if (ann.points.length < 2) return null;
        center = ann.points[0];
        final rad = (ann.points[1] - center).distance;
        halfW = rad; halfH = rad;
      default:
        if (ann.points.length >= 2) {
          center = Offset(
            (ann.points.first.dx + ann.points.last.dx) / 2,
            (ann.points.first.dy + ann.points.last.dy) / 2,
          );
          halfW = (ann.points.last - ann.points.first).distance / 2;
          halfH = 10 / zoom;
        } else {
          center = ann.points[0];
        }
    }

    const gap = 20.0;
    final g = gap / zoom;
    switch (ann.labelPlacement) {
      case LabelPlacement.center: return center;
      case LabelPlacement.above:  return Offset(center.dx, center.dy - halfH - g);
      case LabelPlacement.below:  return Offset(center.dx, center.dy + halfH + g);
      case LabelPlacement.left:   return Offset(center.dx - halfW - g, center.dy);
      case LabelPlacement.right:  return Offset(center.dx + halfW + g, center.dy);
      case LabelPlacement.start:  return ann.points.isNotEmpty ? Offset(ann.points.first.dx, ann.points.first.dy - g) : center;
      case LabelPlacement.end:    return ann.points.isNotEmpty ? Offset(ann.points.last.dx, ann.points.last.dy - g) : center;
    }
  }

  void _drawTriangle(Canvas canvas, Annotation ann, Paint p) {
    if (ann.points.length < 3) return;
    final path = Path()..moveTo(ann.points[0].dx,ann.points[0].dy)..lineTo(ann.points[1].dx,ann.points[1].dy)..lineTo(ann.points[2].dx,ann.points[2].dy)..close();
    if (ann.selected) canvas.drawPath(path, Paint()..color=Color(ann.colorValue).withValues(alpha:0.15)..style=PaintingStyle.fill);
    canvas.drawPath(path, p);
  }

  void _drawRectangle(Canvas canvas, Annotation ann, Paint p) {
    if (ann.points.length < 2) return;
    final r = Rect.fromPoints(ann.points[0], ann.points[1]);
    if (ann.selected) canvas.drawRect(r, Paint()..color=Color(ann.colorValue).withValues(alpha:0.15)..style=PaintingStyle.fill);
    canvas.drawRect(r, p);
  }

  void _drawCircle(Canvas canvas, Annotation ann, Paint p) {
    if (ann.points.length < 2) return;
    final c = ann.points[0]; final r = (ann.points[1]-c).distance;
    if (ann.selected) canvas.drawCircle(c, r, Paint()..color=Color(ann.colorValue).withValues(alpha:0.15)..style=PaintingStyle.fill);
    canvas.drawCircle(c, r, p);
  }

  void _drawArrow(Canvas canvas, Annotation ann, Paint p) {
    if (ann.points.length < 2) return;
    final baseSize = (p.strokeWidth * 3.5).clamp(8.0, 20.0);
    final sz = (baseSize / zoom).clamp(5.0, baseSize);

    // Shorten the line at each end by the arrowhead depth so body doesn't poke through
    var start = ann.points[0];
    var end   = ann.points[1];
    final lineLen = (end - start).distance;
    if (lineLen > 0.001) {
      final dir = (end - start) / lineLen; // unit vector start→end
      final startSetback = _arrowSetback(ann.arrowStartStyle, sz);
      final endSetback   = _arrowSetback(ann.arrowEndStyle,   sz);
      final totalSetback = startSetback + endSetback;
      if (totalSetback < lineLen) {
        start = start + dir * startSetback;
        end   = end   - dir * endSetback;
      }
    }

    // Draw the body with butt caps so it stops exactly at the setback point
    canvas.drawLine(start, end, p..strokeCap = StrokeCap.butt);
    _drawEndpoint(canvas, ann.points[0], ann.points[1], ann.arrowStartStyle, p, sz);
    _drawEndpoint(canvas, ann.points[1], ann.points[0], ann.arrowEndStyle,   p, sz);
  }

  /// How far back from the tip the line body should stop for each style
  double _arrowSetback(ArrowEndStyle style, double sz) {
    switch (style) {
      case ArrowEndStyle.arrow:       return sz * 1.2; // triangle depth
      case ArrowEndStyle.line:        return 0;
      case ArrowEndStyle.circle:      return sz / 2;
      case ArrowEndStyle.filledCircle:return sz / 2;
      case ArrowEndStyle.none:        return 0;
    }
  }

  void _drawEndpoint(Canvas canvas, Offset pos, Offset dir, ArrowEndStyle style, Paint p, [double? precomputedSz]) {
    final baseSize = (p.strokeWidth * 3.5).clamp(8.0, 20.0);
    final sz = precomputedSz ?? (baseSize / zoom).clamp(5.0, baseSize);
    // ang points from tip (pos) back toward the line body (dir)
    final ang = (dir - pos).direction;
    final semiColor = p.color.withValues(alpha: 0.85);
    switch (style) {
      case ArrowEndStyle.arrow:
        // Triangle: tip at pos, base going back along the line
        final p1 = Offset(pos.dx + sz*1.4*cos(ang - pi/7), pos.dy + sz*1.4*sin(ang - pi/7));
        final p2 = Offset(pos.dx + sz*1.4*cos(ang + pi/7), pos.dy + sz*1.4*sin(ang + pi/7));
        canvas.drawPath(
          Path()..moveTo(pos.dx,pos.dy)..lineTo(p1.dx,p1.dy)..lineTo(p2.dx,p2.dy)..close(),
          Paint()..color = semiColor..style = PaintingStyle.fill,
        );
      case ArrowEndStyle.line:
        final pp = ang + pi/2;
        canvas.drawLine(
          Offset(pos.dx+sz*cos(pp), pos.dy+sz*sin(pp)),
          Offset(pos.dx-sz*cos(pp), pos.dy-sz*sin(pp)),
          Paint()..color=semiColor..strokeWidth=p.strokeWidth..strokeCap=StrokeCap.round,
        );
      case ArrowEndStyle.circle:
        canvas.drawCircle(pos, sz/2, Paint()..color=semiColor..style=PaintingStyle.stroke..strokeWidth=p.strokeWidth);
      case ArrowEndStyle.filledCircle:
        canvas.drawCircle(pos, sz/2, Paint()..color=semiColor..style=PaintingStyle.fill);
      case ArrowEndStyle.none: break;
    }
  }

  void _drawDashed(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dw = 8.0; const ds = 5.0;
    final dist = (p2-p1).distance; if (dist == 0) return;
    final ux = (p2.dx-p1.dx)/dist; final uy = (p2.dy-p1.dy)/dist;
    double cur = 0;
    while (cur < dist) {
      final sx = p1.dx+ux*cur; final sy = p1.dy+uy*cur; cur += dw;
      canvas.drawLine(Offset(sx,sy), Offset(p1.dx+ux*cur.clamp(0,dist), p1.dy+uy*cur.clamp(0,dist)), paint);
      cur += ds;
    }
  }

  // ─── HANDLE DRAWING ──────────────────────────────────────────────────────

  void _drawHandles(Canvas canvas, Annotation ann) {
    if (!ann.selected || !ann.showHandles) return;
    final hs = 12.0 / zoom; // Smaller handles for better precision on small drawings
    final color = Color(ann.colorValue);

    Offset center;
    List<Offset> pts = [];
    List<String> labels = [];

    switch (ann.type) {
      case AnnotationType.triangle:
        if (ann.points.length < 3) return;
        pts = ann.points.sublist(0,3); labels = ['1','2','3'];
        center = Offset((ann.points[0].dx+ann.points[1].dx+ann.points[2].dx)/3, (ann.points[0].dy+ann.points[1].dy+ann.points[2].dy)/3);
      case AnnotationType.rectangle:
        if (ann.points.length < 2) return;
        final r = Rect.fromPoints(ann.points[0], ann.points[1]);
        pts = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft]; labels = ['1','2','3','4'];
        center = r.center;
      case AnnotationType.circle:
        if (ann.points.length < 2) return;
        final c = ann.points[0]; final r = (ann.points[1]-c).distance;
        pts = [Offset(c.dx,c.dy-r), Offset(c.dx+r,c.dy), Offset(c.dx,c.dy+r), Offset(c.dx-r,c.dy)]; labels = ['1','2','3','4'];
        center = c;
      case AnnotationType.angle:
        if (ann.points.length < 3) return;
        pts = ann.points.sublist(0,3); labels = ['1','2','3'];
        center = ann.points[1]; // vertex is center for angle
      default:
        if (ann.points.length < 2) return;
        pts = [ann.points[0], ann.points[1]]; labels = ['1','2'];
        center = Offset((ann.points[0].dx+ann.points[1].dx)/2, (ann.points[0].dy+ann.points[1].dy)/2);
    }

    // 1. Rotation handle (single handle at top, largest hit area, drawn first = behind)
    _drawRotationHandle(canvas, ann, center, hs);

    // 2. Numbered point handles with spinning gear ring
    for (int i = 0; i < pts.length; i++) {
      _drawPointHandle(canvas, pts[i], hs, labels[i], color, i == 1 ? gearAngle + pi : gearAngle);
    }

    // 3. Center gear handle
    _drawCenterGear(canvas, center, hs * 1.3, color);

    // 4. Live degree badge during rotation
    if (rotatingAnnotationId == ann.id && liveRotationAngle != null) {
      _drawDegreeBadge(canvas, center, liveRotationAngle!, hs);
    }
  }

  /// Numbered handle with a semi-transparent spinning gear ring around it
  void _drawPointHandle(Canvas canvas, Offset pos, double hs, String label, Color color, double spin) {
    // Shadow (subtle)
    canvas.drawCircle(pos, hs + 2/zoom, Paint()..color = Colors.black.withValues(alpha:0.15)..maskFilter = MaskFilter.blur(BlurStyle.normal, 3/zoom));
    // Gear ring (semi-transparent, rotated)
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(spin);
    _drawGearPath(canvas, hs * 1.5, hs * 1.0, 8, color.withValues(alpha: 0.25));
    canvas.restore();
    // Main circle (semi-transparent)
    canvas.drawCircle(pos, hs, Paint()..color = color.withValues(alpha: 0.6));
    canvas.drawCircle(pos, hs, Paint()..color = Colors.white.withValues(alpha:0.7)..style = PaintingStyle.stroke..strokeWidth = 1.5/zoom);
    // Label
    final tp = TextPainter(text: TextSpan(text: label, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: hs * 1.1, fontWeight: FontWeight.bold)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width/2, pos.dy - tp.height/2));
  }

  /// Center handle: a full gear icon that spins
  void _drawCenterGear(Canvas canvas, Offset pos, double hs, Color color) {
    // Outer glow (subtle, semi-transparent)
    canvas.drawCircle(pos, hs + 3/zoom, Paint()..color = color.withValues(alpha:0.12));
    // Spinning gear (semi-transparent)
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(gearAngle);
    _drawGearPath(canvas, hs, hs * 0.62, 8, color.withValues(alpha: 0.55));
    // Inner circle cutout (semi-transparent white)
    canvas.drawCircle(Offset.zero, hs * 0.4, Paint()..color = Colors.white.withValues(alpha: 0.7));
    // Inner dot
    canvas.drawCircle(Offset.zero, hs * 0.18, Paint()..color = color.withValues(alpha: 0.7));
    canvas.restore();
    // White border
    canvas.drawCircle(pos, hs * 0.42, Paint()..color = Colors.white.withValues(alpha:0.6)..style = PaintingStyle.stroke..strokeWidth = 1.5/zoom);
  }

  /// Draws a gear shape (teeth + body) centered at origin
  void _drawGearPath(Canvas canvas, double outerR, double innerR, int teeth, Color color) {
    final path = Path();
    final step = (2 * pi) / teeth;
    final halfTooth = step * 0.3;
    for (int i = 0; i < teeth; i++) {
      final a = i * step;
      // Valley point (inner)
      path.moveTo(innerR * cos(a - halfTooth), innerR * sin(a - halfTooth));
      // Rise to outer
      path.lineTo(outerR * cos(a - halfTooth * 0.4), outerR * sin(a - halfTooth * 0.4));
      // Tooth top
      path.lineTo(outerR * cos(a + halfTooth * 0.4), outerR * sin(a + halfTooth * 0.4));
      // Drop to inner
      path.lineTo(innerR * cos(a + halfTooth), innerR * sin(a + halfTooth));
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.fill);
    // Inner body circle
    canvas.drawCircle(Offset.zero, innerR * 0.9, Paint()..color = color..style = PaintingStyle.fill);
  }

  /// Single rotation arrow handle at top with large hit zone
  void _drawRotationHandle(Canvas canvas, Annotation ann, Offset center, double hs) {
    double maxDist = hs * 2;
    for (final p in ann.points) {
      final d = (p - center).distance;
      if (d > maxDist) maxDist = d;
    }
    // Increased orbit so rotation handle is well clear of point handles
    final orbitR = max(maxDist + 100 / zoom, 120 / zoom);
    // Single handle at top
    final angle = -(pi / 2);
    final hPos = Offset(center.dx + orbitR * cos(angle), center.dy + orbitR * sin(angle));
    _drawRotationArrow(canvas, hPos, angle, hs * 1.2, Color(ann.colorValue)); // Slightly larger
  }

  void _drawRotationArrow(Canvas canvas, Offset pos, double baseAngle, double sz, Color color) {
    // Background circle
    canvas.drawCircle(pos, sz, Paint()..color = Colors.white.withValues(alpha:0.95));
    canvas.drawCircle(pos, sz, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2/zoom);
    // Shadow
    canvas.drawCircle(pos, sz + 1.5/zoom, Paint()..color = Colors.black.withValues(alpha:0.18)..maskFilter = MaskFilter.blur(BlurStyle.normal, 4/zoom));

    final arcR = sz * 0.58;
    // Arrowhead size
    final ts = sz * 0.32;
    // The arc sweep — leave a small gap at the end so the arc body doesn't
    // overshoot the arrowhead triangle.
    const sweep = pi * 1.35;
    final arcStart = baseAngle + pi * 0.25;
    // Arc ends here (in angle)
    final arcEnd = arcStart + sweep;

    // Draw arc (body only — stops before the tip)
    canvas.drawArc(
      Rect.fromCircle(center: pos, radius: arcR),
      arcStart,
      sweep,
      false,
      Paint()
        ..color = color
        ..strokeWidth = 2.2 / zoom
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Arrowhead placed exactly at the arc end point
    final tipX = pos.dx + arcR * cos(arcEnd);
    final tipY = pos.dy + arcR * sin(arcEnd);
    // Direction tangent to the arc at arcEnd (perpendicular to radius, in sweep direction)
    final tipDir = arcEnd + pi / 2;
    final ap1 = Offset(tipX - ts * cos(tipDir - pi / 5), tipY - ts * sin(tipDir - pi / 5));
    final ap2 = Offset(tipX - ts * cos(tipDir + pi / 5), tipY - ts * sin(tipDir + pi / 5));
    canvas.drawPath(
      Path()..moveTo(tipX, tipY)..lineTo(ap1.dx, ap1.dy)..lineTo(ap2.dx, ap2.dy)..close(),
      Paint()..color = color..style = PaintingStyle.fill,
    );
  }

  void _drawDegreeBadge(Canvas canvas, Offset center, double angle, double hs) {
    final text = '${(angle * 180 / pi).toStringAsFixed(1)}°';
    final badgePos = Offset(center.dx, center.dy - hs * 5.5);
    final tp = TextPainter(text: TextSpan(text: text, style: TextStyle(color: Colors.white, fontSize: 12/zoom, fontWeight: FontWeight.bold)), textDirection: TextDirection.ltr)..layout();
    final pad = 5.0/zoom;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: badgePos, width: tp.width + pad*2, height: tp.height + pad*2), Radius.circular(4/zoom)), Paint()..color = const Color(0xCC1E293B));
    tp.paint(canvas, Offset(badgePos.dx - tp.width/2, badgePos.dy - tp.height/2));
  }

  @override
  bool shouldRepaint(covariant InteractivePainter old) =>
    old.annotations != annotations || old.inProgress != inProgress ||
    old.pan != pan || old.zoom != zoom || old.imageBounds != imageBounds ||
    old.liveRotationAngle != liveRotationAngle ||
    old.rotatingAnnotationId != rotatingAnnotationId ||
    old.gearAngle != gearAngle ||
    old.currentPageIndex != currentPageIndex;

  // ─── HIT TESTING ──────────────────────────────────────────────────────────

  static String? getTappedHandle(Offset tapScreen, Annotation ann, double zoom, Offset pan, Rect? imageBounds) {
    if (ann.points.isEmpty) return null;
    if (!ann.selected || !ann.showHandles) return null;

    // Helper to map annotation space point to screen space point
    Offset annToScreen(Offset p) {
      if (imageBounds == null) {
        return p * zoom + pan;
      }
      final normalizedX = p.dx / 1000;
      final normalizedY = p.dy / 1000;
      final imageX = imageBounds.left + normalizedX * imageBounds.width;
      final imageY = imageBounds.top + normalizedY * imageBounds.height;
      return Offset(imageX, imageY) * zoom + pan;
    }

    const trScreen = 24.0; // 24.0 screen pixels radius

    Offset center;
    Offset centerScreen;
    List<Offset> ptsScreen;

    switch (ann.type) {
      case AnnotationType.triangle:
        if (ann.points.length < 3) return null;
        final pts = ann.points.sublist(0, 3);
        ptsScreen = pts.map((p) => annToScreen(p)).toList();
        center = Offset(
          (pts[0].dx + pts[1].dx + pts[2].dx) / 3,
          (pts[0].dy + pts[1].dy + pts[2].dy) / 3,
        );
        centerScreen = annToScreen(center);
      case AnnotationType.rectangle:
        if (ann.points.length < 2) return null;
        final r = Rect.fromPoints(ann.points[0], ann.points[1]);
        final pts = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft];
        ptsScreen = pts.map((p) => annToScreen(p)).toList();
        center = r.center;
        centerScreen = annToScreen(center);
      case AnnotationType.circle:
        if (ann.points.length < 2) return null;
        final c = ann.points[0];
        final r = (ann.points[1] - c).distance;
        final pts = [
          Offset(c.dx, c.dy - r),
          Offset(c.dx + r, c.dy),
          Offset(c.dx, c.dy + r),
          Offset(c.dx - r, c.dy),
        ];
        ptsScreen = pts.map((p) => annToScreen(p)).toList();
        center = c;
        centerScreen = annToScreen(center);
      case AnnotationType.angle:
        if (ann.points.length < 3) return null;
        final pts = ann.points.sublist(0, 3);
        ptsScreen = pts.map((p) => annToScreen(p)).toList();
        center = ann.points[1];
        centerScreen = annToScreen(center);
      default:
        if (ann.points.length < 2) return null;
        final pts = [ann.points[0], ann.points[1]];
        ptsScreen = pts.map((p) => annToScreen(p)).toList();
        center = Offset(
          (pts[0].dx + pts[1].dx) / 2,
          (pts[0].dy + pts[1].dy) / 2,
        );
        centerScreen = annToScreen(center);
    }

    // ── 0. Note resize handles ─────────────────────────────────────────────
    if (ann.type == AnnotationType.note && ann.points.length >= 2) {
      final tipScreen = annToScreen(ann.points[1]);
      final boxW = (ann.boxWidth ?? 200.0) * zoom;
      final boxH = (ann.boxHeight ?? 80.0) * zoom;

      final leftPos = Offset(tipScreen.dx - 15.0, tipScreen.dy + boxH / 2);
      if ((tapScreen - leftPos).distance < 20.0) return 'note_resize_left';
      final rightPos = Offset(tipScreen.dx + boxW + 15.0, tipScreen.dy + boxH / 2);
      if ((tapScreen - rightPos).distance < 20.0) return 'note_resize_right';
      final topPos = Offset(tipScreen.dx + boxW / 2, tipScreen.dy - 15.0);
      if ((tapScreen - topPos).distance < 20.0) return 'note_resize_top';
      final bottomPos = Offset(tipScreen.dx + boxW / 2, tipScreen.dy + boxH + 15.0);
      if ((tapScreen - bottomPos).distance < 20.0) return 'note_resize_bottom';
    }

    // ── 1. Point handles (checked FIRST — highest priority) ──────────────
    for (int i = 0; i < ptsScreen.length; i++) {
      if ((tapScreen - ptsScreen[i]).distance < trScreen) return 'point_$i';
    }

    // ── 2. Center gear handle ─────────────────────────────────────────────
    final centerTrScreen = trScreen * 1.8;
    if ((tapScreen - centerScreen).distance < centerTrScreen) return 'center';

    // ── 3. Rotation handle (single handle at top) ────────────────────────
    double maxDist = 0;
    for (final p in ann.points) {
      final d = (p - center).distance;
      if (d > maxDist) maxDist = d;
    }
    final orbitRScreen = max(maxDist * zoom + 100.0, 120.0);
    const angle = -(pi / 2);
    final hPosScreen = Offset(
      centerScreen.dx + orbitRScreen * cos(angle),
      centerScreen.dy + orbitRScreen * sin(angle),
    );
    if ((tapScreen - hPosScreen).distance < 32.0) return 'rotate_$angle';

    return null;
  }
}
