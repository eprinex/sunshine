import 'package:flutter/material.dart';

class GridBackground extends CustomPainter {
  final double step;
  final bool isDark;
  final double boldEvery;

  const GridBackground({
    this.step = 30,
    this.boldEvery = 5,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Arka plan
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F9FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // İnce grid çizgisi
    final Color thinColor = isDark
        ? const Color(0xFF2D2D4A)
        : const Color(0xFFCDD5F0);
    // Kalın (5'er) grid çizgisi
    final Color boldColor = isDark
        ? const Color(0xFF3D3D6A)
        : const Color(0xFFADB8E0);

    final thinPaint = Paint()
      ..color = thinColor
      ..strokeWidth = 0.8;

    final boldPaint = Paint()
      ..color = boldColor
      ..strokeWidth = 1.5;

    for (double x = 0; x <= size.width; x += step) {
      final isBold = ((x / step).round() % boldEvery.round()) == 0;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        isBold ? boldPaint : thinPaint,
      );
    }

    for (double y = 0; y <= size.height; y += step) {
      final isBold = ((y / step).round() % boldEvery.round()) == 0;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isBold ? boldPaint : thinPaint,
      );
    }

    // Origin cross (0,0 işareti)
    final originPaint = Paint()
      ..color = isDark ? const Color(0xFF6C63FF) : const Color(0xFF4A47A3)
      ..strokeWidth = 2.0;
    canvas.drawLine(const Offset(0, 0), Offset(size.width, 0), originPaint);
    canvas.drawLine(const Offset(0, 0), Offset(0, size.height), originPaint);
  }

  @override
  bool shouldRepaint(covariant GridBackground oldDelegate) {
    return oldDelegate.step != step ||
        oldDelegate.isDark != isDark ||
        oldDelegate.boldEvery != boldEvery;
  }
}
