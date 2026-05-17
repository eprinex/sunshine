import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/drawing_element.dart';
import '../models/drawing_model.dart';
import '../controllers/design_engine_controller.dart';
import '../controllers/realtime_sync_controller.dart';
import '../controllers/user_activity_controller.dart';

// ─── DRAWING CANVAS WIDGET ─────────────────────────────────────────────────

class DrawingCanvas extends ConsumerStatefulWidget {
  final String teamId;
  final String canvasId;
  final bool isReadOnly;
  final VoidCallback? onCanvasChanged;

  const DrawingCanvas({
    super.key,
    required this.teamId,
    required this.canvasId,
    this.isReadOnly = false,
    this.onCanvasChanged,
  });

  @override
  ConsumerState<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends ConsumerState<DrawingCanvas>
    with TickerProviderStateMixin {
  // Animation controllers
  late AnimationController _cursorAnimationController;
  late AnimationController _freezeAnimationController;
  late Animation<double> _cursorAnimation;
  late Animation<double> _freezeAnimation;

  // Drawing state
  DrawingElement? _currentDrawingElement;
  final List<DrawingElement> _selectedElements = [];
  final Uuid _uuid = const Uuid();
  
  // Camera settings - Canvas boyutunu 4 kat büyüt
  CameraSettings _cameraSettings = const CameraSettings(
    x: 0,
    y: 0,
    zoom: 0.25, // 4 kat büyük canvas için zoom'u küçült
  );

  // Touch handling
  Offset? _lastPanPosition;
  Offset? _drawingStartPosition;
  bool _isPanning = false;
  bool _isDrawing = false;

  @override
  void initState() {
    super.initState();
    
    // Initialize animations
    _cursorAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _freezeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _cursorAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _cursorAnimationController,
      curve: Curves.easeInOut,
    ));
    
