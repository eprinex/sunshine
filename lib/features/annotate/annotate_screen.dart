import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/interactive_painter.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/features/annotate/grid_painter.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_settings_dialog.dart';
import 'package:sunshine_life_hub/features/annotate/touch_magnifier.dart';
import 'package:sunshine_life_hub/features/annotate/trash_screen.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/realtime_sync_controller.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/user_activity_controller.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/active_users_widget.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/video_call_screen.dart';
import 'package:sunshine_life_hub/features/annotate/canvas_sheet_constants.dart';

class _MeasurementValue {
  final double value;
  final UnitType unit;
  _MeasurementValue(this.value, this.unit);
}


class AnnotateScreen extends ConsumerStatefulWidget {
  final ProjectItem projectItem;
  final bool teamCollaborationMode;
  /// When true, the canvas is view-only: pan/zoom allowed, settings openable
  /// to read notes, but no edits can be made. Lock button is hidden.
  final bool readOnly;
  const AnnotateScreen({
    super.key,
    required this.projectItem,
    this.teamCollaborationMode = false,
    this.readOnly = false,
  });

  @override
  ConsumerState<AnnotateScreen> createState() => _AnnotateScreenState();
}

class _AnnotateScreenState extends ConsumerState<AnnotateScreen>
    with SingleTickerProviderStateMixin {
  late File? _image;
  String? _imageUrl;
  String? _draggingHandle;
  Offset? _lastDragPos;
  DateTime? _lastCenterTapTime; // For double-tap detection on center handle
  String? _lastCenterTapAnnotationId; // Track which annotation was tapped
  Offset? _rotationCenter; // Center of annotation being rotated
  double? _lastRotationAngle; // Last angle during rotation drag
  bool _isEditLocked = false; // Global edit lock — when true, only zoom/pan and read settings
  final GlobalKey _imageKey = GlobalKey();

  // SharedPreferences key for lock state per project
  String get _lockPrefKey => 'edit_locked_${widget.projectItem.id}';

  Size? _imageSize;
  Rect? _imageBounds;
  ui.Image? _uiImage;
  Offset? _currentTouchPosition;
  String? _fittedTeamCanvasProjectId;

  bool get _useTeamSharedSheet =>
      widget.teamCollaborationMode &&
      widget.projectItem.type == ProjectType.canvas;

  Rect? get _coordImageBounds =>
      _useTeamSharedSheet ? teamCanvasSheetRect : _imageBounds;

  Size? get _coordImageSize =>
      _useTeamSharedSheet
          ? const Size(kTeamCanvasSheetSize, kTeamCanvasSheetSize)
          : _imageSize;

  @override
  void didUpdateWidget(covariant AnnotateScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectItem.id != widget.projectItem.id ||
        oldWidget.teamCollaborationMode != widget.teamCollaborationMode ||
        oldWidget.projectItem.type != widget.projectItem.type) {
      _fittedTeamCanvasProjectId = null;
    }
  }

  @override
  void initState() {
    super.initState();
    // If readOnly mode (e.g. team freeze/view-only), start locked and disable toggle
    _isEditLocked = widget.readOnly;
    // Load persisted lock state for this project (only if not readOnly)
    if (!widget.readOnly) {
      _loadLockState();
    }
    // Set project in controller for auto-save
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(annotateControllerProvider.notifier)
          .setProject(
            widget.projectItem,
            loadLocal: !widget.teamCollaborationMode,
            teamSharedCanvas: widget.teamCollaborationMode &&
                widget.projectItem.type == ProjectType.canvas,
          );
      ref.read(annotateControllerProvider.notifier).reloadUnitPreference();
      if (!widget.teamCollaborationMode) {
        ref
            .read(realtimeSyncControllerProvider.notifier)
            .joinProject(widget.projectItem.id);
        ref
            .read(realtimeSyncControllerProvider.notifier)
            .startWatchingDrawing(widget.projectItem.id);
        ref
            .read(userActivityControllerProvider.notifier)
            .joinProject(widget.projectItem.id);
      }
      _updateImageBounds();
    });
    // Load image if this is an image project
    if (widget.projectItem.type == ProjectType.image &&
        widget.projectItem.imagePath != null) {
      final path = widget.projectItem.imagePath!;
      if (path.startsWith('http://') || path.startsWith('https://')) {
        _image = null;
        _imageUrl = path;
      } else {
        _image = File(path);
        _imageUrl = null;
      }
      _loadImageSize();
    } else {
      _image = null;
      _imageUrl = null;
    }
  }

  Future<void> _loadImageSize() async {
    if (_image == null && _imageUrl == null) return;
    try {
      final bytes = _imageUrl != null
          ? (await http.get(Uri.parse(_imageUrl!))).bodyBytes
          : await _image!.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      if (mounted) {
        setState(() {
          _imageSize = Size(img.width.toDouble(), img.height.toDouble());
          _uiImage = img; // Store for magnifier
        });
      }
      codec.dispose();
    } catch (e) {
      debugPrint('Error loading image size: $e');
    }
  }

  Future<void> _loadLockState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final locked = prefs.getBool(_lockPrefKey) ?? false;
      if (mounted && !widget.readOnly) {
        setState(() => _isEditLocked = locked);
      }
    } catch (_) {}
  }

  Future<void> _saveLockState(bool locked) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_lockPrefKey, locked);
    } catch (_) {}
  }

  @override
  void dispose() {
    _uiImage?.dispose();
    super.dispose();
  }

  void _updateImageBounds() {
    final renderBox =
        _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && _imageSize != null) {
      final containerSize = renderBox.size;
      final imageAspect = _imageSize!.width / _imageSize!.height;
      final containerAspect = containerSize.width / containerSize.height;

      Size displaySize;
      Offset offset;

      if (imageAspect > containerAspect) {
        // Image is wider - fit width
        displaySize = Size(
          containerSize.width,
          containerSize.width / imageAspect,
        );
        offset = Offset(0, (containerSize.height - displaySize.height) / 2);
      } else {
        // Image is taller - fit height
        displaySize = Size(
          containerSize.height * imageAspect,
          containerSize.height,
        );
        offset = Offset((containerSize.width - displaySize.width) / 2, 0);
      }

      setState(() {
        _imageBounds = offset & displaySize;
      });
    }
  }

  Offset? _scaleStart;
  Offset _scalePanStart = Offset.zero;
  double _scaleZoomStart = 1.0;
  bool _isMultiTouch = false;
  bool _hasPushedSnapshotForCurrentDrag = false;

  void _onScaleStart(ScaleStartDetails details) {
    final state = ref.read(annotateControllerProvider);
    _scaleStart = details.localFocalPoint;
    _scalePanStart = state.pan;
    _scaleZoomStart = state.zoom;
    _isMultiTouch = details.pointerCount > 1;
    _hasPushedSnapshotForCurrentDrag = false;

    // If multi-touch detected, cancel any in-progress drawing
    if (_isMultiTouch && state.inProgress != null) {
      ref.read(annotateControllerProvider.notifier).cancelStroke();
      setState(() => _currentTouchPosition = null);
      return;
    }

    // Don't start drawing if multi-touch
    if (_isMultiTouch) return;

    // Transform to annotation space
    final annotationPos = _screenToAnnotation(details.localFocalPoint, state);

    // Check for handle interaction — only on ALREADY SELECTED annotation (unless locked)
    // If locked: no dragging at all. If unlocked: must select first, then drag.
    if (!_isEditLocked) {
      final activeAnnotations = state.annotations
          .where((a) => a.deletedAt == null)
          .toList();
      for (final a in activeAnnotations.reversed) {
        // Only allow handle interaction on already-selected annotation, and not if it's locked
        if (!a.selected || a.locked) continue;
        final handle = InteractivePainter.getTappedHandle(
          annotationPos,
          a,
          state.zoom,
        );
        if (handle != null) {
          _draggingHandle = handle;
          _lastDragPos = annotationPos;
          // Store rotation center for rotation handle
          if (handle.startsWith('rotate_')) {
            _rotationCenter = a.center;
            _lastRotationAngle = (annotationPos - a.center).direction;
          }
          setState(
            () => _currentTouchPosition = details.localFocalPoint,
          ); // Show magnifier for handle dragging
          return;
        }
      }
    }

    // Start drawing if tool is selected
    if (state.tool != DrawTool.none) {
      setState(() => _currentTouchPosition = details.localFocalPoint);
      ref.read(annotateControllerProvider.notifier).startStroke(annotationPos);
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final ctrl = ref.read(annotateControllerProvider.notifier);
    final state = ref.read(annotateControllerProvider);

    // Update touch position for magnifier
    if ((state.tool != DrawTool.none && state.inProgress != null) ||
        _draggingHandle != null) {
      setState(() => _currentTouchPosition = details.localFocalPoint);
    }

    // Detect multi-touch (zoom/pan gesture)
    final isCurrentlyMultiTouch = details.pointerCount > 1;
    if (isCurrentlyMultiTouch && !_isMultiTouch) {
      // Multi-touch just started, cancel drawing
      _isMultiTouch = true;
      if (state.inProgress != null) {
        ctrl.cancelStroke();
      }
      _draggingHandle = null;
      setState(() => _currentTouchPosition = null);
      return;
    }
    _isMultiTouch = isCurrentlyMultiTouch;

    // If multi-touch, only do zoom/pan, no drawing
    if (_isMultiTouch) {
      if (details.scale != 1.0) {
        final newZoom = (_scaleZoomStart * details.scale).clamp(0.5, 5.0);
        final focalPoint = details.localFocalPoint;

        // Calculate zoom towards focal point
        final focalInWorld = (focalPoint - state.pan) / state.zoom;
        final newPan = focalPoint - (focalInWorld * newZoom);

        ctrl.setZoom(newZoom);
        ctrl.setPan(newPan);
      } else if (details.focalPointDelta != Offset.zero) {
        ctrl.setPan(state.pan + details.focalPointDelta);
      }
      return;
    }

    // Handle dragging
    if (_draggingHandle != null && _lastDragPos != null) {
      final currentPos = _screenToAnnotation(details.localFocalPoint, state);

      // Center handle — drag starts immediately, no threshold

      final selected = state.annotations.firstWhere(
        (a) => a.selected,
        orElse: () => state.annotations.first,
      );

      if (_draggingHandle == 'center') {
        final delta = currentPos - _lastDragPos!;
        if (delta.distance > 0.01) {
          if (!_hasPushedSnapshotForCurrentDrag) {
            ctrl.pushUndoSnapshot();
            _hasPushedSnapshotForCurrentDrag = true;
          }
          ctrl.moveAnnotation(selected.id, delta);
        }
      } else if (_draggingHandle!.startsWith('point_')) {
        if (!_hasPushedSnapshotForCurrentDrag) {
          ctrl.pushUndoSnapshot();
          _hasPushedSnapshotForCurrentDrag = true;
        }
        final idxStr = _draggingHandle!.split('_').last;
        final idx = int.tryParse(idxStr) ?? 0;
        switch (selected.type) {
          case AnnotationType.rectangle:
            // Rectangle is defined by two opposite corners; recompute with new handle and its opposite
            final rect = Rect.fromPoints(
              selected.points[0],
              selected.points[1],
            );
            late Offset opposite;
            if (idx == 0) {
              opposite = rect.bottomRight;
            } else if (idx == 1) {
              opposite = rect.bottomLeft;
            } else if (idx == 2) {
              opposite = rect.topLeft;
            } else {
              opposite = rect.topRight;
            }
            final newRect = Rect.fromPoints(currentPos, opposite);
            final tl = newRect.topLeft;
            final br = newRect.bottomRight;
            ctrl.updateAnnotationPoints(selected.id, [tl, br]);
            break;
          case AnnotationType.circle:
            // Circle handles: 0=top, 1=right, 2=bottom, 3=left – all control radius
            // Compute new radius from center to currentPos and update edge point (points[1])
            if (selected.points.isNotEmpty) {
              final center = selected.points[0];
              // Keep the edge point at the same angle but new radius distance
              final newRadius = (currentPos - center).distance;
              if (newRadius > 1.0) {
                // Always update points[1] to maintain center-to-edge representation
                final oldEdge = selected.points.length > 1
                    ? selected.points[1]
                    : center + const Offset(50, 0);
                final angle = (oldEdge - center).direction;
                final newEdge =
                    center +
                    Offset(
                      newRadius * math.cos(angle),
                      newRadius * math.sin(angle),
                    );
                ctrl.updateAnnotationPoint(selected.id, 1, newEdge);
              }
            }
            break;
          case AnnotationType.triangle:
          case AnnotationType.polygon:
          case AnnotationType.polyline:
          case AnnotationType.angle:
            if (idx < selected.points.length) {
              ctrl.updateAnnotationPoint(selected.id, idx, currentPos);
            }
            break;
          case AnnotationType.line:
          case AnnotationType.dimension:
          case AnnotationType.dashedLine:
          case AnnotationType.arrow:
            if (idx == 0 || idx == 1) {
              ctrl.updateAnnotationPoint(selected.id, idx, currentPos);
            }
            break;
          case AnnotationType.point:
            // Move the point
            ctrl.updateAnnotationPoint(selected.id, 0, currentPos);
            break;
          case AnnotationType.freehand:
            break;
          case AnnotationType.counter:
            // Counter doesn't have handles - no update
            break;
          case AnnotationType.note:
            // Note behaves like rectangle
            if (idx >= 0 && idx < 4) {
              final rect = Rect.fromPoints(
                selected.points[0],
                selected.points[1],
              );
              late Offset opposite;
              if (idx == 0) {
                opposite = rect.bottomRight;
              } else if (idx == 1) {
                opposite = rect.bottomLeft;
              } else if (idx == 2) {
                opposite = rect.topLeft;
              } else {
                opposite = rect.topRight;
              }
              final newRect = Rect.fromPoints(currentPos, opposite);
              ctrl.updateAnnotationPoints(selected.id, [
                newRect.topLeft,
                newRect.bottomRight,
              ]);
            }
            break;
          case AnnotationType.text:
            // Move the text base point
            ctrl.updateAnnotationPoint(selected.id, 0, currentPos);
            break;
        }
      } else if (_draggingHandle!.startsWith('rotate_') && _rotationCenter != null && _lastRotationAngle != null) {
        // Rotation handle drag — compute angle delta and rotate annotation
        final currentAngle = (currentPos - _rotationCenter!).direction;
        final deltaAngle = currentAngle - _lastRotationAngle!;
        if (deltaAngle.abs() > 0.001) {
          if (!_hasPushedSnapshotForCurrentDrag) {
            ctrl.pushUndoSnapshot();
            _hasPushedSnapshotForCurrentDrag = true;
          }
          ctrl.rotateAnnotation(selected.id, deltaAngle);
          // Update rotation center after rotation (center doesn't change for symmetric rotation)
          _lastRotationAngle = currentAngle;
        }
      }

      _lastDragPos = currentPos;
      return;
    }

    // Two finger zoom/pan
    if (details.scale != 1.0) {
      final newZoom = (_scaleZoomStart * details.scale).clamp(0.5, 5.0);
      ctrl.setZoom(newZoom);

      // Adjust pan to zoom around focal point
      final focalPoint = details.localFocalPoint;
      final scaleDelta = newZoom / _scaleZoomStart;
      final newPan = focalPoint - (focalPoint - _scalePanStart) * scaleDelta;
      ctrl.setPan(newPan);
    } else if (state.tool == DrawTool.none && _draggingHandle == null) {
      // Single finger pan (when no tool selected)
      final delta = details.localFocalPoint - _scaleStart!;
      ctrl.setPan(_scalePanStart + delta);
    } else if (state.tool != DrawTool.none) {
      // Drawing
      final annotationPos = _screenToAnnotation(details.localFocalPoint, state);
      ctrl.updateStroke(annotationPos);
    }
  }

  void _onScaleEnd(ScaleEndDetails details) async {

    _draggingHandle = null;
    _lastDragPos = null;
    _rotationCenter = null;
    _lastRotationAngle = null;
    setState(() => _currentTouchPosition = null); // Hide magnifier

    final state = ref.read(annotateControllerProvider);

    // Center handle tap no longer opens settings — double-tap in _onTapDown does that

    if (state.tool != DrawTool.none && state.inProgress != null) {
      final ctrl = ref.read(annotateControllerProvider.notifier);
      ctrl.endStroke();
      // Open settings for most tools automatically after adding the shape
      final t = state.tool;
      if ({
        DrawTool.line,
        DrawTool.rectangle,
        DrawTool.circle,
        DrawTool.arrow,
        DrawTool.dashedLine,
        DrawTool.dimension,
        DrawTool.triangle,
        DrawTool.polygon,
        DrawTool.polyline,
        DrawTool.angle,
        DrawTool.text,
      }.contains(t)) {
        Future.delayed(const Duration(milliseconds: 50), () {
          if (!mounted) return;
          final s = ref.read(annotateControllerProvider);
          if (s.annotations.isNotEmpty) {
            _showAnnotationSettings(s.annotations.last);
          }
        });
      }

      // Auto-deselect after drawing to prevent accidental modifications during zoom
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          ref.read(annotateControllerProvider.notifier).deselectAll();
        }
      });
    }
  }

  void _onTapDown(TapDownDetails details) {
    final ctrl = ref.read(annotateControllerProvider.notifier);
    final state = ref.read(annotateControllerProvider);
    final annotationPos = _screenToAnnotation(details.localPosition, state);

    final activeAnnotations = state.annotations
        .where((a) => a.deletedAt == null)
        .toList();

    // Check if tapping a handle on any annotation
    for (final a in activeAnnotations.reversed) {
      final handle = InteractivePainter.getTappedHandle(
        annotationPos,
        a,
        state.zoom,
      );
      if (handle != null) {
        if (a.locked) return; // Ignore handle taps for locked annotations
        
        if (!a.selected) {
          // First tap on unselected annotation: select it only, no action
          ctrl.selectAnnotation(a.id);
          _lastCenterTapTime = null;
          _lastCenterTapAnnotationId = null;
          return;
        }
        // Already selected — handle center double-tap for settings
        if (handle == 'center') {
          final now = DateTime.now();
          if (_lastCenterTapTime != null &&
              _lastCenterTapAnnotationId == a.id &&
              now.difference(_lastCenterTapTime!).inMilliseconds < 500) {
            // Double-tap on already-selected annotation center => open settings
            _lastCenterTapTime = null;
            _lastCenterTapAnnotationId = null;
            _showAnnotationSettings(a);
          } else {
            _lastCenterTapTime = now;
            _lastCenterTapAnnotationId = a.id;
          }
          return;
        }
        return;
      }
    }

    // Check if tapping any annotation to select it
    Annotation? tapped;
    for (final a in state.annotations.reversed) {
      if (_isTapOnAnnotation(annotationPos, a, state.zoom)) {
        tapped = a;
        break;
      }
    }

    if (tapped != null) {
      ctrl.selectAnnotation(tapped.id);

      // Show context menu in selection mode
      if (state.selectionMode) {
        _showContextMenu(details.globalPosition, tapped);
      }
    } else {
      ctrl.selectAnnotation(null);
    }
  }

  void _showContextMenu(Offset position, Annotation annotation) {
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      items: [
        PopupMenuItem(
          child: const Row(
            children: [
              Icon(Icons.edit, size: 18),
              SizedBox(width: 8),
              Text('Düzenle'),
            ],
          ),
          onTap: () {
            Future.delayed(
              Duration.zero,
              () => _showAnnotationSettings(annotation),
            );
          },
        ),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(annotation.locked ? Icons.lock_open : Icons.lock, size: 18),
              const SizedBox(width: 8),
              Text(annotation.locked ? 'Kilidi Aç' : 'Kilitle'),
            ],
          ),
          onTap: () {
            ref
                .read(annotateControllerProvider.notifier)
                .toggleLock(annotation.id);
          },
        ),
        PopupMenuItem(
          child: const Row(
            children: [
              Icon(Icons.copy, size: 18),
              SizedBox(width: 8),
              Text('Kopyala'),
            ],
          ),
          onTap: () {
            ref
                .read(annotateControllerProvider.notifier)
                .copyAnnotation(annotation.id);
          },
        ),
        PopupMenuItem(
          child: const Row(
            children: [
              Icon(Icons.delete, size: 18, color: Colors.red),
              SizedBox(width: 8),
              Text('Sil', style: TextStyle(color: Colors.red)),
            ],
          ),
          onTap: () {
            ref
                .read(annotateControllerProvider.notifier)
                .softDeleteAnnotation(annotation.id);
          },
        ),
      ],
    );
  }

  IconData _getToolIcon(DrawTool tool) {
    switch (tool) {
      case DrawTool.freehand:
        return Icons.draw;
      case DrawTool.line:
        return Icons.remove;
      case DrawTool.rectangle:
        return Icons.crop_square;
      case DrawTool.circle:
        return Icons.circle_outlined;
      case DrawTool.triangle:
        return Icons.change_history;
      case DrawTool.arrow:
        return Icons.arrow_forward;
      case DrawTool.dashedLine:
        return Icons.more_horiz;
      case DrawTool.polygon:
        return Icons.hexagon_outlined;
      case DrawTool.dimension:
        return Icons.straighten;
      case DrawTool.polyline:
        return Icons.timeline;
      case DrawTool.point:
        return Icons.circle;
      case DrawTool.angle:
        return Icons.architecture;
      case DrawTool.text:
        return Icons.text_fields;
      case DrawTool.counter:
        return Icons.pin_drop;
      case DrawTool.note:
        return Icons.note;
      case DrawTool.none:
        return Icons.block;
    }
  }

  Offset _screenToAnnotation(Offset screenPos, AnnotateState state) {
    final b = _coordImageBounds;
    if (b == null) {
      return (screenPos - state.pan) / state.zoom;
    }

    // Transform screen pos to image space
    final transformedPos = (screenPos - state.pan) / state.zoom;

    // Convert to normalized coordinates (0-1) relative to image bounds
    final normalizedX =
        (transformedPos.dx - b.left) / b.width;
    final normalizedY =
        (transformedPos.dy - b.top) / b.height;

    // Store as normalized coordinates (0-1000 for precision)
    return Offset(normalizedX * 1000, normalizedY * 1000);
  }

  // ignore: unused_element
  Offset _annotationToScreen(Offset annotationPos, AnnotateState state) {
    final b = _coordImageBounds;
    if (b == null) {
      return annotationPos * state.zoom + state.pan;
    }

    // Convert from normalized (0-1000) to actual position
    final normalizedX = annotationPos.dx / 1000;
    final normalizedY = annotationPos.dy / 1000;

    // Map to current image bounds
    final imageX = b.left + normalizedX * b.width;
    final imageY = b.top + normalizedY * b.height;

    // Apply zoom and pan
    return Offset(imageX, imageY) * state.zoom + state.pan;
  }

  double _pointToLineDistance(Offset point, Offset lineStart, Offset lineEnd) {
    final dx = lineEnd.dx - lineStart.dx;
    final dy = lineEnd.dy - lineStart.dy;
    final lengthSquared = dx * dx + dy * dy;

    if (lengthSquared == 0) {
      return (point - lineStart).distance;
    }

    final t =
        ((point.dx - lineStart.dx) * dx + (point.dy - lineStart.dy) * dy) /
        lengthSquared;
    final tClamped = t.clamp(0.0, 1.0);
    final projection = Offset(
      lineStart.dx + tClamped * dx,
      lineStart.dy + tClamped * dy,
    );

    return (point - projection).distance;
  }

  bool _isTapOnAnnotation(Offset pos, Annotation a, double zoom) {
    final tol = 18.0 / zoom;
    switch (a.type) {
      case AnnotationType.line:
      case AnnotationType.dimension:
      case AnnotationType.dashedLine:
      case AnnotationType.arrow:
        if (a.points.length < 2) return false;
        return _pointToLineDistance(pos, a.points[0], a.points[1]) < tol;
      case AnnotationType.rectangle:
        if (a.points.length < 2) return false;
        final rect = Rect.fromPoints(a.points[0], a.points[1]);
        final r = Rect.fromLTRB(
          math.min(rect.left, rect.right),
          math.min(rect.top, rect.bottom),
          math.max(rect.left, rect.right),
          math.max(rect.top, rect.bottom),
        );
        if (r.inflate(tol).contains(pos)) {
          // near edges
          final d1 = _pointToLineDistance(pos, r.topLeft, r.topRight);
          final d2 = _pointToLineDistance(pos, r.topRight, r.bottomRight);
          final d3 = _pointToLineDistance(pos, r.bottomRight, r.bottomLeft);
          final d4 = _pointToLineDistance(pos, r.bottomLeft, r.topLeft);
          return [d1, d2, d3, d4].any((d) => d < tol) || r.contains(pos);
        }
        return false;
      case AnnotationType.circle:
        if (a.points.length < 2) return false;
        final c = a.points[0];
        final r = (a.points[1] - c).distance;
        final d = (pos - c).distance;
        return (d - r).abs() < tol || d < r; // on ring or inside
      case AnnotationType.triangle:
      case AnnotationType.polygon:
        if (a.points.length < 3) return false;
        // near any edge
        for (int i = 0; i < a.points.length; i++) {
          final j = (i + 1) % a.points.length;
          if (_pointToLineDistance(pos, a.points[i], a.points[j]) < tol) {
            return true;
          }
        }
        // basic inside test (winding not required here)
        return Rect.fromPoints(
          a.points.reduce(
            (p, q) => Offset(math.min(p.dx, q.dx), math.min(p.dy, q.dy)),
          ),
          a.points.reduce(
            (p, q) => Offset(math.max(p.dx, q.dx), math.max(p.dy, q.dy)),
          ),
        ).inflate(tol).contains(pos);
      case AnnotationType.polyline:
        if (a.points.length < 2) return false;
        for (int i = 0; i < a.points.length - 1; i++) {
          if (_pointToLineDistance(pos, a.points[i], a.points[i + 1]) < tol) {
            return true;
          }
        }
        return false;
      case AnnotationType.point:
        if (a.points.isEmpty) return false;
        return (pos - a.points[0]).distance < tol;
      case AnnotationType.angle:
        if (a.points.length < 3) return false;
        return _pointToLineDistance(pos, a.points[1], a.points[0]) < tol ||
            _pointToLineDistance(pos, a.points[1], a.points[2]) < tol;
      case AnnotationType.freehand:
        // near any segment of the path
        if (a.points.length < 2) return false;
        for (int i = 0; i < a.points.length - 1; i++) {
          if (_pointToLineDistance(pos, a.points[i], a.points[i + 1]) < tol) {
            return true;
          }
        }
        return false;
      case AnnotationType.counter:
        if (a.points.isEmpty) return false;
        // Counter symbol hitbox
        final base = a.points[0];
        return (pos - base).distance < 25 / zoom;
      case AnnotationType.note:
        if (a.points.length < 2) return false;
        // Note box hitbox
        final rect = Rect.fromPoints(a.points[0], a.points[1]);
        return rect.inflate(tol).contains(pos);
      case AnnotationType.text:
        if (a.points.isEmpty) return false;
        // simple hitbox around base point
        final base = a.points[0];
        return (pos - base).distance < 30 / zoom;
    }
  }

  void _showAnnotationSettings(Annotation annotation) async {
    final result = await showModalBottomSheet<AnnotationSettingsResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AnnotationSettingsDialog(
        annotation: annotation,
        readOnly: _isEditLocked, // view-only when locked (team freeze or manual lock)
      ),
    );

    // If readOnly or locked, ignore any result (no save)
    if (result == null || !mounted || _isEditLocked) return;

    final ctrl = ref.read(annotateControllerProvider.notifier);

    // Prepare label text based on type
    String? labelText;
    if (annotation.type == AnnotationType.text) {
      labelText = null; // Text annotations don't have measurement labels
    } else if (result.value > 0) {
      labelText =
          '${result.value.toStringAsFixed(result.value < 10 ? 2 : 1)} ${result.unit.label}';
    }

    ctrl.pushUndoSnapshot();

    ctrl.updateAnnotation(
      id: annotation.id,
      name: result.name.trim().isEmpty ? null : result.name.trim(),
      description: result.description.trim().isEmpty
          ? null
          : result.description.trim(),
      label: labelText,
      unit: result.unit,
      colorValue: result.color.toARGB32(),
      strokeWidth: result.strokeWidth,
      showHandles: result.showHandles,
      labelPlacement: result.placement,
      rotation: annotation.type == AnnotationType.text
          ? result.rotation
          : null,
      labelColor: result.labelColor.toARGB32(),
      labelFontSize: result.labelFontSize,
      labelBoxOpacity: result.labelBoxOpacity,
      labelBoxColor: result.labelBoxColor.toARGB32(),
      labelBoxPadding: result.labelBoxPadding,
      labelSeparate: result.labelSeparate,
      measurementPlacement: result.measurementPlacement,
      arrowStartStyle: result.arrowStartStyle,
      arrowEndStyle: result.arrowEndStyle,
      triangleSubtype: result.triangleSubtype,
      quadrilateralSubtype: result.quadrilateralSubtype,
      polygonSubtype: result.polygonSubtype,
      angle1Measurement: result.angle1Measurement,
      angle2Measurement: result.angle2Measurement,
      angle3Measurement: result.angle3Measurement,
      side1Measurement: result.side1Measurement,
      side2Measurement: result.side2Measurement,
      side3Measurement: result.side3Measurement,
      side4Measurement: result.side4Measurement,
      radiusMeasurement: result.radiusMeasurement,
      diameterMeasurement: result.diameterMeasurement,
      showRadius: result.showRadius,
      showCircumference: result.showCircumference,
      showArea: result.showArea,
    );

    // Hide handles after save if showHandles is false
    if (!result.showHandles) {
      ref.read(annotateControllerProvider.notifier).deselectAll();
    }
  }


  // ignore: unused_element
  Future<void> _promptManualValueForAnnotation(Annotation annotation) async {
    final valueController = TextEditingController(
      text: annotation.label?.split(' ').firstOrNull ?? '',
    );
    UnitType selectedUnit = UnitType.cm;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final result = await showDialog<_MeasurementValue?>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Ölçüm Değerini Düzenle'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: valueController,
                    autofocus: !isLandscape,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Değer',
                      hintText: 'Örn: 150',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButton<UnitType>(
                    value: selectedUnit,
                    isExpanded: true,
                    items: UnitType.values
                        .map(
                          (u) =>
                              DropdownMenuItem(value: u, child: Text(u.label)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedUnit = v);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final val = double.tryParse(valueController.text);
                    if (val != null && val > 0) {
                      Navigator.pop(
                        context,
                        _MeasurementValue(val, selectedUnit),
                      );
                    }
                  },
                  child: const Text('Tamam'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null && mounted) {
      final ctrl = ref.read(annotateControllerProvider.notifier);
      ctrl.updateAnnotationLabel(
        annotation,
        '${result.value.toStringAsFixed(1)} ${result.unit.label}',
      );
    }
  }

  // ignore: unused_element
  Future<void> _promptManualValue() async {
    final state = ref.read(annotateControllerProvider);
    if (state.annotations.isEmpty) return;

    final lastAnnotation = state.annotations.last;
    final result = await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AnnotationSettingsDialog(annotation: lastAnnotation),
    );

    if (result != null && mounted) {
      final ctrl = ref.read(annotateControllerProvider.notifier);
      final updated = lastAnnotation.copyWith(
        name: result.name,
        description: result.description,
        label: '${result.value.toStringAsFixed(1)} ${result.unit.label}',
        unit: result.unit,
        colorValue: result.color.value,
        strokeWidth: result.strokeWidth,
      );

      ctrl.updateLastAnnotation(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(annotateControllerProvider);
    final ctrl = ref.read(annotateControllerProvider.notifier);
    // Riverpod: listen inside build
    ref.listen<AnnotateState>(annotateControllerProvider, (prev, next) {
      if (next.calibrating &&
          next.calibPoints != null &&
          prev?.calibPoints != next.calibPoints) {
        _promptCalibration(next);
      }
    });
    final isConnected = ref.watch(connectionStatusProvider);

    return Scaffold(
      appBar: widget.teamCollaborationMode ? null : AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: isConnected ? Colors.green : Colors.red,
                shape: BoxShape.circle,
              ),
            ),
            Flexible(
              child: Text(widget.projectItem.name, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          // Lock button: hidden in readOnly mode (replaced by info icon), toggleable in normal mode
          if (widget.readOnly)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.lock, color: Colors.red, size: 20),
            )
          else
            IconButton(
              tooltip: _isEditLocked ? 'Kilitli — dokunş/kaydırma yapılabilir, düzenleme kapalı' : 'Kilitsiz — düzenleme açık',
              onPressed: () {
                final newLocked = !_isEditLocked;
                setState(() => _isEditLocked = newLocked);
                _saveLockState(newLocked);
              },
              icon: Icon(
                _isEditLocked ? Icons.lock : Icons.lock_open,
                color: _isEditLocked ? Colors.orange : null,
              ),
            ),
          const ActiveUsersAvatarBar(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Video Konferans',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const VideoCallScreen()));
            },
            icon: const Icon(Icons.videocam_outlined),
          ),
          IconButton(
            tooltip: 'Geri Al',
            onPressed: state.undoStack.isNotEmpty ? ctrl.undo : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'İleri Al',
            onPressed: state.redoStack.isNotEmpty ? ctrl.redo : null,
            icon: const Icon(Icons.redo),
          ),
          IconButton(
            tooltip: 'Çöp Kutusu',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TrashScreen(projectItem: widget.projectItem),
                ),
              );
            },
            icon: const Icon(Icons.delete_outline),
          ),
          if (state.selectedAnnotationId != null)
            IconButton(
              tooltip: 'Seçili Ölçümü Sil',
              onPressed: () =>
                  ctrl.softDeleteAnnotation(state.selectedAnnotationId!),
              icon: const Icon(Icons.delete, color: Colors.red),
            ),
        ],
      ),
      body: _buildCanvas(state, ctrl),
    );
  }

  Widget _buildCanvas(AnnotateState state, AnnotateController ctrl) {
    final colors = [
      0xFFF59E0B,
      0xFFFB923C,
      0xFFFDBA74,
      0xFF3B82F6,
      0xFF10B981,
      0xFFEF4444,
    ];
    // Auto-hide toolbar when drawing - use state.toolbarExpanded
    final shouldShowToolbar = state.inProgress == null && state.toolbarExpanded;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_useTeamSharedSheet) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_fittedTeamCanvasProjectId == widget.projectItem.id) return;
            _fittedTeamCanvasProjectId = widget.projectItem.id;
            ref.read(annotateControllerProvider.notifier).fitTeamCanvasToViewport(
                  Size(constraints.maxWidth, constraints.maxHeight),
                );
          });
        }
        return Stack(
      fit: StackFit.expand,
      children: [
        // Background layer
        if (_image != null || _imageUrl != null)
          Positioned.fill(
            key: _imageKey,
            child: Transform(
              transform: Matrix4.identity()
                ..translateByDouble(state.pan.dx, state.pan.dy, 0, 1)
                ..scaleByDouble(state.zoom, state.zoom, 1, 1),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _updateImageBounds(),
                  );
                  final errorWidget = Container(
                      color: Colors.grey.shade100,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.broken_image,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Resim yüklenemedi',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    );
                  if (_imageUrl != null) {
                    return Image.network(
                      _imageUrl!,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              const Text('Resim yükleniyor...'),
                            ],
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => errorWidget,
                    );
                  }
                  return Image.file(
                    _image!,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => errorWidget,
                  );
                },
              ),
            ),
          )
        else if (_useTeamSharedSheet)
          Positioned.fill(
            child: Transform(
              transform: Matrix4.identity()
                ..translateByDouble(state.pan.dx, state.pan.dy, 0, 1)
                ..scaleByDouble(state.zoom, state.zoom, 1, 1),
              child: CustomPaint(
                painter: TeamSheetGridPainter(
                  sheetW: kTeamCanvasSheetSize,
                  sheetH: kTeamCanvasSheetSize,
                  step: 32,
                  isDark:
                      Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
          )
        else
          Positioned.fill(
            child: Transform(
              transform: Matrix4.identity()
                ..translateByDouble(state.pan.dx, state.pan.dy, 0, 1)
                ..scaleByDouble(state.zoom, state.zoom, 1, 1),
              child: CustomPaint(
                painter: GridBackground(
                  step: 32,
                  isDark: Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
          ),
        // Interactive annotations layer
        Positioned.fill(
          child: RepaintBoundary(
            child: GestureDetector(
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              onTapDown: _onTapDown,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: InteractivePainter(
                    annotations: state.annotations,
                    inProgress: state.inProgress,
                    unitsPerPixel: state.unitsPerPixel,
                    unit: state.unit,
                    pan: state.pan,
                    zoom: state.zoom,
                    imageBounds: _coordImageBounds,
                    imageSize: _coordImageSize,
                  ),
                ),
              ),
            ),
          ),
        ),
        // Touch Magnifier - shown during drawing or handle dragging
        if (_currentTouchPosition != null &&
            ((state.inProgress != null && state.tool != DrawTool.none) ||
                _draggingHandle != null))
          TouchMagnifier(
            touchPosition: _currentTouchPosition!,
            image: _uiImage,
            canvasSize: MediaQuery.of(context).size,
            pan: state.pan,
            zoom: state.zoom,
            imageBounds: _coordImageBounds,
            imageSize: _coordImageSize,
            annotations: state.annotations,
            showGrid: state.showGrid || widget.projectItem.type == ProjectType.canvas,
            gridStep: widget.teamCollaborationMode ? 32 : 30,
          ),
        // Mini Toolbar - collapsed state with sun + last tool
        if (!state.toolbarExpanded && state.inProgress == null)
          Positioned(
            left: 16,
            bottom: 32,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Sun icon - toggle toolbar
                FloatingActionButton(
                  mini: true,
                  heroTag: 'sun_toggle',
                  onPressed: () => ref
                      .read(annotateControllerProvider.notifier)
                      .expandToolbar(),
                  backgroundColor: const Color(0xFFF59E0B),
                  child: const Icon(
                    Icons.wb_sunny,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                // Last selected tool icon - quick reselect
                if (state.lastSelectedTool != null) ...[
                  const SizedBox(width: 8),
                  FloatingActionButton(
                    mini: true,
                    heroTag: 'last_tool',
                    onPressed: () => ref
                        .read(annotateControllerProvider.notifier)
                        .selectLastTool(),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    child: Icon(
                      _getToolIcon(state.lastSelectedTool!),
                      color: const Color(0xFFF59E0B),
                      size: 20,
                    ),
                  ),
                ],
              ],
            ),
          ),
        // Toolbar
        if (shouldShowToolbar)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: 0.95),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header with hide button
                    Row(
                      children: [
                        const Icon(
                          Icons.brush,
                          size: 18,
                          color: Color(0xFFF59E0B),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          state.selectionMode ? 'Seçim Modu' : 'Ölçüm Araçları',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (state.selectionMode &&
                            state.selectedAnnotationIds.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${state.selectedAnnotationIds.length} seçili',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        // Selection mode toggle
                        IconButton(
                          icon: Icon(
                            state.selectionMode
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            color: state.selectionMode
                                ? const Color(0xFFF59E0B)
                                : null,
                          ),
                          tooltip: state.selectionMode
                              ? 'Seçim Modunu Kapat'
                              : 'Seçim Modu',
                          onPressed: () => ref
                              .read(annotateControllerProvider.notifier)
                              .toggleSelectionMode(),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(8),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.wb_sunny,
                            color: Color(0xFFF59E0B),
                          ),
                          tooltip: 'Araçları Gizle',
                          onPressed: () => ref
                              .read(annotateControllerProvider.notifier)
                              .collapseToolbar(),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(8),
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    // Show selection mode info or tools
                    if (state.selectionMode) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            'Bir ölçüme dokunarak seçin ve işlem yapın',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                        ),
                      ),
                    ] else ...[
                      // First row of tools
                      Row(
                        children: [
                          _ToolButton(
                            icon: Icons.gesture,
                            selected: state.tool == DrawTool.freehand,
                            label: 'Serbest',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.freehand
                                  ? DrawTool.none
                                  : DrawTool.freehand,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.show_chart,
                            selected: state.tool == DrawTool.line,
                            label: 'Çizgi',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.line
                                  ? DrawTool.none
                                  : DrawTool.line,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.crop_square,
                            selected: state.tool == DrawTool.rectangle,
                            label: 'Kare',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.rectangle
                                  ? DrawTool.none
                                  : DrawTool.rectangle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.circle_outlined,
                            selected: state.tool == DrawTool.circle,
                            label: 'Daire',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.circle
                                  ? DrawTool.none
                                  : DrawTool.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.arrow_forward,
                            selected: state.tool == DrawTool.arrow,
                            label: 'Ok',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.arrow
                                  ? DrawTool.none
                                  : DrawTool.arrow,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Second row of tools
                      Row(
                        children: [
                          _ToolButton(
                            icon: Icons.change_history,
                            selected: state.tool == DrawTool.triangle,
                            label: 'Üçgen',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.triangle
                                  ? DrawTool.none
                                  : DrawTool.triangle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.horizontal_rule,
                            selected: state.tool == DrawTool.dashedLine,
                            label: 'Kesikli',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.dashedLine
                                  ? DrawTool.none
                                  : DrawTool.dashedLine,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.straighten,
                            selected: state.tool == DrawTool.dimension,
                            label: 'Ölçü',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.dimension
                                  ? DrawTool.none
                                  : DrawTool.dimension,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Third row of tools (new tools)
                      Row(
                        children: [
                          _ToolButton(
                            icon: Icons.timeline,
                            selected: state.tool == DrawTool.polyline,
                            label: 'Çizgiler',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.polyline
                                  ? DrawTool.none
                                  : DrawTool.polyline,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.circle,
                            selected: state.tool == DrawTool.point,
                            label: 'Nokta',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.point
                                  ? DrawTool.none
                                  : DrawTool.point,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.architecture,
                            selected: state.tool == DrawTool.angle,
                            label: 'Açı',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.angle
                                  ? DrawTool.none
                                  : DrawTool.angle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.text_fields,
                            selected: state.tool == DrawTool.text,
                            label: 'Metin',
                            onTap: () => ctrl.selectTool(
                              state.tool == DrawTool.text
                                  ? DrawTool.none
                                  : DrawTool.text,
                            ),
                          ),
                          const Spacer(),
                          if (state.unitsPerPixel != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                '1px = ${state.unitsPerPixel!.toStringAsFixed(3)} ${state.unit.label}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          SizedBox(
                            height: 36,
                            child: ListView.separated(
                              shrinkWrap: true,
                              scrollDirection: Axis.horizontal,
                              itemBuilder: (c, i) {
                                final cv = colors[i];
                                final sel = state.colorValue == cv;
                                return GestureDetector(
                                  onTap: () => ctrl.setColor(cv),
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(cv),
                                      border: Border.all(
                                        color: sel
                                            ? Colors.black
                                            : Colors.black26,
                                        width: sel ? 2 : 1,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemCount: colors.length,
                            ),
                          ),
                        ],
                      ),
                      if (!state.selectionMode)
                        Row(
                          children: [
                            const Icon(Icons.format_size),
                            Expanded(
                              child: Slider(
                                value: state.strokeWidth,
                                min: 1,
                                max: 12,
                                onChanged: ctrl.setStrokeWidth,
                              ),
                            ),
                            Text(state.strokeWidth.toStringAsFixed(0)),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
      },
    );
  }

  Future<void> _promptCalibration(AnnotateState s) async {
    final ctrl = ref.read(annotateControllerProvider.notifier);
    final input = TextEditingController();
    UnitType selected = s.unit;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Referans uzunluğu girin'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: input,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Uzunluk'),
              ),
              const SizedBox(height: 8),
              DropdownButton<UnitType>(
                value: selected,
                items: UnitType.values
                    .map(
                      (u) => DropdownMenuItem(value: u, child: Text(u.label)),
                    )
                    .toList(),
                onChanged: (u) {
                  if (u == null) return;
                  setState(() => selected = u);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Uygula'),
            ),
          ],
        );
      },
    );
    if (ok == true) {
      final v = double.tryParse(input.text.replaceAll(',', '.'));
      if (v != null && v > 0) {
        ctrl.finalizeCalibration(lengthInUnits: v, unit: selected);
      } else {
        messenger?.showSnackBar(
          const SnackBar(content: Text('Geçersiz uzunluk')),
        );
      }
    }
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final String? label;
  const _ToolButton({
    required this.icon,
    required this.selected,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: selected
              ? cs.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          border: Border.all(
            color: selected ? cs.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            if (label != null) ...[
              const SizedBox(height: 2),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
