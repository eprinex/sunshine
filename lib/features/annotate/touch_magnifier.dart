import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// A magnifying glass widget that follows touch position and shows magnified content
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
    this.size = 120,
  });

  @override
  Widget build(BuildContext context) {
    // Position magnifier above the touch point to avoid finger obstruction
    final magnifierOffset = Offset(
      touchPosition.dx,
      touchPosition.dy - size - 20, // 20px above the touch point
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
            border: Border.all(
              color: const Color(0xFFF59E0B),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 12,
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

  _MagnifierPainter({
    required this.image,
    required this.touchPosition,
    required this.pan,
    required this.zoom,
    this.imageBounds,
    this.imageSize,
    required this.magnification,
    required this.canvasSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // White background
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2,
      Paint()..color = Colors.white,
    );

    if (image == null || imageBounds == null || imageSize == null) return;

    canvas.save();
    
    // Center the content in magnifier
    canvas.translate(size.width / 2, size.height / 2);
    
    // Step 1: Transform touch position from screen space to transformed image space
    // (after zoom/pan have been applied)
    final transformedX = (touchPosition.dx - pan.dx) / zoom;
    final transformedY = (touchPosition.dy - pan.dy) / zoom;
    
    // Step 2: Check if touch is within image bounds
    if (!imageBounds!.contains(Offset(transformedX, transformedY))) {
      canvas.restore();
      return;
    }
    
    // Step 3: Convert from transformed image space to normalized coordinates (0-1)
    final normalizedX = (transformedX - imageBounds!.left) / imageBounds!.width;
    final normalizedY = (transformedY - imageBounds!.top) / imageBounds!.height;
    
    // Step 4: Convert from normalized to actual image pixel coordinates
    final imagePixelX = normalizedX * image!.width;
    final imagePixelY = normalizedY * image!.height;
    
    // Step 5: Calculate the source rectangle from the image
    // This is the area we want to magnify
    final magnifierRadiusInPixels = (size.width / 2) / magnification;
    final srcRect = Rect.fromCenter(
      center: Offset(imagePixelX, imagePixelY),
      width: magnifierRadiusInPixels * 2,
      height: magnifierRadiusInPixels * 2,
    );
    
    // Step 6: Destination rectangle is the full magnifier circle area
    final destRect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width,
      height: size.height,
    );
    
    // Step 7: Draw the magnified portion of the image
    canvas.drawImageRect(
      image!,
      srcRect,
      destRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    
    canvas.restore();
    
    // Draw crosshair at center
    final center = Offset(size.width / 2, size.height / 2);
    final crosshairPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    
    // Horizontal line
    canvas.drawLine(
      Offset(center.dx - 8, center.dy),
      Offset(center.dx + 8, center.dy),
      crosshairPaint,
    );
    
    // Vertical line
    canvas.drawLine(
      Offset(center.dx, center.dy - 8),
      Offset(center.dx, center.dy + 8),
      crosshairPaint,
    );
    
    // Center dot
    canvas.drawCircle(
      center,
      2,
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _MagnifierPainter oldDelegate) {
    return oldDelegate.touchPosition != touchPosition ||
        oldDelegate.pan != pan ||
        oldDelegate.zoom != zoom ||
        oldDelegate.image != image ||
        oldDelegate.imageBounds != imageBounds ||
        oldDelegate.imageSize != imageSize;
  }
}