    _freezeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _freezeAnimationController,
      curve: Curves.easeInOut,
    ));
    
    // Start cursor animation
    _cursorAnimationController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _cursorAnimationController.dispose();
    _freezeAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final realtimeSyncState = ref.watch(realtimeSyncControllerProvider);
    final userActivityState = ref.watch(userActivityControllerProvider);
    final designState = ref.watch(designEngineControllerProvider);
    
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Stack(
        children: [
          // Main canvas
          GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            onTapDown: _onTapDown,
            child: CustomPaint(
              painter: DrawingCanvasPainter(
                elements: designState.visibleElements,
                selectedElements: _selectedElements,
                cameraSettings: _cameraSettings,
                currentDrawingElement: _currentDrawingElement,
                userCursors: userActivityState.activeCursors,
                isCanvasFrozen: designState.isCanvasFrozen,
                cursorAnimation: _cursorAnimation,
                freezeAnimation: _freezeAnimation,
              ),
              size: Size.infinite,
            ),
          ),
          
          // Status indicators
          Positioned(
            top: 20,
            right: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _RealtimeSyncIndicator(
                  isConnected: realtimeSyncState.isConnected,
                  latency: realtimeSyncState.latency,
                  activeUsers: userActivityState.activeCursors.length,
                ),
                const SizedBox(height: 8),
                // Canvas freeze indicator will be implemented later
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Toolbar removed - using left panel in design_canvas_screen.dart

  void _onPanStart(DragStartDetails details) {
    if (widget.isReadOnly) return;
    
    final designState = ref.read(designEngineControllerProvider);
    final localPosition = _screenToCanvas(details.localPosition);
    
    _lastPanPosition = details.localPosition;
    
    // Update user cursor position
    ref.read(userActivityControllerProvider.notifier).updateCursorPosition({
      'x': localPosition.dx,
      'y': localPosition.dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    // Handle different tools
    switch (designState.selectedTool) {
      case DrawingTool.pan:
        _isPanning = true;
        break;
      case DrawingTool.select:
        _handleSelectStart(localPosition);
        break;
      case DrawingTool.pen:
      case DrawingTool.line:
      case DrawingTool.rectangle:
      case DrawingTool.circle:
      case DrawingTool.polygon:
        _startDrawing(localPosition, designState.selectedTool);
        break;
      case DrawingTool.eraser:
        _handleEraserStart(localPosition);
        break;
      case DrawingTool.zoom:
        // Zoom tool - will be handled in onTapDown
        break;
      default:
        break;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (widget.isReadOnly) return;
    
    final designState = ref.read(designEngineControllerProvider);
    final currentPosition = details.localPosition;
    final canvasPosition = _screenToCanvas(currentPosition);
    
    // Update user cursor position
    ref.read(userActivityControllerProvider.notifier).updateCursorPosition({
      'x': canvasPosition.dx,
      'y': canvasPosition.dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'isDrawing': _isDrawing,
    });

    if (_isPanning && _lastPanPosition != null && designState.selectedTool == DrawingTool.pan) {
      // Pan camera
      final delta = currentPosition - _lastPanPosition!;
      setState(() {
        _cameraSettings = CameraSettings(
          x: _cameraSettings.x + delta.dx,
          y: _cameraSettings.y + delta.dy,
          z: _cameraSettings.z,
          rotationX: _cameraSettings.rotationX,
          rotationY: _cameraSettings.rotationY,
          rotationZ: _cameraSettings.rotationZ,
          zoom: _cameraSettings.zoom,
        );
      });
    } else if (_isDrawing && _currentDrawingElement != null) {
      // Update current drawing
      _updateDrawing(canvasPosition);
    }
    
    _lastPanPosition = currentPosition;
  }

  void _onPanEnd(DragEndDetails details) {
    _isPanning = false;
    _lastPanPosition = null;
    
    if (_isDrawing && _currentDrawingElement != null) {
      // Finalize drawing element
      final designController = ref.read(designEngineControllerProvider.notifier);
      designController.addElement(_currentDrawingElement!);
      
      setState(() {
        _currentDrawingElement = null;
        _isDrawing = false;
      });
      
      widget.onCanvasChanged?.call();
    }
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.isReadOnly) return;
    
    final designState = ref.read(designEngineControllerProvider);
    final canvasPosition = _screenToCanvas(details.localPosition);
    
    // Update user cursor position
    ref.read(userActivityControllerProvider.notifier).updateCursorPosition({
      'x': canvasPosition.dx,
      'y': canvasPosition.dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    // Handle different tools
    switch (designState.selectedTool) {
      case DrawingTool.text:
        _handleTextTap(canvasPosition);
        break;
      case DrawingTool.zoom:
        _handleZoomTap(canvasPosition);
        break;
      default:
        break;
    }
  }

  void _handleZoomTap(Offset position) {
    // Zoom in at the tapped position
    const zoomFactor = 1.5;
    final newZoom = (_cameraSettings.zoom * zoomFactor).clamp(0.1, 10.0);
    
    // Calculate new camera position to zoom into the tapped point
    final screenCenter = Offset(
      MediaQuery.of(context).size.width / 2,
      MediaQuery.of(context).size.height / 2,
    );
    
    setState(() {
      _cameraSettings = CameraSettings(
        x: _cameraSettings.x + (screenCenter.dx - position.dx) * (zoomFactor - 1),
        y: _cameraSettings.y + (screenCenter.dy - position.dy) * (zoomFactor - 1),
        z: _cameraSettings.z,
        rotationX: _cameraSettings.rotationX,
        rotationY: _cameraSettings.rotationY,
        rotationZ: _cameraSettings.rotationZ,
        zoom: newZoom,
      );
    });
    
    // Update camera settings in controller
    ref.read(designEngineControllerProvider.notifier).updateCameraSettings(_cameraSettings);
  }

  // ─── DRAWING OPERATIONS ────────────────────────────────────────────────────

  void _startDrawing(Offset position, DrawingTool tool) {
    final designState = ref.read(designEngineControllerProvider);
    
    if (designState.selectedLayerId == null) return;
    
    _isDrawing = true;
    _drawingStartPosition = position;
    
    final elementId = _uuid.v4();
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
      case DrawingTool.polygon:
        elementType = DrawingElementType.polygon;
        properties = {
          'points': [position.dx, position.dy], // Start with first point
        };
        break;
      default:
        _isDrawing = false;
        return;
    }
    
    _currentDrawingElement = DrawingElement(
      id: elementId,
      type: elementType,
      layerId: designState.selectedLayerId!,
      properties: properties,
      transform: const Transform2D(),
      style: designState.currentStyle,
      createdAt: DateTime.now(),
      createdBy: 'current_user',
    );
    
    setState(() {});
  }

  void _updateDrawing(Offset position) {
    if (_currentDrawingElement == null || _drawingStartPosition == null) return;
    
    final designState = ref.read(designEngineControllerProvider);
    Map<String, dynamic> updatedProperties = Map.from(_currentDrawingElement!.properties);
    
    switch (designState.selectedTool) {
      case DrawingTool.pen:
        final points = List<double>.from(updatedProperties['points'] ?? []);
        // Add point if distance is sufficient
        if (points.length >= 2) {
          final lastX = points[points.length - 2];
          final lastY = points[points.length - 1];
          final distance = math.sqrt(
            math.pow(position.dx - lastX, 2) + math.pow(position.dy - lastY, 2)
          );
          if (distance > 2.0) {
            points.addAll([position.dx, position.dy]);
          }
        } else {
          points.addAll([position.dx, position.dy]);
        }
        updatedProperties['points'] = points;
        break;
        
      case DrawingTool.line:
        updatedProperties['endX'] = position.dx;
        updatedProperties['endY'] = position.dy;
        break;
        
      case DrawingTool.rectangle:
        final startX = _drawingStartPosition!.dx;
        final startY = _drawingStartPosition!.dy;
        updatedProperties['x'] = math.min(startX, position.dx);
        updatedProperties['y'] = math.min(startY, position.dy);
        updatedProperties['width'] = (position.dx - startX).abs();
        updatedProperties['height'] = (position.dy - startY).abs();
        break;
        
      case DrawingTool.circle:
        final centerX = _drawingStartPosition!.dx;
        final centerY = _drawingStartPosition!.dy;
        final radius = math.sqrt(
          math.pow(position.dx - centerX, 2) + math.pow(position.dy - centerY, 2)
        );
        updatedProperties['radius'] = radius;
        break;
        
      case DrawingTool.polygon:
        // For polygon, we add points on each update during drawing
        final points = List<double>.from(updatedProperties['points'] ?? []);
        // Update the last point to current position
        if (points.length >= 2) {
          points[points.length - 2] = position.dx;
          points[points.length - 1] = position.dy;
        }
        updatedProperties['points'] = points;
        break;
        
      default:
        break;
    }
    
    _currentDrawingElement = _currentDrawingElement!.copyWith(
      properties: updatedProperties,
    );
    
    setState(() {});
  }

  void _handleSelectStart(Offset position) {
    final designState = ref.read(designEngineControllerProvider);
    final designController = ref.read(designEngineControllerProvider.notifier);
    
    // Find element at position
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
      designController.selectElement(hitElement.id);
      setState(() {
        _selectedElements.clear();
        _selectedElements.add(hitElement!);
      });
    } else {
      designController.clearSelection();
      setState(() {
        _selectedElements.clear();
      });
    }
  }

  void _handleEraserStart(Offset position) {
    final designState = ref.read(designEngineControllerProvider);
    final designController = ref.read(designEngineControllerProvider.notifier);
    
    // Find element to erase
    for (final element in designState.visibleElements) {
      final distance = _getDistanceToElement(element, position);
      if (distance < 20) {
        designController.deleteElement(element.id);
        break;
      }
    }
  }

  void _handleTextTap(Offset position) async {
    final designState = ref.read(designEngineControllerProvider);
    final designController = ref.read(designEngineControllerProvider.notifier);
    
    if (designState.selectedLayerId == null) return;
    
    String text = '';
    final result = await showDialog<String>(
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
              onPressed: () => Navigator.pop(context, text),
              child: const Text('Ekle'),
            ),
          ],
        );
      },
    );

    if (result != null && result.trim().isNotEmpty) {
      final element = DrawingElement(
        id: _uuid.v4(),
        type: DrawingElementType.text,
        layerId: designState.selectedLayerId!,
        properties: {
          'text': result,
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
        
      case DrawingElementType.polygon:
      case DrawingElementType.path:
        final points = element.properties['points'] as List<dynamic>? ?? [];
        if (points.length < 4) return double.infinity;
        
        double minDistance = double.infinity;
        for (int i = 0; i < points.length - 2; i += 2) {
          if (i + 3 < points.length) {
            final distance = _distanceToLineSegment(
              position,
              Offset((points[i] as num).toDouble(), (points[i + 1] as num).toDouble()),
              Offset((points[i + 2] as num).toDouble(), (points[i + 3] as num).toDouble()),
            );
            minDistance = math.min(minDistance, distance);
          }
        }
        return minDistance;
        
      case DrawingElementType.group:
        // For 3D elements, use bounding box
        final bounds = _getElementBounds(element);
        if (bounds != null) {
          return _distanceToRect(position, bounds);
        }
        return double.infinity;
        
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

  Offset _screenToCanvas(Offset screenPosition) {
    return Offset(
      (screenPosition.dx - _cameraSettings.x) / _cameraSettings.zoom,
      (screenPosition.dy - _cameraSettings.y) / _cameraSettings.zoom,
    );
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
        
      case DrawingElementType.polygon:
      case DrawingElementType.path:
        final points = element.properties['points'] as List<dynamic>? ?? [];
        if (points.length < 4) return null;
        
        double minX = double.infinity;
        double minY = double.infinity;
        double maxX = double.negativeInfinity;
        double maxY = double.negativeInfinity;
        
        for (int i = 0; i < points.length; i += 2) {
          if (i + 1 < points.length) {
            final x = (points[i] as num).toDouble();
            final y = (points[i + 1] as num).toDouble();
            minX = math.min(minX, x);
            minY = math.min(minY, y);
            maxX = math.max(maxX, x);
            maxY = math.max(maxY, y);
          }
        }
        
        return Rect.fromLTRB(minX, minY, maxX, maxY);
        
      case DrawingElementType.group:
        // For 3D elements
        final type3D = element.properties['3d_type'] as String?;
        if (type3D != null) {
          final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
          final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
          
          switch (type3D) {
            case 'cube':
              final size = (element.properties['size'] as num?)?.toDouble() ?? 100.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: size, height: size);
            case 'sphere':
              final radius = (element.properties['radius'] as num?)?.toDouble() ?? 50.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: radius * 2, height: radius * 2);
            case 'pyramid':
              final baseSize = (element.properties['baseSize'] as num?)?.toDouble() ?? 100.0;
              final height = (element.properties['height'] as num?)?.toDouble() ?? 80.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: baseSize, height: height);
            case 'cylinder':
              final radius = (element.properties['radius'] as num?)?.toDouble() ?? 40.0;
              final height = (element.properties['height'] as num?)?.toDouble() ?? 100.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: radius * 2, height: height);
          }
        }
        return null;
        
      default:
        return null;
    }
  }
}

