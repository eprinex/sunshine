import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/canvas_sheet_constants.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/canvas_3d_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_scene_object.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_renderer.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_catalog.dart';

enum _HandleKind { none, move, resize, rotate }

class Canvas3dWorkspaceScreen extends ConsumerStatefulWidget {
  final String teamId;
  final String projectId;
  final bool canEdit;

  const Canvas3dWorkspaceScreen({
    super.key,
    required this.teamId,
    required this.projectId,
    required this.canEdit,
  });

  @override
  ConsumerState<Canvas3dWorkspaceScreen> createState() => _Canvas3dWorkspaceScreenState();
}

class _Canvas3dWorkspaceScreenState extends ConsumerState<Canvas3dWorkspaceScreen> {
  _HandleKind _handle = _HandleKind.none;
  Offset? _panStart;
  double? _resizeStartDist;
  double? _resizeStartScale;
  double? _rotateStartYaw;
  double? _rotateStartPitch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(canvas3dControllerProvider.notifier).join(
            teamId: widget.teamId,
            projectId: widget.projectId,
            canEdit: widget.canEdit,
          );
    });
  }

  @override
  void dispose() {
    ref.read(canvas3dControllerProvider.notifier).leave();
    super.dispose();
  }

  Rect _objectRect(Canvas3dSceneObject obj, Rect sheet) {
    final base = math.min(sheet.width, sheet.height) * 0.22 * obj.displayScale;
    final cx = sheet.left + (obj.centerX / kTeamCanvasSheetSize) * sheet.width;
    final cy = sheet.top + (obj.centerY / kTeamCanvasSheetSize) * sheet.height;
    return Rect.fromCenter(center: Offset(cx, cy), width: base, height: base);
  }

  Offset _rotateHandle(Rect r) => Offset(r.center.dx, r.top - 28);

  _HandleKind _hitHandle(Offset p, Rect r) {
    const t = 22.0;
    if ((p - _rotateHandle(r)).distance < t) return _HandleKind.rotate;
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      if ((p - c).distance < t) return _HandleKind.resize;
    }
    if (r.inflate(8).contains(p)) return _HandleKind.move;
    return _HandleKind.none;
  }

  Canvas3dSceneObject? _hitObject(Offset p, Rect sheet, List<Canvas3dSceneObject> objects) {
    for (final obj in objects.reversed) {
      if (_objectRect(obj, sheet).contains(p)) return obj;
    }
    return null;
  }

  void _onPanStart(DragStartDetails d, Size size, Canvas3dState state) {
    if (!widget.canEdit) return;
    final sheet = teamCanvasSheetRectFitted(size);
    final ctrl = ref.read(canvas3dControllerProvider.notifier);
    final hit = _hitObject(d.localPosition, sheet, state.objects);

    if (hit != null) {
      ctrl.select(hit.id);
      final r = _objectRect(hit, sheet);
      _handle = _hitHandle(d.localPosition, r);
      if (_handle != _HandleKind.none) {
        ctrl.beginDrag(hit.id);
        _panStart = d.localPosition;
        if (_handle == _HandleKind.resize) {
          _resizeStartDist = (d.localPosition - r.center).distance;
          _resizeStartScale = hit.displayScale;
        }
        if (_handle == _HandleKind.rotate) {
          _rotateStartYaw = hit.yaw;
          _rotateStartPitch = hit.pitch;
        }
      }
    } else {
      ctrl.select(null);
      _handle = _HandleKind.none;
    }
  }

  void _onPanUpdate(DragUpdateDetails d, Size size, Canvas3dState state) {
    final selected = state.selected;
    if (selected == null || _handle == _HandleKind.none) return;

    final sheet = teamCanvasSheetRectFitted(size);
    final ctrl = ref.read(canvas3dControllerProvider.notifier);
    final r = _objectRect(selected, sheet);

    switch (_handle) {
      case _HandleKind.move:
        final dx = d.delta.dx / sheet.width * kTeamCanvasSheetSize;
        final dy = d.delta.dy / sheet.height * kTeamCanvasSheetSize;
        ctrl.patchObject(selected.copyWith(
          centerX: (selected.centerX + dx).clamp(40, 960),
          centerY: (selected.centerY + dy).clamp(40, 960),
        ));
      case _HandleKind.resize:
        final dist = (d.localPosition - r.center).distance;
        if (_resizeStartDist != null && _resizeStartScale != null && _resizeStartDist! > 8) {
          final factor = dist / _resizeStartDist!;
          ctrl.patchObject(selected.copyWith(
            displayScale: (_resizeStartScale! * factor).clamp(0.35, 3.5),
          ));
        }
      case _HandleKind.rotate:
        if (_panStart != null && _rotateStartYaw != null && _rotateStartPitch != null) {
          final total = d.localPosition - _panStart!;
          ctrl.patchObject(selected.copyWith(
            yaw: _rotateStartYaw! + total.dx * 0.015,
            pitch: (_rotateStartPitch! + total.dy * 0.015).clamp(-1.55, 1.55),
          ));
        }
      case _HandleKind.none:
        break;
    }
  }

  void _onPanEnd() {
    if (_handle != _HandleKind.none) {
      ref.read(canvas3dControllerProvider.notifier).endDrag();
    }
    _handle = _HandleKind.none;
    _panStart = null;
    _resizeStartDist = null;
    _resizeStartScale = null;
    _rotateStartYaw = null;
    _rotateStartPitch = null;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(canvas3dControllerProvider);
    final ctrl = ref.read(canvas3dControllerProvider.notifier);
    final selected = state.selected;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: widget.canEdit
                      ? (d) {
                          final sheet = teamCanvasSheetRectFitted(size);
                          final hit = _hitObject(d.localPosition, sheet, state.objects);
                          ctrl.select(hit?.id);
                        }
                      : null,
                  onPanStart: (d) => _onPanStart(d, size, state),
                  onPanUpdate: (d) => _onPanUpdate(d, size, state),
                  onPanEnd: (_) => _onPanEnd(),
                  child: CustomPaint(
                    size: size,
                    painter: _WorkspacePainter(
                      objects: state.objects,
                      selectedId: state.selectedId,
                    ),
                    foregroundPainter: selected != null && widget.canEdit
                        ? _HandlesPainter(
                            rect: _objectRect(
                              selected,
                              teamCanvasSheetRectFitted(size),
                            ),
                          )
                        : null,
                  ),
                ),
              );
            },
          ),
        ),
        if (selected != null && widget.canEdit) _ParamsPanel(object: selected),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selected == null
                        ? 'Dokun: seç • Sürükle: taşı • Köşe: boyut • Üst halka: 360° döndür'
                        : '${catalogItemById(selected.templateId)?.name ?? selected.templateId}',
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ),
                if (widget.canEdit && state.selectedId != null)
                  IconButton(
                    tooltip: 'Sil',
                    onPressed: ctrl.deleteSelected,
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkspacePainter extends CustomPainter {
  final List<Canvas3dSceneObject> objects;
  final String? selectedId;

  _WorkspacePainter({required this.objects, required this.selectedId});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0B1220));

    final sheet = teamCanvasSheetRectFitted(size);
    canvas.drawRect(sheet, Paint()..color = const Color(0xFF111827));

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (double i = 0; i <= kTeamCanvasSheetSize; i += 100) {
      final x = sheet.left + (i / kTeamCanvasSheetSize) * sheet.width;
      final y = sheet.top + (i / kTeamCanvasSheetSize) * sheet.height;
      canvas.drawLine(Offset(x, sheet.top), Offset(x, sheet.bottom), grid);
      canvas.drawLine(Offset(sheet.left, y), Offset(sheet.right, y), grid);
    }

    for (final obj in objects) {
      final base = math.min(sheet.width, sheet.height) * 0.22 * obj.displayScale;
      final cx = sheet.left + (obj.centerX / kTeamCanvasSheetSize) * sheet.width;
      final cy = sheet.top + (obj.centerY / kTeamCanvasSheetSize) * sheet.height;
      final rect = Rect.fromCenter(center: Offset(cx, cy), width: base, height: base);
      Industrial3dRenderer.paintInRect(
        canvas,
        rect,
        templateId: obj.templateId,
        yaw: obj.yaw,
        pitch: obj.pitch,
        params: obj.params,
        baseColor: Color(obj.colorValue),
        selected: obj.id == selectedId,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WorkspacePainter old) =>
      !identical(old.objects, objects) || old.selectedId != selectedId;
}

