import 'package:flutter/material.dart';

/// Main drawing canvas grid (now 5× larger virtual space)
class GridBackground extends CustomPainter {
  final double step;
  final bool isDark;
  final double boldEvery;
  final Offset pan;
  final double zoom;

  const GridBackground({
    this.step = 30,
    this.boldEvery = 5,
    this.isDark = false,
    this.pan = Offset.zero,
    this.zoom = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F9FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final thinColor = isDark ? const Color(0xFF2D2D4A) : const Color(0xFFCDD5F0);
    final boldColor = isDark ? const Color(0xFF3D3D6A) : const Color(0xFFADB8E0);

    final thinPaint = Paint()..color = thinColor..strokeWidth = 0.8;
    final boldPaint = Paint()..color = boldColor..strokeWidth = 1.5;

    // Apply pan/zoom so the grid scrolls with the canvas
    final scaledStep = step * zoom;
    // offset of the first line (in screen space)
    final startX = pan.dx % scaledStep;
    final startY = pan.dy % scaledStep;

    // How many steps from world origin to the current start line
    int xIdx = -(pan.dx / scaledStep).floor();
    double x = startX;
    while (x <= size.width) {
      final isBold = (xIdx % boldEvery.round()) == 0;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), isBold ? boldPaint : thinPaint);
      x += scaledStep;
      xIdx++;
    }

    int yIdx = -(pan.dy / scaledStep).floor();
    double y = startY;
    while (y <= size.height) {
      final isBold = (yIdx % boldEvery.round()) == 0;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), isBold ? boldPaint : thinPaint);
      y += scaledStep;
      yIdx++;
    }
  }

  @override
  bool shouldRepaint(covariant GridBackground old) =>
    old.step != step || old.isDark != isDark || old.boldEvery != boldEvery ||
    old.pan != pan || old.zoom != zoom;
}

/// Sabit takım sayfası (ör. 1000×1000 dünya koordinatı); tüm telefonlarda aynı ızgara hizası.
class TeamSheetGridPainter extends CustomPainter {
  final double sheetW;
  final double sheetH;
  final double step;
  final bool isDark;
  final double boldEvery;

  TeamSheetGridPainter({
    required this.sheetW,
    required this.sheetH,
    this.step = 32,
    this.isDark = false,
    this.boldEvery = 5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF152042) : const Color(0xFFE8EEFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, sheetW, sheetH), bgPaint);

    final thinColor =
        isDark ? const Color(0xFF2D3F6E) : const Color(0xFFB8C5E8);
    final boldColor =
        isDark ? const Color(0xFF4A5FA8) : const Color(0xFF8B9BD4);
    final thinPaint = Paint()
      ..color = thinColor
      ..strokeWidth = 0.8;
    final boldPaint = Paint()
      ..color = boldColor
      ..strokeWidth = 1.4;

    var xIdx = 0;
    for (double x = 0; x <= sheetW + 0.001; x += step) {
      final isBold = (xIdx % boldEvery.round()) == 0;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, sheetH),
        isBold ? boldPaint : thinPaint,
      );
      xIdx++;
    }
    var yIdx = 0;
    for (double y = 0; y <= sheetH + 0.001; y += step) {
      final isBold = (yIdx % boldEvery.round()) == 0;
      canvas.drawLine(
        Offset(0, y),
        Offset(sheetW, y),
        isBold ? boldPaint : thinPaint,
      );
      yIdx++;
    }

    final border = Paint()
      ..color = (isDark ? Colors.white : Colors.black)
          .withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRect(Rect.fromLTWH(0, 0, sheetW, sheetH), border);
  }

  @override
  bool shouldRepaint(covariant TeamSheetGridPainter old) =>
      old.sheetW != sheetW ||
      old.sheetH != sheetH ||
      old.step != step ||
      old.isDark != isDark ||
      old.boldEvery != boldEvery;
}

/// Overlay grid placed on top of an image in image-type projects.
/// Semi-transparent so the image underneath remains clearly visible.
class OverlayGrid extends CustomPainter {
  final Rect imageBounds;
  final double step; // grid step in logical pixels (within the image)
  final Offset pan;
  final double zoom;

  const OverlayGrid({
    required this.imageBounds,
    this.step = 40,
    this.pan = Offset.zero,
    this.zoom = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Clip to the image area so lines don't spill outside
    canvas.clipRect(imageBounds);

    final thinPaint = Paint()
      ..color = Colors.indigo.withValues(alpha: 0.12)
      ..strokeWidth = 0.7;
    final boldPaint = Paint()
      ..color = Colors.indigo.withValues(alpha: 0.22)
      ..strokeWidth = 1.2;

    final scaledStep = step * zoom;
    final startX = imageBounds.left + (pan.dx % scaledStep);
    final startY = imageBounds.top  + (pan.dy % scaledStep);

    int xIdx = 0;
    double x = startX;
    while (x <= imageBounds.right) {
      final isBold = xIdx % 5 == 0;
      canvas.drawLine(Offset(x, imageBounds.top), Offset(x, imageBounds.bottom), isBold ? boldPaint : thinPaint);
      x += scaledStep;
      xIdx++;
    }

    int yIdx = 0;
    double y = startY;
    while (y <= imageBounds.bottom) {
      final isBold = yIdx % 5 == 0;
      canvas.drawLine(Offset(imageBounds.left, y), Offset(imageBounds.right, y), isBold ? boldPaint : thinPaint);
      y += scaledStep;
      yIdx++;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant OverlayGrid old) =>
    old.imageBounds != imageBounds || old.step != step ||
    old.pan != pan || old.zoom != zoom;
}