// ─── DRAWING CANVAS PAINTER ────────────────────────────────────────────────

class DrawingCanvasPainter extends CustomPainter {
  final List<DrawingElement> elements;
  final List<DrawingElement> selectedElements;
  final CameraSettings cameraSettings;
  final DrawingElement? currentDrawingElement;
  final Map<String, Map<String, dynamic>> userCursors;
  final bool isCanvasFrozen;
  final Animation<double> cursorAnimation;
  final Animation<double> freezeAnimation;

  DrawingCanvasPainter({
    required this.elements,
    required this.selectedElements,
    required this.cameraSettings,
    required this.currentDrawingElement,
    required this.userCursors,
    required this.isCanvasFrozen,
    required this.cursorAnimation,
    required this.freezeAnimation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.white,
    );

    // Apply camera transformation
    canvas.save();
    canvas.translate(cameraSettings.x, cameraSettings.y);
    canvas.scale(cameraSettings.zoom);

    // Draw grid
    _drawGrid(canvas, size);

    // Draw elements
    for (final element in elements) {
      _drawElement(canvas, element, false);
    }

    // Draw current drawing element
    if (currentDrawingElement != null) {
      _drawElement(canvas, currentDrawingElement!, true);
    }

    // Draw selection highlights
    for (final element in selectedElements) {
      _drawSelectionHighlight(canvas, element);
    }

    canvas.restore();

    // Draw user cursors (not affected by camera transform)
    _drawUserCursors(canvas);

    // Draw freeze overlay
    if (isCanvasFrozen) {
      _drawFreezeOverlay(canvas, size);
    }
  }