class _HandlesPainter extends CustomPainter {
  final Rect rect;
  _HandlesPainter({required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..color = Colors.amber
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(rect, border);

    final handleFill = Paint()..color = Colors.amber;
    final handleStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final c in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.drawCircle(c, 10, handleFill);
      canvas.drawCircle(c, 10, handleStroke);
    }

    final rot = Offset(rect.center.dx, rect.top - 28);
    canvas.drawCircle(rot, 12, handleFill);
    canvas.drawCircle(rot, 12, handleStroke);
    canvas.drawLine(
      Offset(rect.center.dx, rect.top),
      rot,
      border,
    );
  }

  @override
  bool shouldRepaint(covariant _HandlesPainter old) => old.rect != rect;
}

class _ParamsPanel extends ConsumerStatefulWidget {
  final Canvas3dSceneObject object;
  const _ParamsPanel({required this.object});

  @override
  ConsumerState<_ParamsPanel> createState() => _ParamsPanelState();
}

class _ParamsPanelState extends ConsumerState<_ParamsPanel> {
  late Canvas3dParams _p;

  @override
  void initState() {
    super.initState();
    _p = widget.object.params;
  }

  @override
  void didUpdateWidget(covariant _ParamsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.object.id != widget.object.id) _p = widget.object.params;
  }

  void _commit() {
    ref.read(canvas3dControllerProvider.notifier).updateObject(
          widget.object.copyWith(params: _p),
        );
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.object.templateId;
    return Material(
      color: const Color(0xFF1E293B),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              catalogItemById(id)?.name ?? id,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            if (!id.startsWith('flange_'))
              _slider('Uzunluk (mm)', _p.lengthMm, 50, 1200, (v) {
                setState(() => _p = _p.copyWith(lengthMm: v));
                _commit();
              }),
            if (id.startsWith('prof_') || id.startsWith('pipe') || id.startsWith('mill'))
              _slider('Çap / Profil (mm)', id.startsWith('prof_') ? _p.profileSizeMm : _p.diameterMm, 20, 200, (v) {
                setState(() {
                  _p = id.startsWith('prof_')
                      ? _p.copyWith(profileSizeMm: v)
                      : _p.copyWith(diameterMm: v);
                });
                _commit();
              }),
            if (id == 'cube' || id == 'prism') ...[
              _slider('Genişlik (mm)', _p.widthMm, 30, 400, (v) {
                setState(() => _p = _p.copyWith(widthMm: v));
                _commit();
              }),
              _slider('Yükseklik (mm)', _p.heightMm, 30, 400, (v) {
                setState(() => _p = _p.copyWith(heightMm: v));
                _commit();
              }),
            ],
            if (id.startsWith('flange_'))
              _slider('Çap (mm)', _p.diameterMm, 40, 200, (v) {
                setState(() => _p = _p.copyWith(diameterMm: v));
                _commit();
              }),
            if (id.startsWith('flange_'))
              Row(
                children: [
                  const Text('Delik: ', style: TextStyle(color: Colors.white70)),
                  for (final h in [4, 6, 8])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('$h'),
                        selected: _p.holeCount == h,
                        onSelected: (_) {
                          setState(() => _p = _p.copyWith(holeCount: h));
                          _commit();
                        },
                      ),
                    ),
                ],
              ),
            if (id.startsWith('elbow_'))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Uzun dirsek', style: TextStyle(color: Colors.white70)),
                value: _p.longElbow,
                onChanged: (v) {
                  setState(() => _p = _p.copyWith(longElbow: v));
                  _commit();
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${value.round()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
      ],
    );
  }
}
