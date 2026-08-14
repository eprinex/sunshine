import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/perspective_circle_geom.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/interactive_painter.dart';
import 'package:sunshine_life_hub/features/annotate/services/pdf_page_renderer.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/features/annotate/grid_painter.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_settings_dialog.dart';
import 'package:sunshine_life_hub/features/annotate/touch_magnifier.dart';
import 'package:sunshine_life_hub/features/annotate/trash_screen.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/realtime_sync_controller.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/user_activity_controller.dart';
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
  DateTime? _lastNoteTapTime; // For double-tap detection on note box/body
  String? _lastNoteTapAnnotationId; // Track which note annotation was tapped
  bool _isEditLocked = false; // Global edit lock — when true, only zoom/pan and read settings
  final GlobalKey _imageKey = GlobalKey();

  // SharedPreferences key for lock state per project
  String get _lockPrefKey => 'edit_locked_${widget.projectItem.id}';

  bool get _interactionLocked => _isEditLocked || widget.readOnly;

  void _selectTool(AnnotateController ctrl, DrawTool tool, DrawTool current) {
    if (_interactionLocked) return;
    ctrl.selectTool(current == tool ? DrawTool.none : tool);
  }

  Size? _imageSize;
  Rect? _imageBounds;
  ui.Image? _uiImage;
  Offset? _currentTouchPosition;
  String? _fittedTeamCanvasProjectId;
  // Rendered page images for multi-page PDF projects: pdfPageIndex -> local path.
  final Map<int, String> _pageImageCache = {};
  bool _renderingPage = false;

  /// Ordered PDF page indices for this project (single entry for non-multi-page).
  List<int> get _pdfPages => widget.projectItem.type == ProjectType.pdf
      ? widget.projectItem.effectivePdfPages
      : const [0];

  bool get _useTeamSharedSheet =>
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
    if (oldWidget.readOnly != widget.readOnly || widget.teamCollaborationMode) {
      _isEditLocked = widget.readOnly;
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
            teamSharedCanvas: widget.projectItem.type == ProjectType.canvas,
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
    // Load image if this is an image or PDF (rendered page) project
    if ((widget.projectItem.type == ProjectType.image ||
            widget.projectItem.type == ProjectType.pdf) &&
        widget.projectItem.imagePath != null) {
      final path = widget.projectItem.imagePath!;
      if (path.startsWith('http://') || path.startsWith('https://')) {
        _image = null;
        _imageUrl = path;
      } else {
        _image = File(path);
        _imageUrl = null;
        // Seed the page cache with the pre-rendered first page so navigating
        // back to it does not require re-rendering from the PDF.
        if (widget.projectItem.type == ProjectType.pdf) {
          _pageImageCache[widget.projectItem.pdfPageIndex ??
              (_pdfPages.isNotEmpty ? _pdfPages.first : 0)] = path;
        }
      }
      _loadImageSize();
    } else {
      _image = null;
      _imageUrl = null;
    }
  }

  /// Loads/renders the background image for [pageIndex] of a PDF project and
  /// swaps it in. Pages are rendered lazily from the raw PDF and cached.
  Future<void> _loadPageImage(int pageIndex) async {
    final item = widget.projectItem;
    if (item.type != ProjectType.pdf) return;

    String? path = _pageImageCache[pageIndex];
    if (path == null) {
      final pdfPath = item.pdfPath;
      if (pdfPath == null) return;
      final pdfFile = File(pdfPath);
      if (!await pdfFile.exists()) return;
      if (_renderingPage) return;
      if (mounted) setState(() => _renderingPage = true);
      try {
        final render = await PdfPageRenderer.renderPage(
          pdfFile: pdfFile,
          pageIndex: pageIndex,
          knownPageCount: item.pdfPageCount,
          copySource: false,
        );
        path = render.imagePath;
        _pageImageCache[pageIndex] = path;
      } catch (e) {
        debugPrint('PDF page render failed (page $pageIndex): $e');
      } finally {
        if (mounted) setState(() => _renderingPage = false);
      }
    }
    if (path == null || !mounted) return;
    final previous = _uiImage;
    setState(() {
      _image = File(path!);
      _imageUrl = null;
      _imageSize = null;
      _uiImage = null;
    });
    previous?.dispose();
    await _loadImageSize();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateImageBounds());
  }

  Widget _buildPdfPageBar(AnnotateState state) {
    final pages = _pdfPages;
    if (widget.projectItem.type != ProjectType.pdf || pages.length <= 1) {
      return const SizedBox.shrink();
    }
    var pos = pages.indexOf(state.currentPageIndex);
    if (pos < 0) pos = 0;
    final canPrev = pos > 0 && !_renderingPage;
    final canNext = pos < pages.length - 1 && !_renderingPage;
    final ctrl = ref.read(annotateControllerProvider.notifier);

    return Positioned(
      top: 12,
      left: 0,
      right: 0,
      child: Center(
        child: Material(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Önceki sayfa',
                  color: Colors.white,
                  disabledColor: Colors.white24,
                  icon: const Icon(Icons.chevron_left),
                  onPressed:
                      canPrev ? () => ctrl.setCurrentPage(pages[pos - 1]) : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _renderingPage
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Sayfa ${pos + 1} / ${pages.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
                IconButton(
                  tooltip: 'Sonraki sayfa',
                  color: Colors.white,
                  disabledColor: Colors.white24,
                  icon: const Icon(Icons.chevron_right),
                  onPressed:
                      canNext ? () => ctrl.setCurrentPage(pages[pos + 1]) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
      if (widget.teamCollaborationMode) {
        setState(() => _isEditLocked = widget.readOnly);
        return;
      }
      final storage = AnnotationStorageService();
      final locked = await storage.loadEditLocked(widget.projectItem.id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_lockPrefKey, locked);
      if (mounted && !widget.readOnly) {
        setState(() => _isEditLocked = locked);
      }
    } catch (_) {}
  }

  Future<void> _saveLockState(bool locked) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_lockPrefKey, locked);
      await ref.read(annotateControllerProvider.notifier).setEditLocked(locked);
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

    // Check for handle interaction — only in selection/pan mode (DrawTool.none) and if not locked
    if (state.tool == DrawTool.none && !_interactionLocked) {
      final activeAnnotations = state.annotations
          .where((a) =>
              a.deletedAt == null && a.pageIndex == state.currentPageIndex)
          .toList();
      for (final a in activeAnnotations.reversed) {
        // Only allow handle interaction on already-selected annotation, and not if it's locked
        if (!a.selected || a.locked) continue;
        final handle = InteractivePainter.getTappedHandle(
          details.localFocalPoint,
          a,
          state.zoom,
          state.pan,
          _coordImageBounds,
        );
        if (handle != null) {
          // Point/axis drag must not look like a center double-tap.
          if (handle.startsWith('point_')) {
            _lastCenterTapTime = null;
            _lastCenterTapAnnotationId = null;
          } else if (handle == 'center') {
            final now = DateTime.now();
            if (_lastCenterTapTime != null &&
                _lastCenterTapAnnotationId == a.id &&
                now.difference(_lastCenterTapTime!).inMilliseconds < 400) {
              // Quick second press on true center → settings (not a corner grab).
              _lastCenterTapTime = null;
              _lastCenterTapAnnotationId = null;
              _draggingHandle = null;
              _showAnnotationSettings(a);
              return;
            }
            _lastCenterTapTime = now;
            _lastCenterTapAnnotationId = a.id;
          }
          _draggingHandle = handle;
          _lastDragPos = annotationPos;
          setState(() => _currentTouchPosition = details.localFocalPoint);
          return;
        }
      }
    }

    // Start drawing if tool is selected and not locked
    if (!_interactionLocked && state.tool != DrawTool.none) {
      // Auto deselect selected annotation when starting a new drawing
      if (state.selectedAnnotationId != null) {
        ref.read(annotateControllerProvider.notifier).selectAnnotation(null);
      }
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

    if (_interactionLocked) {
      if (state.inProgress != null) {
        ctrl.cancelStroke();
      }
      if (_draggingHandle != null) {
        _draggingHandle = null;
        _lastDragPos = null;
      }
    }

    // If multi-touch, only do zoom/pan, no drawing
    if (_isMultiTouch) {
      if (details.scale != 1.0) {
        final newZoom = (_scaleZoomStart * details.scale).clamp(0.0001, 50.0);
        final focalPoint = details.localFocalPoint;
        // Consistent world-space formula (same as single-touch path)
        final focalInWorld = (focalPoint - _scalePanStart) / _scaleZoomStart;
        final newPan = focalPoint - (focalInWorld * newZoom);
        ctrl.setZoom(newZoom);
        ctrl.setPan(newPan);
      } else if (details.focalPointDelta != Offset.zero) {
        ctrl.setPan(state.pan + details.focalPointDelta);
      }
      return;
    }


    // Handle dragging
    if (!_interactionLocked && _draggingHandle != null && _lastDragPos != null) {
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
      } else if (_draggingHandle!.startsWith('point_') || _draggingHandle!.startsWith('note_resize_')) {
        if (!_hasPushedSnapshotForCurrentDrag) {
          ctrl.pushUndoSnapshot();
          _hasPushedSnapshotForCurrentDrag = true;
        }
        final idxStr = _draggingHandle!.split('_').last;
        final idx = int.tryParse(idxStr) ?? 0;
        switch (selected.type) {
          case AnnotationType.circle:
            if (selected.perspectiveCircle && selected.points.length >= 3) {
              // Axis handles: 0=major+, 1=major-, 2=minor+, 3=minor-
              // Opposite ends must keep majorEnd/minorEnd on the + side so
              // the dragged handle index stays under the finger.
              final center = selected.points[0];
              final minorLen = (selected.points[2] - center).distance;
              Offset mirror(Offset p) =>
                  Offset(2 * center.dx - p.dx, 2 * center.dy - p.dy);
              if (idx == 0) {
                ctrl.updateAnnotationPoints(
                  selected.id,
                  PerspectiveCircleGeom.withMajor(center, currentPos, minorLen),
                );
              } else if (idx == 1) {
                ctrl.updateAnnotationPoints(
                  selected.id,
                  PerspectiveCircleGeom.withMajor(
                    center,
                    mirror(currentPos),
                    minorLen,
                  ),
                );
              } else if (idx == 2) {
                ctrl.updateAnnotationPoints(
                  selected.id,
                  PerspectiveCircleGeom.withMinor(
                    center,
                    selected.points[1],
                    currentPos,
                  ),
                );
              } else if (idx == 3) {
                ctrl.updateAnnotationPoints(
                  selected.id,
                  PerspectiveCircleGeom.withMinor(
                    center,
                    selected.points[1],
                    mirror(currentPos),
                  ),
                );
              }
            } else if (selected.points.isNotEmpty) {
              final center = selected.points[0];
              final newRadius = (currentPos - center).distance;
              if (newRadius > 1.0) {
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
          case AnnotationType.rectangle:
            if (selected.perspectiveCircle && selected.points.length >= 4) {
              if (idx < selected.points.length) {
                ctrl.updateAnnotationPoint(selected.id, idx, currentPos);
              }
            } else if (selected.points.length >= 2) {
              final rect = Rect.fromPoints(selected.points[0], selected.points[1]);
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
              ctrl.updateAnnotationPoints(
                selected.id,
                [newRect.topLeft, newRect.bottomRight],
              );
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
            // Note resize: move tip (points[1]) for center, resize box for resize handles
            if (_draggingHandle == 'center') {
              // Already handled above by moveAnnotation
            } else {
              final canvasWidth = _coordImageSize?.width ?? 1000.0;
              final canvasHeight = _coordImageSize?.height ?? 1000.0;
              final scaleFactorX = canvasWidth / 1000.0;
              final scaleFactorY = canvasHeight / 1000.0;

              if (_draggingHandle == 'note_resize_right') {
                final delta = currentPos - _lastDragPos!;
                final newW = ((selected.boxWidth ?? 200.0) + delta.dx * scaleFactorX).clamp(60.0, 2000.0);
                ctrl.resizeNote(selected.id, width: newW);
              } else if (_draggingHandle == 'note_resize_left') {
                final delta = currentPos - _lastDragPos!;
                final newW = ((selected.boxWidth ?? 200.0) - delta.dx * scaleFactorX).clamp(60.0, 2000.0);
                ctrl.resizeNote(selected.id, width: newW);
              } else if (_draggingHandle == 'note_resize_bottom') {
                final delta = currentPos - _lastDragPos!;
                final newH = ((selected.boxHeight ?? 80.0) + delta.dy * scaleFactorY).clamp(40.0, 2000.0);
                ctrl.resizeNote(selected.id, height: newH);
              } else if (_draggingHandle == 'note_resize_top') {
                final delta = currentPos - _lastDragPos!;
                final newH = ((selected.boxHeight ?? 80.0) - delta.dy * scaleFactorY).clamp(40.0, 2000.0);
                ctrl.resizeNote(selected.id, height: newH);
              } else if (_draggingHandle!.startsWith('point_')) {
                ctrl.updateAnnotationPoint(selected.id, idx, currentPos);
              }
            }
            break;
          case AnnotationType.text:
            // Move the text base point
            ctrl.updateAnnotationPoint(selected.id, 0, currentPos);
            break;
        }
      }

      _lastDragPos = currentPos;
      return;
    }

    // Two finger zoom/pan (single-touch scale path — treat same as multi-touch)
    if (details.scale != 1.0) {
      final newZoom = (_scaleZoomStart * details.scale).clamp(0.0001, 50.0);
      final focalPoint = details.localFocalPoint;
      // Always zoom towards focal point using world-space formula (no jumping)
      final focalInWorld = (focalPoint - _scalePanStart) / _scaleZoomStart;
      final newPan = focalPoint - (focalInWorld * newZoom);
      ctrl.setZoom(newZoom);
      ctrl.setPan(newPan);
    } else if (state.tool == DrawTool.none && _draggingHandle == null) {
      // Single finger pan (when no tool selected)
      final delta = details.localFocalPoint - _scaleStart!;
      ctrl.setPan(_scalePanStart + delta);
    } else if (!_interactionLocked && state.tool != DrawTool.none) {
      // Drawing
      final annotationPos = _screenToAnnotation(details.localFocalPoint, state);
      ctrl.updateStroke(annotationPos);
    }
  }

  void _onScaleEnd(ScaleEndDetails details) async {
    // Clear both active and pending handles
    _draggingHandle = null;
    _lastDragPos = null;
    setState(() => _currentTouchPosition = null); // Hide magnifier

    final state = ref.read(annotateControllerProvider);

    // Center handle tap no longer opens settings — double-tap in _onTapDown does that

    if (!_interactionLocked && state.tool != DrawTool.none && state.inProgress != null) {
      final ctrl = ref.read(annotateControllerProvider.notifier);
      ctrl.endStroke();
      // Open settings for most tools automatically after adding the shape
      final t = state.tool;
      if (t == DrawTool.note) {
        Future.delayed(const Duration(milliseconds: 50), () {
          if (!mounted) return;
          final s = ref.read(annotateControllerProvider);
          if (s.annotations.isNotEmpty) {
            final lastNote = s.annotations.last;
            ctrl.selectAnnotation(lastNote.id);
            _showNoteTextEditDialog(lastNote);
          }
        });
      } else if ({
        DrawTool.line,
        DrawTool.rectangle,
        DrawTool.circle,
        DrawTool.arrow,
        DrawTool.dashedLine,
        DrawTool.dimension,
        DrawTool.triangle,
        DrawTool.polygon,
        DrawTool.angle,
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
    _draggingHandle = null;

    if (_interactionLocked) return;

    final ctrl = ref.read(annotateControllerProvider.notifier);
    final state = ref.read(annotateControllerProvider);
    final annotationPos = _screenToAnnotation(details.localPosition, state);

    final activeAnnotations = state.annotations
        .where((a) =>
            a.deletedAt == null && a.pageIndex == state.currentPageIndex)
        .toList();

    // Check if tapping a handle on any annotation
    for (final a in activeAnnotations.reversed) {
      final handle = InteractivePainter.getTappedHandle(
        details.localPosition,
        a,
        state.zoom,
        state.pan,
        _coordImageBounds,
      );
      if (handle != null) {
        if (a.locked) return; // Ignore handle taps for locked annotations
        
        if (!a.selected) {
          // First tap: select; if center, start double-tap window so the
          // next tap can open settings without needing a third tap.
          ctrl.selectAnnotation(a.id);
          if (handle == 'center') {
            _lastCenterTapTime = DateTime.now();
            _lastCenterTapAnnotationId = a.id;
          } else {
            _lastCenterTapTime = null;
            _lastCenterTapAnnotationId = null;
          }
          return;
        }
        // Already selected — handle center double-tap for settings
        if (handle == 'center') {
          final now = DateTime.now();
          if (_lastCenterTapTime != null &&
              _lastCenterTapAnnotationId == a.id &&
              now.difference(_lastCenterTapTime!).inMilliseconds < 550) {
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
        if (handle == 'note_plus') {
          ctrl.addNoteBranch(a.id);
          return;
        }
        if (handle == 'note_minus') {
          ctrl.removeLastNoteBranch(a.id);
          return;
        }
        // Resize handles — handled in onScaleUpdate via pending handle system
        if (handle.startsWith('note_resize_')) {
          _draggingHandle = handle;
          _lastDragPos = annotationPos;
          return;
        }
        return;
      }
    }

    // Check if tapping any annotation to select it (current page only)
    Annotation? tapped;
    for (final a in state.annotations.reversed) {
      if (a.pageIndex != state.currentPageIndex) continue;
      if (_isTapOnAnnotation(details.localPosition, a, state.zoom)) {
        tapped = a;
        break;
      }
    }

    if (tapped != null) {
      if (tapped.type == AnnotationType.note) {
        final now = DateTime.now();
        if (_lastNoteTapTime != null &&
            _lastNoteTapAnnotationId == tapped.id &&
            now.difference(_lastNoteTapTime!).inMilliseconds < 500) {
          _lastNoteTapTime = null;
          _lastNoteTapAnnotationId = null;
          _showNoteTextEditDialog(tapped);
        } else {
          _lastNoteTapTime = now;
          _lastNoteTapAnnotationId = tapped.id;
          ctrl.selectAnnotation(tapped.id);
        }
      } else {
        ctrl.selectAnnotation(tapped.id);
      }

      // Show context menu in selection mode
      if (state.selectionMode) {
        _showContextMenu(details.globalPosition, tapped);
      }
    } else {
      // Only deselect on empty tap if no drawing tool is active
      if (state.tool == DrawTool.none) {
        ctrl.selectAnnotation(null);
      }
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

  bool _isTapOnAnnotation(Offset posScreen, Annotation a, double zoom) {
    final state = ref.read(annotateControllerProvider);
    const tol = 18.0; // constant screen pixels tolerance

    // Map all annotation points to screen space
    final pts = a.points.map((p) => _annotationToScreen(p, state)).toList();

    switch (a.type) {
      case AnnotationType.line:
      case AnnotationType.dimension:
      case AnnotationType.dashedLine:
      case AnnotationType.arrow:
        if (pts.length < 2) return false;
        return _pointToLineDistance(posScreen, pts[0], pts[1]) < tol;
      case AnnotationType.rectangle:
        if (pts.length < 2) return false;
        final rect = Rect.fromPoints(pts[0], pts[1]);
        final r = Rect.fromLTRB(
          math.min(rect.left, rect.right),
          math.min(rect.top, rect.bottom),
          math.max(rect.left, rect.right),
          math.max(rect.top, rect.bottom),
        );
        if (r.inflate(tol).contains(posScreen)) {
          // near edges
          final d1 = _pointToLineDistance(posScreen, r.topLeft, r.topRight);
          final d2 = _pointToLineDistance(posScreen, r.topRight, r.bottomRight);
          final d3 = _pointToLineDistance(posScreen, r.bottomRight, r.bottomLeft);
          final d4 = _pointToLineDistance(posScreen, r.bottomLeft, r.topLeft);
          return [d1, d2, d3, d4].any((d) => d < tol) || r.contains(posScreen);
        }
        return false;
      case AnnotationType.circle:
        if (pts.length < 2) return false;
        final c = pts[0];
        final r = (pts[1] - c).distance;
        final d = (posScreen - c).distance;
        return (d - r).abs() < tol || d < r; // on ring or inside
      case AnnotationType.triangle:
      case AnnotationType.polygon:
        if (pts.length < 3) return false;
        // near any edge
        for (int i = 0; i < pts.length; i++) {
          final j = (i + 1) % pts.length;
          if (_pointToLineDistance(posScreen, pts[i], pts[j]) < tol) {
            return true;
          }
        }
        // basic inside test (winding not required here)
        return Rect.fromPoints(
          pts.reduce(
            (p, q) => Offset(math.min(p.dx, q.dx), math.min(p.dy, q.dy)),
          ),
          pts.reduce(
            (p, q) => Offset(math.max(p.dx, q.dx), math.max(p.dy, q.dy)),
          ),
        ).inflate(tol).contains(posScreen);
      case AnnotationType.polyline:
        if (pts.length < 2) return false;
        for (int i = 0; i < pts.length - 1; i++) {
          if (_pointToLineDistance(posScreen, pts[i], pts[i + 1]) < tol) {
            return true;
          }
        }
        return false;
      case AnnotationType.point:
        if (pts.isEmpty) return false;
        return (posScreen - pts[0]).distance < tol;
      case AnnotationType.angle:
        if (pts.length < 3) return false;
        return _pointToLineDistance(posScreen, pts[1], pts[0]) < tol ||
            _pointToLineDistance(posScreen, pts[1], pts[2]) < tol;
      case AnnotationType.freehand:
        // near any segment of the path
        if (pts.length < 2) return false;
        for (int i = 0; i < pts.length - 1; i++) {
          if (_pointToLineDistance(posScreen, pts[i], pts[i + 1]) < tol) {
            return true;
          }
        }
        return false;
      case AnnotationType.counter:
        if (pts.isEmpty) return false;
        // Counter symbol hitbox
        final base = pts[0];
        return (posScreen - base).distance < 25.0;
      case AnnotationType.note:
        if (pts.length < 2) return false;
        final tip = pts[1];
        final w = (a.boxWidth ?? 200.0) * state.zoom;
        final h = (a.boxHeight ?? 80.0) * state.zoom;
        final boxRect = Rect.fromLTWH(tip.dx, tip.dy, w, h);
        final onBox = boxRect.inflate(tol).contains(posScreen);
        final onLine = _pointToLineDistance(posScreen, pts[0], tip) < tol;
        return onBox || onLine;
      case AnnotationType.text:
        if (pts.isEmpty) return false;
        // simple hitbox around base point
        final base = pts[0];
        return (posScreen - base).distance < 30.0;
    }
  }

  void _showAnnotationSettings(Annotation annotation) async {
    final ctrl = ref.read(annotateControllerProvider.notifier);
    // Snapshot once so Cancel/undo restores the pre-dialog look while
    // live preview mutates the canvas during editing.
    if (!_interactionLocked) {
      ctrl.pushUndoSnapshot();
    }

    final result = await showModalBottomSheet<AnnotationSettingsResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AnnotationSettingsDialog(
        annotation: annotation,
        readOnly: _interactionLocked,
        livePreview: !_interactionLocked,
      ),
    );

    if (!mounted) return;

    // Dismissed / İptal — restore pre-dialog annotation.
    if (result == null || _interactionLocked) {
      if (!_interactionLocked) ctrl.undo();
      return;
    }

    // Prepare label text based on type
    String? labelText;
    if (annotation.type == AnnotationType.text) {
      labelText = null;
    } else if (result.value > 0) {
      labelText =
          '${result.value.toStringAsFixed(result.value < 10 ? 2 : 1)} ${result.unit.label}';
    }

    // Live preview already applied visuals; commit once (no second undo).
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
      recordUndo: false,
    );

    if (!result.showHandles) {
      ctrl.deselectAll();
    }
  }

  Future<void> _showNoteTextEditDialog(Annotation note) async {
    if (_interactionLocked) return;
    final textController = TextEditingController(
      text: note.name == 'click to enter text' ? '' : (note.name ?? ''),
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Notu Düzenle'),
          content: TextField(
            controller: textController,
            maxLines: 4,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Notunuzu yazın...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, textController.text),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );

    if (result != null && mounted) {
      final ctrl = ref.read(annotateControllerProvider.notifier);
      ctrl.updateAnnotation(
        id: note.id,
        name: result,
        label: result,
      );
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
    // React to PDF page switches by swapping the background image.
    ref.listen<int>(
      annotateControllerProvider.select((s) => s.currentPageIndex),
      (prev, next) {
        if (prev != null && prev != next) {
          _loadPageImage(next);
        }
      },
    );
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
                if (newLocked) {
                  ctrl.selectTool(DrawTool.none);
                  ctrl.selectAnnotation(null);
                }
              },
              icon: Icon(
                _isEditLocked ? Icons.lock : Icons.lock_open,
                color: _isEditLocked ? Colors.orange : null,
              ),
            ),
          IconButton(
            tooltip: 'Geri Al',
            onPressed: !_interactionLocked && state.undoStack.isNotEmpty
                ? ctrl.undo
                : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'İleri Al',
            onPressed: !_interactionLocked && state.redoStack.isNotEmpty
                ? ctrl.redo
                : null,
            icon: const Icon(Icons.redo),
          ),
          IconButton(
            tooltip: 'Silinenler',
            onPressed: !_interactionLocked
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrashScreen(projectItem: widget.projectItem),
                      ),
                    );
                  }
                : null,
            icon: const Icon(Icons.restore_from_trash),
          ),
          if (state.selectedAnnotationId != null)
            IconButton(
              tooltip: 'Seçili Ölçümü Sil',
              onPressed: !_interactionLocked
                  ? () => ctrl.softDeleteAnnotation(state.selectedAnnotationId!)
                  : null,
              icon: const Icon(Icons.delete_outline, color: Colors.orange),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_isEditLocked && !widget.readOnly)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: Colors.orange.shade100,
              child: const Text(
                'Kilitli mod — sadece görüntüleme',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.orange),
              ),
            ),
          Expanded(child: _buildCanvas(state, ctrl)),
        ],
      ),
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
    final toolsEnabled = !_interactionLocked;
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
                    return ColoredBox(
                      color: Colors.white,
                      child: Image.network(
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
                      ),
                    );
                  }
                  return ColoredBox(
                    color: Colors.white,
                    child: Image.file(
                      _image!,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => errorWidget,
                    ),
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
                    currentPageIndex: state.currentPageIndex,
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
            annotations: state.annotations
                .where((a) => a.pageIndex == state.currentPageIndex)
                .toList(),
            showGrid: state.showGrid || widget.projectItem.type == ProjectType.canvas,
            gridStep: 32,
          ),
        if (state.awaitingPerspectiveTilt && state.inProgress != null)
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.of(context).padding.top + 12,
            child: Material(
              color: const Color(0xEE1E3A8A),
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(
                  'Şimdi eğimi ayarla: ikinci sürükleme ile elipsi flanşa oturt (A+/A-/B+/B- tutamaçlar)',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        // PDF page navigation bar (multi-page projects only)
        _buildPdfPageBar(state),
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
                      // Perspective / XYZ mode for photo-matched circles
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            FilterChip(
                              avatar: Icon(
                                Icons.threed_rotation,
                                size: 18,
                                color: state.perspectiveMode
                                    ? Colors.white
                                    : Colors.blueGrey,
                              ),
                              label: Text(
                                state.perspectiveMode
                                    ? 'XYZ Perspektif AÇIK'
                                    : 'XYZ Perspektif',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: state.perspectiveMode
                                      ? Colors.white
                                      : null,
                                ),
                              ),
                              selected: state.perspectiveMode,
                              selectedColor: const Color(0xFF2563EB),
                              onSelected: toolsEnabled
                                  ? (_) => ctrl.togglePerspectiveMode()
                                  : null,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                state.perspectiveMode
                                    ? 'Daire/kare/üçgen: fotoğrafa yamuk oturt'
                                    : 'Düz XY şekiller',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // First row of tools
                      Row(
                        children: [
                          _ToolButton(
                            icon: Icons.gesture,
                            selected: state.tool == DrawTool.freehand,
                            label: 'Serbest',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.freehand, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.show_chart,
                            selected: state.tool == DrawTool.line,
                            label: 'Çizgi',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.line, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.crop_square,
                            selected: state.tool == DrawTool.rectangle,
                            label: 'Kare',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.rectangle, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.circle_outlined,
                            selected: state.tool == DrawTool.circle,
                            label: 'Daire',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.circle, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.arrow_forward,
                            selected: state.tool == DrawTool.arrow,
                            label: 'Ok',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.arrow, state.tool),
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
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.triangle, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.horizontal_rule,
                            selected: state.tool == DrawTool.dashedLine,
                            label: 'Kesikli',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.dashedLine, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.straighten,
                            selected: state.tool == DrawTool.dimension,
                            label: 'Ölçü',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.dimension, state.tool),
                          ),
                          const Spacer(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Third row of tools
                      Row(
                        children: [
                          _ToolButton(
                            icon: Icons.circle,
                            selected: state.tool == DrawTool.point,
                            label: 'Nokta',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.point, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.architecture,
                            selected: state.tool == DrawTool.angle,
                            label: 'Açı',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.angle, state.tool),
                          ),
                          const SizedBox(width: 6),
                          _ToolButton(
                            icon: Icons.note,
                            selected: state.tool == DrawTool.note,
                            label: 'Not Al',
                            enabled: toolsEnabled,
                            onTap: () => _selectTool(ctrl, DrawTool.note, state.tool),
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
                                  onTap: toolsEnabled ? () => ctrl.setColor(cv) : null,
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
                                onChanged: toolsEnabled ? ctrl.setStrokeWidth : null,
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
  final bool enabled;
  const _ToolButton({
    required this.icon,
    required this.selected,
    required this.onTap,
    this.label,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: InkWell(
      onTap: enabled ? onTap : null,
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
    ),
    );
  }
}
