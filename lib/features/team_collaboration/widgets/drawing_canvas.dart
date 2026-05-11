import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_element.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/design_engine_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/user_activity_controller.dart';

/// Ana çizim canvas widget'ı
class DrawingCanvas extends ConsumerStatefulWidget {
  final String drawingId;
  final Size canvasSize;
  final Color backgroundColor;

  const DrawingCanvas({
    super.key,
    required this.drawingId,
    this.canvasSize = const Size(2000, 2000),
    this.backgroundColor = Colors.white,
  });

  @override
  ConsumerState<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends ConsumerState<DrawingCanvas> {
  final GlobalKey _canvasKey = GlobalKey();
  final Uuid _uuid = const Uuid();
  
  // Gesture state
  Offset? _panStart;
  Offset? _currentPanDelta = Offset.zero;
  double _currentScale = 1.0;
  Offset? _currentDrawStart;
  DrawingElement? _currentDrawingElement;
  
  @override
  void initState() {
    super.initState();
    // Canvas yüklendiğinde çizimi yükle
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(designEngineControllerProvider.notifier).loadDrawing(widget.drawingId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final designState = ref.watch(designEngineControllerProvider);
    final userActivityController = ref.read(userActivityControllerProvider.notifier);

    if (designState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (designState.error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              designState.error!,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                ref.read(designEngineControllerProvider.notifier).clearError();
                ref.read(designEngineControllerProvider.notifier).loadDrawing(widget.drawingId);
              },
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        // Ana canvas
        Positioned.fill(
          child: GestureDetector(
            key: _canvasKey,
            onTapDown: _handleTapDown,
            // onScale, pan'i de kapsar — onPan* ile birlikte kullanılamaz
            onScaleStart: _handleScaleStart,
            onScaleUpdate: _handleScaleUpdate,
            onScaleEnd: _handleScaleEnd,
            child: CustomPaint(
              size: widget.canvasSize,
              painter: DrawingCanvasPainter(
                elements: designState.visibleElements,
                selectedElements: designState.selectedElements,
                cameraSettings: designState.cameraSettings,
                backgroundColor: widget.backgroundColor,
                currentDrawingElement: _currentDrawingElement,
                userCursors: ref.watch(userCursorsProvider),
              ),
            ),
          ),
        ),

        // Canvas donmuş overlay
        if (designState.isCanvasFrozen)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.3),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock, size: 48, color: Colors.orange),
                      const SizedBox(height: 8),
                      const Text(
                        'Canvas Donduruldu',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (designState.frozenBy != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Donduran: ${designState.frozenBy}',
                          style: TextStyle(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ─── GESTURE HANDLERS ──────────────────────────────────────────────────────

  void _handleTapDown(TapDownDetails details) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    if (!designState.canEdit) return;

    final localPosition = _screenToCanvas(details.localPosition);
    
    // Cursor pozisyonunu güncelle
    ref.read(userActivityControllerProvider.notifier).updateCursorPosition({
      'x': localPosition.dx,
      'y': localPosition.dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    switch (designState.selectedTool) {
      case DrawingTool.select:
        _handleSelectTap(localPosition);
        break;
      case DrawingTool.eraser:
        _handleEraserTap(localPosition);
        break;
      case DrawingTool.text:
        _handleTextTap(localPosition);
        break;
      case DrawingTool.pen:
      case DrawingTool.line:
      case DrawingTool.rectangle:
      case DrawingTool.circle:
        _startDrawing(localPosition, designState.selectedTool);
        break;
      default:
        break;
    }
  }

  void _handleScaleStart(ScaleStartDetails details) {
    final designState = ref.read(designEngineControllerProvider);
    _currentScale = designState.cameraSettings.zoom;
    // Tek parmak → pan veya çizim başlangıcı
    if (details.pointerCount == 1) {
      if (designState.selectedTool == DrawingTool.pan) {
        _panStart = details.localFocalPoint;
      } else if (designState.canEdit) {
        _currentDrawStart = _screenToCanvas(details.localFocalPoint);
        _startDrawing(_screenToCanvas(details.localFocalPoint), designState.selectedTool);
      }
    }
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);

    final localPosition = _screenToCanvas(details.localFocalPoint);

    // Cursor pozisyonunu güncelle
    ref.read(userActivityControllerProvider.notifier).updateCursorPosition({
      'x': localPosition.dx,
      'y': localPosition.dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    if (details.pointerCount >= 2) {
      // İki parmak → zoom
      if (details.scale != 1.0) {
        final newScale = _currentScale * details.scale;
        designController.zoom(
          newScale / designState.cameraSettings.zoom,
          details.localFocalPoint,
        );
      }
    } else {
      // Tek parmak → pan veya çizim
      if (designState.selectedTool == DrawingTool.pan && _panStart != null) {
        final delta = details.localFocalPoint - _panStart!;
        designController.pan(delta);
        _panStart = details.localFocalPoint;
      } else if (designState.canEdit && _currentDrawStart != null) {
        _updateCurrentDrawing(localPosition);
      }
    }
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    if (_currentDrawingElement != null) {
      designController.addElement(_currentDrawingElement!);
      _currentDrawingElement = null;
    }
    _panStart = null;
    _currentDrawStart = null;
    setState(() {});
  }

  // ─── DRAWING OPERATIONS ────────────────────────────────────────────────────

  void _handleSelectTap(Offset position) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    // En yakın elementi bul
    DrawingElement? hitElement;
    double minDistance = double.infinity;
    
    for (final element in designState.visibleElements) {
      final distance = _getDistanceToElement(element, position);
      if (distance < 20 && distance < minDistance) { // 20 pixel tolerance
        minDistance = distance;
        hitElement = element;
      }
    }
    
    if (hitElement != null) {
      designController.selectElement(hitElement.id);
    } else {
      designController.clearSelection();
    }
  }

  void _handleEraserTap(Offset position) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    DrawingElement? hitElement;
    double minDistance = double.infinity;
    
    for (final element in designState.visibleElements) {
      final distance = _getDistanceToElement(element, position);
      if (distance < 20 && distance < minDistance) {
        minDistance = distance;
        hitElement = element;
      }
    }
    
    if (hitElement != null) {
      designController.deleteElement(hitElement.id);
    }
  }

  void _handleTextTap(Offset position) async {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    if (designState.selectedLayerId == null) return;
    
    String text = '';
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Metin Ekle'),
          content: TextField(
            autofocus: true,
            onChanged: (value) => text = value,
            decoration: const InputDecoration(hintText: 'Metin girin'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Ekle'),
            ),
          ],
        );
      },
    );

    if (text.trim().isNotEmpty) {
      final element = DrawingElement(
        id: _uuid.v4(),
        type: DrawingElementType.text,
        layerId: designState.selectedLayerId!,
        properties: {
          'text': text,
          'x': position.dx,
          'y': position.dy,
          'fontSize': 24.0,
        },
        transform: const Transform2D(),
        style: designState.currentStyle,
        createdAt: DateTime.now(),
        createdBy: 'current_user',
      );
      designController.addElement(element);
    }
  }

  void _startDrawing(Offset position, DrawingTool tool) {
    final designState = ref.read(designEngineControllerProvider);
    
    if (designState.selectedLayerId == null) return;
    
    final elementId = _uuid.v4();
    final now = DateTime.now();
    
    Map<String, dynamic> properties = {};
    DrawingElementType elementType;
    
    switch (tool) {
      case DrawingTool.pen:
        elementType = DrawingElementType.path;
        properties = {
          'points': [position.dx, position.dy],
        };
        break;
      case DrawingTool.line:
        elementType = DrawingElementType.line;
        properties = {
          'startX': position.dx,
          'startY': position.dy,
          'endX': position.dx,
          'endY': position.dy,
        };
        break;
      case DrawingTool.rectangle:
        elementType = DrawingElementType.rectangle;
        properties = {
          'x': position.dx,
          'y': position.dy,
          'width': 0.0,
          'height': 0.0,
        };
        break;
      case DrawingTool.circle:
        elementType = DrawingElementType.circle;
        properties = {
          'centerX': position.dx,
          'centerY': position.dy,
          'radius': 0.0,
        };
        break;
      default:
        return;
    }
    
    _currentDrawingElement = DrawingElement(
      id: elementId,
      type: elementType,
      layerId: designState.selectedLayerId!,
      properties: properties,
      transform: const Transform2D(),
      style: designState.currentStyle,
      createdAt: now,
      createdBy: 'current_user', // Firebase Auth'dan gelecek
    );
    
    setState(() {});
  }

  void _updateCurrentDrawing(Offset position) {
    if (_currentDrawingElement == null || _currentDrawStart == null) return;
    
    final designState = ref.read(designEngineControllerProvider);
    Map<String, dynamic> updatedProperties = Map.from(_currentDrawingElement!.properties);
    
    switch (designState.selectedTool) {
      case DrawingTool.pen:
        final points = List<double>.from(updatedProperties['points'] ?? []);
        points.addAll([position.dx, position.dy]);
        updatedProperties['points'] = points;
        break;
        
      case DrawingTool.line:
        updatedProperties['endX'] = position.dx;
        updatedProperties['endY'] = position.dy;
        break;
        
      case DrawingTool.rectangle:
        final startX = (updatedProperties['x'] as num?)?.toDouble() ?? 0.0;
        final startY = (updatedProperties['y'] as num?)?.toDouble() ?? 0.0;
        updatedProperties['width'] = position.dx - startX;
        updatedProperties['height'] = position.dy - startY;
        break;
        
      case DrawingTool.circle:
        final centerX = (updatedProperties['centerX'] as num?)?.toDouble() ?? 0.0;
        final centerY = (updatedProperties['centerY'] as num?)?.toDouble() ?? 0.0;
        final radius = math.sqrt(
          math.pow(position.dx - centerX, 2) + math.pow(position.dy - centerY, 2)
        );
        updatedProperties['radius'] = radius;
        break;
        
      default:
        break;
    }
    
    _currentDrawingElement = _currentDrawingElement!.copyWith(
      properties: updatedProperties,
    );
    
    setState(() {});
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  Offset _screenToCanvas(Offset screenPosition) {
    final designState = ref.read(designEngineControllerProvider);
    final camera = designState.cameraSettings;
    
    // Kamera transformasyonunu uygula
    return Offset(
      (screenPosition.dx - camera.x) / camera.zoom,
      (screenPosition.dy - camera.y) / camera.zoom,
    );
  }

  Offset _canvasToScreen(Offset canvasPosition) {
    final designState = ref.read(designEngineControllerProvider);
    final camera = designState.cameraSettings;
    
    return Offset(
      canvasPosition.dx * camera.zoom + camera.x,
      canvasPosition.dy * camera.zoom + camera.y,
    );
  }

  double _getDistanceToElement(DrawingElement element, Offset position) {
    switch (element.type) {
      case DrawingElementType.line:
        final startX = (element.properties['startX'] as num?)?.toDouble() ?? 0.0;
        final startY = (element.properties['startY'] as num?)?.toDouble() ?? 0.0;
        final endX = (element.properties['endX'] as num?)?.toDouble() ?? 0.0;
        final endY = (element.properties['endY'] as num?)?.toDouble() ?? 0.0;
        return _distanceToLineSegment(
          position,
          Offset(startX, startY),
          Offset(endX, endY),
        );
        
      case DrawingElementType.rectangle:
        final x = (element.properties['x'] as num?)?.toDouble() ?? 0.0;
        final y = (element.properties['y'] as num?)?.toDouble() ?? 0.0;
        final width = (element.properties['width'] as num?)?.toDouble() ?? 0.0;
        final height = (element.properties['height'] as num?)?.toDouble() ?? 0.0;
        final rect = Rect.fromLTWH(x, y, width, height);
        return _distanceToRect(position, rect);
        
      case DrawingElementType.circle:
        final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
        final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
        final radius = (element.properties['radius'] as num?)?.toDouble() ?? 0.0;
        final distance = (position - Offset(centerX, centerY)).distance;
        return (distance - radius).abs();
        
      default:
        return double.infinity;
    }
  }

  double _distanceToLineSegment(Offset point, Offset start, Offset end) {
    final A = point.dx - start.dx;
    final B = point.dy - start.dy;
    final C = end.dx - start.dx;
    final D = end.dy - start.dy;

    final dot = A * C + B * D;
    final lenSq = C * C + D * D;
    
    if (lenSq == 0) return (point - start).distance;
    
    final param = dot / lenSq;
    
    Offset projection;
    if (param < 0) {
      projection = start;
    } else if (param > 1) {
      projection = end;
    } else {
      projection = Offset(start.dx + param * C, start.dy + param * D);
    }
    
    return (point - projection).distance;
  }

  double _distanceToRect(Offset point, Rect rect) {
    final dx = math.max(rect.left - point.dx, math.max(0, point.dx - rect.right));
    final dy = math.max(rect.top - point.dy, math.max(0, point.dy - rect.bottom));
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// Canvas painter sınıfı
class DrawingCanvasPainter extends CustomPainter {
  final List<DrawingElement> elements;
  final List<DrawingElement> selectedElements;
  final CameraSettings cameraSettings;
  final Color backgroundColor;
  final DrawingElement? currentDrawingElement;
  final Map<String, Map<String, dynamic>> userCursors;

  DrawingCanvasPainter({
    required this.elements,
    required this.selectedElements,
    required this.cameraSettings,
    required this.backgroundColor,
    this.currentDrawingElement,
    required this.userCursors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Arka plan
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = backgroundColor,
    );

    // Kamera transformasyonu uygula
    canvas.save();
    canvas.translate(cameraSettings.x, cameraSettings.y);
    canvas.scale(cameraSettings.zoom);

    // Grid çiz (opsiyonel)
    _drawGrid(canvas, size);

    // Elementleri çiz
    for (final element in elements) {
      _drawElement(canvas, element, false);
    }

    // Seçili elementleri vurgula
    for (final element in selectedElements) {
      _drawSelectionHighlight(canvas, element);
    }

    // Şu anda çizilen elementi çiz
    if (currentDrawingElement != null) {
      _drawElement(canvas, currentDrawingElement!, true);
    }

    // Kullanıcı cursor'larını çiz
    _drawUserCursors(canvas);

    canvas.restore();
  }

  void _drawGrid(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.2)
      ..strokeWidth = 1.0;

    const gridSize = 50.0;
    
    // Dikey çizgiler
    for (double x = 0; x < size.width / cameraSettings.zoom; x += gridSize) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height / cameraSettings.zoom),
        gridPaint,
      );
    }
    
    // Yatay çizgiler
    for (double y = 0; y < size.height / cameraSettings.zoom; y += gridSize) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width / cameraSettings.zoom, y),
        gridPaint,
      );
    }
  }

  void _drawElement(Canvas canvas, DrawingElement element, bool isPreview) {
    if (!element.visible && !isPreview) return;

    final paint = Paint()
      ..color = element.style.strokeColor ?? Colors.black
      ..strokeWidth = element.style.strokeWidth
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = element.style.fillColor ?? Colors.transparent
      ..style = PaintingStyle.fill;

    switch (element.type) {
      case DrawingElementType.line:
        _drawLine(canvas, element, paint);
        break;
      case DrawingElementType.rectangle:
        _drawRectangle(canvas, element, paint, fillPaint);
        break;
      case DrawingElementType.circle:
        _drawCircle(canvas, element, paint, fillPaint);
        break;
      case DrawingElementType.path:
        _drawPath(canvas, element, paint);
        break;
      case DrawingElementType.text:
        _drawText(canvas, element, paint);
        break;
      default:
        break;
    }
  }

  void _drawLine(Canvas canvas, DrawingElement element, Paint paint) {
    final startX = (element.properties['startX'] as num?)?.toDouble() ?? 0.0;
    final startY = (element.properties['startY'] as num?)?.toDouble() ?? 0.0;
    final endX = (element.properties['endX'] as num?)?.toDouble() ?? 0.0;
    final endY = (element.properties['endY'] as num?)?.toDouble() ?? 0.0;

    canvas.drawLine(
      Offset(startX, startY),
      Offset(endX, endY),
      paint,
    );
  }

  void _drawRectangle(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final x = (element.properties['x'] as num?)?.toDouble() ?? 0.0;
    final y = (element.properties['y'] as num?)?.toDouble() ?? 0.0;
    final width = (element.properties['width'] as num?)?.toDouble() ?? 0.0;
    final height = (element.properties['height'] as num?)?.toDouble() ?? 0.0;

    final rect = Rect.fromLTWH(x, y, width, height);

    if (element.style.fillColor != null) {
      canvas.drawRect(rect, fillPaint);
    }
    canvas.drawRect(rect, strokePaint);
  }

  void _drawCircle(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
    final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
    final radius = (element.properties['radius'] as num?)?.toDouble() ?? 0.0;

    final center = Offset(centerX, centerY);

    if (element.style.fillColor != null) {
      canvas.drawCircle(center, radius, fillPaint);
    }
    canvas.drawCircle(center, radius, strokePaint);
  }

  void _drawPath(Canvas canvas, DrawingElement element, Paint paint) {
    final points = element.properties['points'] as List<dynamic>? ?? [];
    if (points.length < 4) return; // En az 2 nokta gerekli

    final path = Path();
    path.moveTo((points[0] as num).toDouble(), (points[1] as num).toDouble());

    for (int i = 2; i < points.length; i += 2) {
      if (i + 1 < points.length) {
        path.lineTo((points[i] as num).toDouble(), (points[i + 1] as num).toDouble());
      }
    }

    canvas.drawPath(path, paint);
  }

  void _drawText(Canvas canvas, DrawingElement element, Paint paint) {
    final x = (element.properties['x'] as num?)?.toDouble() ?? 0.0;
    final y = (element.properties['y'] as num?)?.toDouble() ?? 0.0;
    final text = element.properties['text'] as String? ?? '';
    final fontSize = (element.properties['fontSize'] as num?)?.toDouble() ?? 24.0;

    final textSpan = TextSpan(
      text: text,
      style: TextStyle(
        color: paint.color,
        fontSize: fontSize,
      ),
    );

    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(canvas, Offset(x, y));
  }

  void _drawSelectionHighlight(Canvas canvas, DrawingElement element) {
    final highlightPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Element etrafında seçim çerçevesi çiz
    final bounds = _getElementBounds(element);
    if (bounds != null) {
      canvas.drawRect(bounds, highlightPaint);
      
      // Köşe noktaları
      final handleSize = 6.0;
      final handlePaint = Paint()
        ..color = Colors.blue
        ..style = PaintingStyle.fill;

      final handles = [
        bounds.topLeft,
        bounds.topRight,
        bounds.bottomLeft,
        bounds.bottomRight,
      ];

      for (final handle in handles) {
        canvas.drawRect(
          Rect.fromCenter(center: handle, width: handleSize, height: handleSize),
          handlePaint,
        );
      }
    }
  }

  void _drawUserCursors(Canvas canvas) {
    for (final entry in userCursors.entries) {
      final cursorData = entry.value;
      final position = cursorData['position'] as Map<String, dynamic>?;
      final displayName = cursorData['displayName'] as String? ?? 'Kullanıcı';
      
      if (position != null) {
        final x = (position['x'] as num?)?.toDouble() ?? 0.0;
        final y = (position['y'] as num?)?.toDouble() ?? 0.0;
        
        // Cursor çiz
        final cursorPaint = Paint()
          ..color = Colors.red
          ..style = PaintingStyle.fill;
        
        canvas.drawCircle(Offset(x, y), 4, cursorPaint);
        
        // Kullanıcı adı
        final textPainter = TextPainter(
          text: TextSpan(
            text: displayName,
            style: const TextStyle(
              color: Colors.red,
              fontSize: 12,
              backgroundColor: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        
        textPainter.layout();
        textPainter.paint(canvas, Offset(x + 8, y - 8));
      }
    }
  }

  Rect? _getElementBounds(DrawingElement element) {
    switch (element.type) {
      case DrawingElementType.line:
        final startX = (element.properties['startX'] as num?)?.toDouble() ?? 0.0;
        final startY = (element.properties['startY'] as num?)?.toDouble() ?? 0.0;
        final endX = (element.properties['endX'] as num?)?.toDouble() ?? 0.0;
        final endY = (element.properties['endY'] as num?)?.toDouble() ?? 0.0;
        return Rect.fromPoints(Offset(startX, startY), Offset(endX, endY));
        
      case DrawingElementType.rectangle:
        final x = (element.properties['x'] as num?)?.toDouble() ?? 0.0;
        final y = (element.properties['y'] as num?)?.toDouble() ?? 0.0;
        final width = (element.properties['width'] as num?)?.toDouble() ?? 0.0;
        final height = (element.properties['height'] as num?)?.toDouble() ?? 0.0;
        return Rect.fromLTWH(x, y, width, height);
        
      case DrawingElementType.circle:
        final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
        final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
        final radius = (element.properties['radius'] as num?)?.toDouble() ?? 0.0;
        return Rect.fromCenter(
          center: Offset(centerX, centerY),
          width: radius * 2,
          height: radius * 2,
        );
        
      default:
        return null;
    }
  }

  @override
  bool shouldRepaint(covariant DrawingCanvasPainter oldDelegate) {
    return elements != oldDelegate.elements ||
           selectedElements != oldDelegate.selectedElements ||
           cameraSettings != oldDelegate.cameraSettings ||
           currentDrawingElement != oldDelegate.currentDrawingElement ||
           userCursors != oldDelegate.userCursors;
  }
}