  void _drawGrid(Canvas canvas, Size size) {
    final gridSize = 80.0; // 4 kat büyük grid (20.0 * 4)
    final paint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.2)
      ..strokeWidth = 0.5;

    // Vertical lines
    for (double x = 0; x < size.width / cameraSettings.zoom; x += gridSize) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height / cameraSettings.zoom),
        paint,
      );
    }

    // Horizontal lines
    for (double y = 0; y < size.height / cameraSettings.zoom; y += gridSize) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width / cameraSettings.zoom, y),
        paint,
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

    if (isPreview) {
      paint.color = paint.color.withValues(alpha: 0.7);
      fillPaint.color = fillPaint.color.withValues(alpha: 0.3);
    }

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
      case DrawingElementType.polygon:
        _drawPolygon(canvas, element, paint, fillPaint);
        break;
      case DrawingElementType.group:
        _draw3DElement(canvas, element, paint, fillPaint);
        break;
      case DrawingElementType.image:
        // Will be implemented later
        break;
    }
  }

  void _drawLine(Canvas canvas, DrawingElement element, Paint paint) {
    final startX = (element.properties['startX'] as num?)?.toDouble() ?? 0.0;
    final startY = (element.properties['startY'] as num?)?.toDouble() ?? 0.0;
    final endX = (element.properties['endX'] as num?)?.toDouble() ?? 0.0;
    final endY = (element.properties['endY'] as num?)?.toDouble() ?? 0.0;

    final startPoint = Offset(startX, startY);
    final endPoint = Offset(endX, endY);

    // Çizgiyi çiz
    canvas.drawLine(startPoint, endPoint, paint);

    // Ok ucu ekle (eğer çizgi yeterince uzunsa)
    final lineLength = (endPoint - startPoint).distance;
    if (lineLength > 20) {
      _drawArrowHead(canvas, startPoint, endPoint, paint);
    }
  }

  void _drawArrowHead(Canvas canvas, Offset start, Offset end, Paint paint) {
    final direction = (end - start).direction;
    final arrowLength = 12.0;
    final arrowAngle = 0.5; // radyan

    // Ok ucunun iki kenarı
    final arrowPoint1 = Offset(
      end.dx - arrowLength * math.cos(direction - arrowAngle),
      end.dy - arrowLength * math.sin(direction - arrowAngle),
    );
    
    final arrowPoint2 = Offset(
      end.dx - arrowLength * math.cos(direction + arrowAngle),
      end.dy - arrowLength * math.sin(direction + arrowAngle),
    );

    // Ok ucunu çiz
    canvas.drawLine(end, arrowPoint1, paint);
    canvas.drawLine(end, arrowPoint2, paint);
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
    if (points.length < 4) return;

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

  void _drawPolygon(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final points = element.properties['points'] as List<dynamic>? ?? [];
    if (points.length < 6) return; // Need at least 3 points (6 coordinates)

    final path = Path();
    path.moveTo((points[0] as num).toDouble(), (points[1] as num).toDouble());

    for (int i = 2; i < points.length; i += 2) {
      if (i + 1 < points.length) {
        path.lineTo((points[i] as num).toDouble(), (points[i + 1] as num).toDouble());
      }
    }
    
    path.close(); // Close the polygon

    if (element.style.fillColor != null) {
      canvas.drawPath(path, fillPaint);
    }
    canvas.drawPath(path, strokePaint);
  }

  void _draw3DElement(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final type3D = element.properties['3d_type'] as String?;
    if (type3D == null) return;

    switch (type3D) {
      case 'cube':
        _drawCube(canvas, element, strokePaint, fillPaint);
        break;
      case 'sphere':
        _drawSphere(canvas, element, strokePaint, fillPaint);
        break;
      case 'pyramid':
        _drawPyramid(canvas, element, strokePaint, fillPaint);
        break;
      case 'cylinder':
        _drawCylinder(canvas, element, strokePaint, fillPaint);
        break;
    }
  }

  void _drawCube(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
    final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
    final size = (element.properties['size'] as num?)?.toDouble() ?? 100.0;

    final halfSize = size / 2;

    // Draw front face
    final frontRect = Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: size,
      height: size,
    );
    if (element.style.fillColor != null) {
      canvas.drawRect(frontRect, fillPaint);
    }
    canvas.drawRect(frontRect, strokePaint);

    // Draw back face (smaller for perspective)
    final backSize = size * 0.7;
    final backOffset = size * 0.15;
    final backRect = Rect.fromCenter(
      center: Offset(centerX - backOffset, centerY - backOffset),
      width: backSize,
      height: backSize,
    );
    canvas.drawRect(backRect, strokePaint);

    // Draw connecting lines
    final frontCorners = [
      Offset(centerX - halfSize, centerY - halfSize),
      Offset(centerX + halfSize, centerY - halfSize),
      Offset(centerX + halfSize, centerY + halfSize),
      Offset(centerX - halfSize, centerY + halfSize),
    ];

    final backHalfSize = backSize / 2;
    final backCorners = [
      Offset(centerX - backOffset - backHalfSize, centerY - backOffset - backHalfSize),
      Offset(centerX - backOffset + backHalfSize, centerY - backOffset - backHalfSize),
      Offset(centerX - backOffset + backHalfSize, centerY - backOffset + backHalfSize),
      Offset(centerX - backOffset - backHalfSize, centerY - backOffset + backHalfSize),
    ];

    for (int i = 0; i < 4; i++) {
      canvas.drawLine(frontCorners[i], backCorners[i], strokePaint);
    }
  }

  void _drawSphere(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
    final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
    final radius = (element.properties['radius'] as num?)?.toDouble() ?? 50.0;

    final center = Offset(centerX, centerY);

    // Draw main circle
    if (element.style.fillColor != null) {
      canvas.drawCircle(center, radius, fillPaint);
    }
    canvas.drawCircle(center, radius, strokePaint);

    // Draw latitude lines for 3D effect
    for (int i = 1; i < 3; i++) {
      final y = centerY - radius + (radius * 2 * i / 3);
      final ellipseRadius = radius * math.sin(math.acos((y - centerY).abs() / radius));
      
      final ellipsePath = Path();
      ellipsePath.addOval(Rect.fromCenter(
        center: Offset(centerX, y),
        width: ellipseRadius * 2,
        height: ellipseRadius * 0.3, // Flattened for perspective
      ));
      canvas.drawPath(ellipsePath, strokePaint);
    }

    // Draw longitude line
    final longitudePath = Path();
    longitudePath.addOval(Rect.fromCenter(
      center: center,
      width: radius * 0.3, // Flattened for perspective
      height: radius * 2,
    ));
    canvas.drawPath(longitudePath, strokePaint);
  }

  void _drawPyramid(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
    final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
    final baseSize = (element.properties['baseSize'] as num?)?.toDouble() ?? 100.0;
    final height = (element.properties['height'] as num?)?.toDouble() ?? 80.0;

    final halfBase = baseSize / 2;
    final tipX = centerX;
    final tipY = centerY - height / 2;

    // Draw base (as a flattened rectangle for perspective)
    final baseRect = Rect.fromCenter(
      center: Offset(centerX, centerY + height / 4),
      width: baseSize,
      height: baseSize * 0.3, // Flattened for perspective
    );
    if (element.style.fillColor != null) {
      canvas.drawRect(baseRect, fillPaint);
    }
    canvas.drawRect(baseRect, strokePaint);

    // Draw edges to tip
    final baseCorners = [
      Offset(centerX - halfBase, centerY),
      Offset(centerX + halfBase, centerY),
      Offset(centerX, centerY + halfBase * 0.6),
      Offset(centerX, centerY - halfBase * 0.6),
    ];

    for (final corner in baseCorners) {
      canvas.drawLine(corner, Offset(tipX, tipY), strokePaint);
    }
  }

  void _drawCylinder(Canvas canvas, DrawingElement element, Paint strokePaint, Paint fillPaint) {
    final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
    final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
    final radius = (element.properties['radius'] as num?)?.toDouble() ?? 40.0;
    final height = (element.properties['height'] as num?)?.toDouble() ?? 100.0;

    final halfHeight = height / 2;

    // Draw top ellipse
    final topEllipse = Rect.fromCenter(
      center: Offset(centerX, centerY - halfHeight),
      width: radius * 2,
      height: radius * 0.3, // Flattened for perspective
    );
    if (element.style.fillColor != null) {
      canvas.drawOval(topEllipse, fillPaint);
    }
    canvas.drawOval(topEllipse, strokePaint);

    // Draw bottom ellipse
    final bottomEllipse = Rect.fromCenter(
      center: Offset(centerX, centerY + halfHeight),
      width: radius * 2,
      height: radius * 0.3, // Flattened for perspective
    );
    if (element.style.fillColor != null) {
      canvas.drawOval(bottomEllipse, fillPaint);
    }
    canvas.drawOval(bottomEllipse, strokePaint);

    // Draw side lines
    canvas.drawLine(
      Offset(centerX - radius, centerY - halfHeight),
      Offset(centerX - radius, centerY + halfHeight),
      strokePaint,
    );
    canvas.drawLine(
      Offset(centerX + radius, centerY - halfHeight),
      Offset(centerX + radius, centerY + halfHeight),
      strokePaint,
    );
  }

  void _drawSelectionHighlight(Canvas canvas, DrawingElement element) {
    final highlightPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final bounds = _getElementBounds(element);
    if (bounds != null) {
      canvas.drawRect(bounds, highlightPaint);
      
      // Corner handles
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
    final animationValue = cursorAnimation.value;
    
    for (final entry in userCursors.entries) {
      final userId = entry.key;
      final cursorData = entry.value;
      final position = cursorData['position'] as Map<String, dynamic>?;
      final displayName = cursorData['displayName'] as String? ?? 'User';
      final isDrawing = cursorData['isDrawing'] as bool? ?? false;
      
      if (position != null) {
        final x = (position['x'] as num?)?.toDouble() ?? 0.0;
        final y = (position['y'] as num?)?.toDouble() ?? 0.0;
        
        // Transform cursor position with camera
        final screenX = x * cameraSettings.zoom + cameraSettings.x;
        final screenY = y * cameraSettings.zoom + cameraSettings.y;
        
        final cursorColor = _getUserColor(userId);
        
        // Animated cursor
        final cursorPaint = Paint()
          ..color = cursorColor.withValues(alpha: 0.8 + (0.2 * animationValue))
          ..style = PaintingStyle.fill;
        
        final cursorSize = isDrawing ? 6.0 + (2.0 * animationValue) : 4.0;
        canvas.drawCircle(Offset(screenX, screenY), cursorSize, cursorPaint);
        
        // User label
        _drawUserLabel(canvas, Offset(screenX, screenY), displayName, cursorColor);
      }
    }
  }

  void _drawFreezeOverlay(Canvas canvas, Size size) {
    final freezeValue = freezeAnimation.value;
    
    // Diagonal freeze lines
    for (double i = -size.width; i < size.width * 2; i += 50) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i + size.height, size.height),
        Paint()
          ..color = Colors.blue.withValues(alpha: 0.05 * freezeValue)
          ..strokeWidth = 2.0,
      );
    }
  }

  Color _getUserColor(String userId) {
    final hash = userId.hashCode;
    final colors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
    ];
    return colors[hash.abs() % colors.length];
  }

  void _drawUserLabel(Canvas canvas, Offset position, String name, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    
    textPainter.layout();
    
    // Background
    final bgRect = Rect.fromLTWH(
      position.dx + 8,
      position.dy - 8,
      textPainter.width + 4,
      textPainter.height + 2,
    );
    
    canvas.drawRRect(
      RRect.fromRectAndRadius(bgRect, const Radius.circular(4)),
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
    
    textPainter.paint(canvas, Offset(position.dx + 10, position.dy - 7));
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
        
      case DrawingElementType.polygon:
      case DrawingElementType.path:
        final points = element.properties['points'] as List<dynamic>? ?? [];
        if (points.length < 4) return null;
        
        double minX = double.infinity;
        double minY = double.infinity;
        double maxX = double.negativeInfinity;
        double maxY = double.negativeInfinity;
        
        for (int i = 0; i < points.length; i += 2) {
          if (i + 1 < points.length) {
            final x = (points[i] as num).toDouble();
            final y = (points[i + 1] as num).toDouble();
            minX = math.min(minX, x);
            minY = math.min(minY, y);
            maxX = math.max(maxX, x);
            maxY = math.max(maxY, y);
          }
        }
        
        return Rect.fromLTRB(minX, minY, maxX, maxY);
        
      case DrawingElementType.group:
        // For 3D elements
        final type3D = element.properties['3d_type'] as String?;
        if (type3D != null) {
          final centerX = (element.properties['centerX'] as num?)?.toDouble() ?? 0.0;
          final centerY = (element.properties['centerY'] as num?)?.toDouble() ?? 0.0;
          
          switch (type3D) {
            case 'cube':
              final size = (element.properties['size'] as num?)?.toDouble() ?? 100.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: size, height: size);
            case 'sphere':
              final radius = (element.properties['radius'] as num?)?.toDouble() ?? 50.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: radius * 2, height: radius * 2);
            case 'pyramid':
              final baseSize = (element.properties['baseSize'] as num?)?.toDouble() ?? 100.0;
              final height = (element.properties['height'] as num?)?.toDouble() ?? 80.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: baseSize, height: height);
            case 'cylinder':
              final radius = (element.properties['radius'] as num?)?.toDouble() ?? 40.0;
              final height = (element.properties['height'] as num?)?.toDouble() ?? 100.0;
              return Rect.fromCenter(center: Offset(centerX, centerY), width: radius * 2, height: height);
          }
        }
        return null;
        
      default:
        return null;
    }
  }

  @override
  bool shouldRepaint(DrawingCanvasPainter oldDelegate) {
    return elements != oldDelegate.elements ||
           selectedElements != oldDelegate.selectedElements ||
           cameraSettings != oldDelegate.cameraSettings ||
           currentDrawingElement != oldDelegate.currentDrawingElement ||
           userCursors != oldDelegate.userCursors ||
           isCanvasFrozen != oldDelegate.isCanvasFrozen;
  }
}

// ─── HELPER WIDGETS ────────────────────────────────────────────────────────

class _RealtimeSyncIndicator extends StatelessWidget {
  final bool isConnected;
  final int latency;
  final int activeUsers;

  const _RealtimeSyncIndicator({
    required this.isConnected,
    required this.latency,
    required this.activeUsers,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Connection status
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isConnected ? Colors.green : Colors.red,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          
          // Latency
          Text(
            '${latency}ms',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          
          const SizedBox(width: 8),
          
          // Active users
          const Icon(
            Icons.people,
            color: Colors.white,
            size: 12,
          ),
          const SizedBox(width: 2),
          Text(
            '$activeUsers',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}