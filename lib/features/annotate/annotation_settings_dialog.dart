import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/core/utils/geometry_calculator.dart';

/// Hangi slider şu an aktif — diğerleri soluklaşır
enum _ActiveSlider { none, stroke, fontSize, boxOpacity, strokeOpacity }

/// 0 = çizim görünümü/ayarları, 1 = etiket görünümü/ayarları
enum _PreviewMode { stroke, label }

class AnnotationSettingsDialog extends ConsumerStatefulWidget {
  final Annotation annotation;
  final bool readOnly;

  /// When true, dialog pushes visual changes to the canvas while editing.
  final bool livePreview;

  const AnnotationSettingsDialog({
    super.key,
    required this.annotation,
    this.readOnly = false,
    this.livePreview = true,
  });

  @override
  ConsumerState<AnnotationSettingsDialog> createState() =>
      _AnnotationSettingsDialogState();
}

class _AnnotationSettingsDialogState
    extends ConsumerState<AnnotationSettingsDialog> {
  // controllers
  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _valueCtrl;  // genel ölçüm değeri (line, arrow, vb.)
  late TextEditingController _radiusCtrl;
  late TextEditingController _diameterCtrl;
  late TextEditingController _side1Ctrl;
  late TextEditingController _side2Ctrl;
  late TextEditingController _side3Ctrl;
  late TextEditingController _angle1Ctrl;
  late TextEditingController _angle2Ctrl;
  late TextEditingController _angle3Ctrl;

  // state
  late UnitType _unit;
  late Color _color;
  late double _strokeWidth;
  late bool _showHandles;
  late LabelPlacement _placement;
  late double _rotation;
  late Color _labelColor;
  late double _labelFontSize;
  late double _labelBoxOpacity;
  late double _strokeOpacity;
  late Color _labelBoxColor;
  late double _labelBoxPadding;
  late bool _labelSeparate;
  late LabelPlacement _measurementPlacement;
  late ArrowEndStyle _arrowStartStyle;
  late ArrowEndStyle _arrowEndStyle;
  late TriangleSubtype? _triangleSubtype;
  late QuadrilateralSubtype? _quadSubtype;
  late PolygonSubtype? _polygonSubtype;
  late double _angle1, _angle2, _angle3;
  late double _side1, _side2, _side3;
  late double _radius, _diameter;
  late bool _showRadius, _showCircumference, _showArea;

  _ActiveSlider _activeSlider = _ActiveSlider.none;
  bool _isDragging = false; // slider sürüklenirken dialog saydam olur
  _PreviewMode _previewMode = _PreviewMode.stroke;

  static const List<Color> _palette = [
    Color(0xFFF59E0B),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFFFF8F00),
    Colors.white,
    Colors.black,
  ];

  @override
  void initState() {
    super.initState();
    final a = widget.annotation;
    _nameCtrl = TextEditingController(text: a.name ?? '');
    _descCtrl = TextEditingController(text: a.description ?? '');
    // Genel değer: label'dan ilk sayıyı al
    final existingVal = a.label?.split(' ').firstOrNull ?? '';
    _valueCtrl = TextEditingController(text: existingVal);
    _unit = a.unit ?? UnitType.cm;
    _color = Color(a.colorValue).withValues(alpha: 1.0);
    _strokeOpacity = Color(a.colorValue).a;
    _strokeWidth = a.strokeWidth;
    _showHandles = a.showHandles;
    _placement = a.labelPlacement;
    _rotation = a.rotation ?? 0;
    _labelColor = a.labelColor != null ? Color(a.labelColor!) : _color;
    _labelFontSize = a.labelFontSize;
    _labelBoxOpacity = a.labelBoxOpacity;
    _labelBoxColor = a.labelBoxColor != null ? Color(a.labelBoxColor!) : Colors.white;
    _labelBoxPadding = a.labelBoxPadding;
    _labelSeparate = a.labelSeparate;
    _measurementPlacement = a.measurementPlacement ?? LabelPlacement.center;
    _arrowStartStyle = a.arrowStartStyle;
    _arrowEndStyle = a.arrowEndStyle;
    _triangleSubtype = a.triangleSubtype;
    _quadSubtype = a.quadrilateralSubtype;
    _polygonSubtype = a.polygonSubtype;
    _angle1 = a.angle1Measurement ?? 0;
    _angle2 = a.angle2Measurement ?? 0;
    _angle3 = a.angle3Measurement ?? 0;
    _side1 = a.side1Measurement ?? 0;
    _side2 = a.side2Measurement ?? 0;
    _side3 = a.side3Measurement ?? 0;
    _radius = a.radiusMeasurement ?? 0;
    _diameter = a.diameterMeasurement ?? 0;
    _showRadius = a.showRadius;
    _showCircumference = a.showCircumference;
    _showArea = a.showArea;

    _radiusCtrl = TextEditingController(text: _radius > 0 ? _radius.toStringAsFixed(2) : '');
    _diameterCtrl = TextEditingController(text: _diameter > 0 ? _diameter.toStringAsFixed(2) : '');
    _side1Ctrl = TextEditingController(text: _side1 > 0 ? _side1.toStringAsFixed(2) : '');
    _side2Ctrl = TextEditingController(text: _side2 > 0 ? _side2.toStringAsFixed(2) : '');
    _side3Ctrl = TextEditingController(text: _side3 > 0 ? _side3.toStringAsFixed(2) : '');
    _angle1Ctrl = TextEditingController(text: _angle1 > 0 ? _angle1.toStringAsFixed(1) : '');
    _angle2Ctrl = TextEditingController(text: _angle2 > 0 ? _angle2.toStringAsFixed(1) : '');
    _angle3Ctrl = TextEditingController(text: _angle3 > 0 ? _angle3.toStringAsFixed(1) : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _descCtrl.dispose(); _valueCtrl.dispose();
    _radiusCtrl.dispose(); _diameterCtrl.dispose();
    _side1Ctrl.dispose(); _side2Ctrl.dispose(); _side3Ctrl.dispose();
    _angle1Ctrl.dispose(); _angle2Ctrl.dispose(); _angle3Ctrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  AnnotationType get _type => widget.annotation.type;
  bool get _isCircle    => _type == AnnotationType.circle;
  bool get _isTriangle  => _type == AnnotationType.triangle;
  bool get _isRect      => _type == AnnotationType.rectangle;
  bool get _isArrow     => _type == AnnotationType.arrow;
  bool get _isText      => _type == AnnotationType.text;
  bool get _isNote      => _type == AnnotationType.note;

  void _mutate(VoidCallback fn) {
    setState(fn);
    _pushLivePreview();
  }

  void _pushLivePreview() {
    if (widget.readOnly || !widget.livePreview) return;
    String? labelText;
    if (_type == AnnotationType.text) {
      labelText = null;
    } else if (_valueCtrl.text.trim().isNotEmpty) {
      final v = double.tryParse(_valueCtrl.text);
      if (v != null && v > 0) {
        labelText =
            '${v.toStringAsFixed(v < 10 ? 2 : 1)} ${_unit.label}';
      }
    }
    ref.read(annotateControllerProvider.notifier).updateAnnotation(
          id: widget.annotation.id,
          name: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
          description:
              _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          label: labelText,
          unit: _unit,
          colorValue: _color.withValues(alpha: _strokeOpacity).toARGB32(),
          strokeWidth: _strokeWidth,
          showHandles: _showHandles,
          labelPlacement: _placement,
          rotation: _isText ? _rotation : null,
          labelColor: _labelColor.toARGB32(),
          labelFontSize: _labelFontSize,
          labelBoxOpacity: _labelBoxOpacity,
          labelBoxColor: _labelBoxColor.toARGB32(),
          labelBoxPadding: _labelBoxPadding,
          labelSeparate: _labelSeparate,
          measurementPlacement: _measurementPlacement,
          arrowStartStyle: _arrowStartStyle,
          arrowEndStyle: _arrowEndStyle,
          triangleSubtype: _triangleSubtype,
          quadrilateralSubtype: _quadSubtype,
          polygonSubtype: _polygonSubtype,
          angle1Measurement: _angle1,
          angle2Measurement: _angle2,
          angle3Measurement: _angle3,
          side1Measurement: _side1,
          side2Measurement: _side2,
          side3Measurement: _side3,
          side4Measurement: 0,
          radiusMeasurement: _radius,
          diameterMeasurement: _diameter,
          showRadius: _showRadius,
          showCircumference: _showCircumference,
          showArea: _showArea,
          recordUndo: false,
          persist: false,
          broadcast: false,
        );
  }

  void _save() {
    Navigator.pop(
      context,
      AnnotationSettingsResult(
        name: _nameCtrl.text,
        description: _descCtrl.text,
        value: double.tryParse(_valueCtrl.text) ?? 0,
        unit: _unit,
        color: _color.withValues(alpha: _strokeOpacity),
        strokeWidth: _strokeWidth,
        showHandles: _showHandles,
        placement: _placement,
        rotation: _rotation,
        labelColor: _labelColor,
        labelFontSize: _labelFontSize,
        labelBoxOpacity: _labelBoxOpacity,
        labelBoxColor: _labelBoxColor,
        labelBoxPadding: _labelBoxPadding,
        labelSeparate: _labelSeparate,
        measurementPlacement: _measurementPlacement,
        arrowStartStyle: _arrowStartStyle,
        arrowEndStyle: _arrowEndStyle,
        triangleSubtype: _triangleSubtype,
        quadrilateralSubtype: _quadSubtype,
        polygonSubtype: _polygonSubtype,
        angle1Measurement: _angle1,
        angle2Measurement: _angle2,
        angle3Measurement: _angle3,
        side1Measurement: _side1,
        side2Measurement: _side2,
        side3Measurement: _side3,
        side4Measurement: 0,
        radiusMeasurement: _radius,
        diameterMeasurement: _diameter,
        showRadius: _showRadius,
        showCircumference: _showCircumference,
        showArea: _showArea,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(accentControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E1E2E) : Colors.white;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: _isDragging ? 0.15 : 1.0,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 0),
            width: 36, height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: widget.readOnly ? Colors.red : accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    widget.readOnly ? Icons.lock : Icons.tune,
                    color: Colors.white, size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(
                  widget.readOnly ? 'Ölçüm Detayları' : 'Ayarlar',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                )),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          const Divider(height: 14),
          // scrollable body
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.viewInsetsOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── ÖNIZLEME + HIZLI SLIDERLAR ──────────────────────────
                  _buildQuickPanel(accent, isDark),
                  const SizedBox(height: 16),
                  // ── LABEL / TEXT ─────────────────────────────────────────
                  _buildLabelField(accent),
                  const SizedBox(height: 10),
                  // ── AÇIKLAMA ─────────────────────────────────────────────
                  if (!_isNote) ...[
                    _buildDescField(accent),
                    const SizedBox(height: 16),
                  ],
                  // ── ETİKET KONUMU ─────────────────────────────────────────
                  if (!_isText && !_isNote) ...[
                    _sectionLabel('Etiket Konumu', Icons.label_outline, accent),
                    const SizedBox(height: 8),
                    _buildPlacementWrap(accent),
                    const SizedBox(height: 16),
                  ],
                  // ── YAZI DÖNDÜR (text only) ───────────────────────────────
                  if (_isText) ...[
                    _sectionLabel('Döndür', Icons.rotate_right, accent),
                    _buildRotationSlider(accent),
                    const SizedBox(height: 16),
                  ],
                  // ── BİRİM + DEĞER (kare/üçgen/daire/not hariç) ───────────
                  if (!_isCircle && !_isTriangle && !_isRect && !_isNote) ...[
                    _sectionLabel('Ölçüm', Icons.straighten, accent),
                    const SizedBox(height: 8),
                    _buildUnitRow(accent),
                    const SizedBox(height: 8),
                    _buildValueField(accent),
                    const SizedBox(height: 16),
                  ],
                  // ── ŞEKLE ÖZEL ÖLÇÜMLER ───────────────────────────────────
                  if (_isCircle) _buildCircleMeasurements(accent),
                  if (_isTriangle) _buildTriangleMeasurements(accent),
                  if (_isRect) _buildRectMeasurements(accent),
                  // ── OK UÇLARI ────────────────────────────────────────────
                  if (_isArrow) ...[
                    _sectionLabel('Ok Uçları', Icons.arrow_forward, accent),
                    const SizedBox(height: 8),
                    _buildArrowStyles(accent),
                    const SizedBox(height: 16),
                  ],
                  // ── HANDLES TOGGLE ────────────────────────────────────────
                  _buildHandlesToggle(accent),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          // ── BUTONLAR ──────────────────────────────────────────────────────
          _buildActionButtons(accent),
        ],
      ),
      ), // AnimatedOpacity child Container
    ); // AnimatedOpacity
  }

  // ---------------------------------------------------------------------------
  // HIZLI ÖNİZLEME PANEL — Çizim / Etiket moduna göre sol önizleme + sliderlar
  // ---------------------------------------------------------------------------
  Widget _buildQuickPanel(Color accent, bool isDark) {
    final dimmed = _activeSlider != _ActiveSlider.none;
    final strokeMode = _previewMode == _PreviewMode.stroke;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A3E) : const Color(0xFFF4F4F8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildModePreview(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strokeMode ? 'Çizim önizlemesi' : 'Etiket önizlemesi',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(children: [
                      _colorModeTab(
                        'Çizim',
                        strokeMode,
                        accent,
                        () => _mutate(() => _previewMode = _PreviewMode.stroke),
                      ),
                      const SizedBox(width: 6),
                      _colorModeTab(
                        'Etiket',
                        !strokeMode,
                        accent,
                        () => _mutate(() => _previewMode = _PreviewMode.label),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    if (strokeMode)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _palette.map((c) {
                          final sel = _color == c;
                          return _swatch(
                            c,
                            selected: sel,
                            accent: accent,
                            onTap: () => _mutate(() => _color = c),
                          );
                        }).toList(),
                      )
                    else ...[
                      Text(
                        'Yazı rengi',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey[500] : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _palette.map((c) {
                          return _swatch(
                            c,
                            selected: _labelColor == c,
                            accent: accent,
                            onTap: () => _mutate(() => _labelColor = c),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kutu rengi',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey[500] : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _palette.map((c) {
                          return _swatch(
                            c,
                            selected: _labelBoxColor == c,
                            accent: accent,
                            onTap: () => _mutate(() => _labelBoxColor = c),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (strokeMode) ...[
            _buildQuickSlider(
              label: 'Kalınlık',
              value: _strokeWidth,
              min: 1,
              max: 10,
              active: _activeSlider == _ActiveSlider.stroke,
              dimmed: dimmed && _activeSlider != _ActiveSlider.stroke,
              onStart: () => setState(() {
                _activeSlider = _ActiveSlider.stroke;
                _isDragging = true;
              }),
              onEnd: () => setState(() {
                _activeSlider = _ActiveSlider.none;
                _isDragging = false;
              }),
              onChanged: (v) => _mutate(() => _strokeWidth = v),
              valueLabel: '${_strokeWidth.toStringAsFixed(1)}px',
              accent: accent,
            ),
            _buildQuickSlider(
              label: 'Şeffaflık',
              value: _strokeOpacity,
              min: 0.1,
              max: 1.0,
              active: _activeSlider == _ActiveSlider.strokeOpacity,
              dimmed: dimmed && _activeSlider != _ActiveSlider.strokeOpacity,
              onStart: () => setState(() {
                _activeSlider = _ActiveSlider.strokeOpacity;
                _isDragging = true;
              }),
              onEnd: () => setState(() {
                _activeSlider = _ActiveSlider.none;
                _isDragging = false;
              }),
              onChanged: (v) => _mutate(() => _strokeOpacity = v),
              valueLabel: '${(_strokeOpacity * 100).toStringAsFixed(0)}%',
              accent: accent,
            ),
          ] else ...[
            if (!_isNote)
              _buildQuickSlider(
                label: 'Yazı',
                value: _labelFontSize,
                min: 10,
                max: 24,
                active: _activeSlider == _ActiveSlider.fontSize,
                dimmed: dimmed && _activeSlider != _ActiveSlider.fontSize,
                onStart: () => setState(() {
                  _activeSlider = _ActiveSlider.fontSize;
                  _isDragging = true;
                }),
                onEnd: () => setState(() {
                  _activeSlider = _ActiveSlider.none;
                  _isDragging = false;
                }),
                onChanged: (v) => _mutate(() => _labelFontSize = v),
                valueLabel: '${_labelFontSize.toStringAsFixed(0)}px',
                accent: accent,
              ),
            _buildQuickSlider(
              label: 'Kutu şeffaflığı',
              value: _labelBoxOpacity,
              min: 0,
              max: 1,
              active: _activeSlider == _ActiveSlider.boxOpacity,
              dimmed: dimmed && _activeSlider != _ActiveSlider.boxOpacity,
              onStart: () => setState(() {
                _activeSlider = _ActiveSlider.boxOpacity;
                _isDragging = true;
              }),
              onEnd: () => setState(() {
                _activeSlider = _ActiveSlider.none;
                _isDragging = false;
              }),
              onChanged: (v) => _mutate(() => _labelBoxOpacity = v),
              valueLabel: '${(_labelBoxOpacity * 100).toStringAsFixed(0)}%',
              accent: accent,
            ),
          ],
        ],
      ),
    );
  }

  /// Sol önizleme: Çizim modunda şekil, Etiket modunda yazı kutusu.
  Widget _buildModePreview() {
    if (_previewMode == _PreviewMode.label) {
      final text = _nameCtrl.text.trim().isEmpty
          ? (_valueCtrl.text.trim().isEmpty ? 'Etiket' : _valueCtrl.text.trim())
          : _nameCtrl.text.trim();
      return Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        padding: EdgeInsets.all(_labelBoxPadding.clamp(2, 10)),
        decoration: BoxDecoration(
          color: _labelBoxColor.withValues(alpha: _labelBoxOpacity.clamp(0, 1)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _labelColor.withValues(alpha: 0.35)),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _labelColor,
            fontSize: _labelFontSize.clamp(10, 18),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return SizedBox(
      width: 72,
      height: 72,
      child: CustomPaint(
        painter: _ShapePreviewPainter(
          type: _type,
          color: _color,
          strokeWidth: _strokeWidth,
          opacity: _strokeOpacity,
        ),
      ),
    );
  }

  Widget _buildQuickSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required bool active,
    required bool dimmed,
    required VoidCallback onStart,
    required VoidCallback onEnd,
    required ValueChanged<double> onChanged,
    required String valueLabel,
    required Color accent,
  }) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: dimmed ? 0.25 : 1.0,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 150),
        scale: active ? 1.04 : 1.0,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: active ? 10 : 6),
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? accent : Colors.transparent, width: 1.5,
            ),
          ),
          child: Row(
            children: [
              SizedBox(width: 56, child: Text(label,
                style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? accent : null))),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: active ? 6 : 3,
                    activeTrackColor: accent,
                    inactiveTrackColor: accent.withValues(alpha: 0.2),
                    thumbColor: accent,
                    overlayColor: accent.withValues(alpha: 0.15),
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                  ),
                  child: Slider(
                    value: value, min: min, max: max,
                    onChangeStart: (_) => onStart(),
                    onChangeEnd: (_) => onEnd(),
                    onChanged: onChanged,
                  ),
                ),
              ),
              SizedBox(width: 40, child: Text(valueLabel,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Label / description / unit
  // ---------------------------------------------------------------------------
  Widget _buildLabelField(Color accent) {
    final isNote = _isNote;
    return TextField(
      controller: _nameCtrl,
      enabled: !widget.readOnly,
      autofocus: (_isText || isNote) && !widget.readOnly,
      maxLines: isNote ? 4 : 1,
      onChanged: (_) => _mutate(() {}),
      decoration: InputDecoration(
        labelText: isNote ? 'Not İçeriği' : (_isText ? 'Metin' : 'Etiket'),
        hintText: isNote ? 'Notunuzu buraya girin...' : 'Örn: Duvar uzunluğu',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 2),
        ),
      ),
    );
  }

  Widget _buildDescField(Color accent) {
    return TextField(
      controller: _descCtrl,
      enabled: !widget.readOnly,
      maxLines: 2,
      decoration: InputDecoration(
        labelText: 'Açıklama',
        hintText: 'İsteğe bağlı...',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 2),
        ),
      ),
    );
  }

  Widget _buildUnitRow(Color accent) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 4.0,
      children: UnitType.values.map((u) {
        final sel = _unit == u;
        return ChoiceChip(
          label: Text(u.label),
          selected: sel,
          onSelected: (_) => _mutate(() => _unit = u),
          selectedColor: accent.withValues(alpha: 0.18),
          side: BorderSide(color: sel ? accent : Colors.grey.withValues(alpha: 0.35)),
          labelStyle: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.normal,
            color: sel ? accent : null),
        );
      }).toList(),
    );
  }

  Widget _buildValueField(Color accent) {
    return TextField(
      controller: _valueCtrl,
      enabled: !widget.readOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => _pushLivePreview(),
      decoration: InputDecoration(
        labelText: 'Değer',
        hintText: '0.0',
        suffixText: _unit.label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildRotationSlider(Color accent) {
    return SliderTheme(
      data: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: accent.withValues(alpha: 0.25),
        thumbColor: accent,
      ),
      child: Slider(
        value: _rotation, min: -math.pi, max: math.pi,
        onChanged: (v) => _mutate(() => _rotation = v),
        label: '${(_rotation * 180 / math.pi).toStringAsFixed(0)}°',
      ),
    );
  }

  Widget _buildPlacementWrap(Color accent) {
    final placements = [
      (LabelPlacement.center, 'Orta', Icons.my_location),
      (LabelPlacement.above,  'Üst',  Icons.keyboard_arrow_up),
      (LabelPlacement.below,  'Alt',  Icons.keyboard_arrow_down),
      (LabelPlacement.start,  'Baş',  Icons.keyboard_arrow_left),
      (LabelPlacement.end,    'Son',  Icons.keyboard_arrow_right),
      (LabelPlacement.left,   'Sol',  Icons.keyboard_double_arrow_left),
      (LabelPlacement.right,  'Sağ',  Icons.keyboard_double_arrow_right),
    ];
    return Wrap(spacing: 6, runSpacing: 6, children: placements.map((item) {
      final p = item.$1;
      final lbl = item.$2;
      final ic = item.$3;
      final sel = _placement == p;
      return GestureDetector(
        onTap: () => _mutate(() => _placement = p),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? accent.withValues(alpha: 0.15) : null,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: sel ? accent : Colors.grey.withValues(alpha: 0.3)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 14, color: sel ? accent : null),
            const SizedBox(width: 4),
            Text(lbl, style: TextStyle(fontSize: 12, color: sel ? accent : null, fontWeight: sel ? FontWeight.w700 : FontWeight.normal)),
          ]),
        ),
      );
    }).toList());
  }

  Widget _buildHandlesToggle(Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tutamaçları göster',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
            Switch.adaptive(
              value: _showHandles,
              onChanged: widget.readOnly
                  ? null
                  : (v) => _mutate(() => _showHandles = v),
              activeThumbColor: accent,
            ),
          ],
        ),
        Text(
          'Ölçümü taşımak, boyutlandırmak veya döndürmek için köşe/orta tutamaçlar.',
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Color accent) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Row(
        children: [
          Expanded(child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: BorderSide(color: widget.readOnly ? Colors.red : accent, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(widget.readOnly ? 'Kapat' : 'İptal',
              style: TextStyle(color: widget.readOnly ? Colors.red : accent, fontWeight: FontWeight.w600)),
          )),
          if (!widget.readOnly) ...[
            const SizedBox(width: 12),
            Expanded(flex: 2, child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Kaydet', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            )),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Şekle özel ölçümler
  // ---------------------------------------------------------------------------
  Widget _buildCircleMeasurements(Color accent) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel('Daire Ölçümleri', Icons.circle_outlined, accent),
      const SizedBox(height: 8),
      // Birim
      _buildUnitRow(accent),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _measureField('Yarıçap', _radiusCtrl, accent, suffix: _unit.label,
          onChanged: (val) {
            _radius = double.tryParse(val) ?? 0;
            if (_radius > 0) {
              _diameter = GeometryCalculator.calculateDiameter(_radius);
              _diameterCtrl.text = _diameter.toStringAsFixed(2);
            }
          })),
        const SizedBox(width: 8),
        Expanded(child: _measureField('Çap', _diameterCtrl, accent, suffix: _unit.label,
          onChanged: (val) {
            _diameter = double.tryParse(val) ?? 0;
            if (_diameter > 0) {
              _radius = GeometryCalculator.calculateRadius(_diameter);
              _radiusCtrl.text = _radius.toStringAsFixed(2);
            }
          })),
      ]),
      const SizedBox(height: 10),
      _toggleRow('Yarıçap göster', _showRadius, accent, (v) => _mutate(() => _showRadius = v)),
      _toggleRow('Çevre göster', _showCircumference, accent, (v) => _mutate(() => _showCircumference = v)),
      _toggleRow('Alan göster', _showArea, accent, (v) => _mutate(() => _showArea = v)),
      const SizedBox(height: 16),
    ]);
  }

  Widget _buildTriangleMeasurements(Color accent) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel('Üçgen Ölçümleri', Icons.change_history, accent),
      const SizedBox(height: 8),
      _buildUnitRow(accent),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _measureField('1. Kenar', _side1Ctrl, accent, suffix: _unit.label,
          onChanged: (v) => _side1 = double.tryParse(v) ?? 0)),
        const SizedBox(width: 8),
        Expanded(child: _measureField('2. Kenar', _side2Ctrl, accent, suffix: _unit.label,
          onChanged: (v) => _side2 = double.tryParse(v) ?? 0)),
      ]),
      const SizedBox(height: 8),
      _measureField('3. Kenar', _side3Ctrl, accent, suffix: _unit.label,
        onChanged: (v) => _side3 = double.tryParse(v) ?? 0),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _measureField('1. Açı', _angle1Ctrl, accent, suffix: '°',
          onChanged: (v) {
            _angle1 = double.tryParse(v) ?? 0;
            if (_angle1 > 0 && _angle2 > 0) {
              final a3 = GeometryCalculator.calculateThirdAngle(_angle1, _angle2);
              if (a3 != null) { _angle3 = a3; _angle3Ctrl.text = a3.toStringAsFixed(1); }
            }
          })),
        const SizedBox(width: 8),
        Expanded(child: _measureField('2. Açı', _angle2Ctrl, accent, suffix: '°',
          onChanged: (v) {
            _angle2 = double.tryParse(v) ?? 0;
            if (_angle1 > 0 && _angle2 > 0) {
              final a3 = GeometryCalculator.calculateThirdAngle(_angle1, _angle2);
              if (a3 != null) { _angle3 = a3; _angle3Ctrl.text = a3.toStringAsFixed(1); }
            }
          })),
      ]),
      const SizedBox(height: 8),
      _measureField('3. Açı (oto)', _angle3Ctrl, accent, suffix: '°',
        onChanged: (v) => _angle3 = double.tryParse(v) ?? 0),
      const SizedBox(height: 16),
    ]);
  }

  Widget _buildRectMeasurements(Color accent) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel('Kare / Dikdörtgen', Icons.crop_square, accent),
      const SizedBox(height: 8),
      _buildUnitRow(accent),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _measureField('Genişlik', _side1Ctrl, accent, suffix: _unit.label,
          onChanged: (v) => _side1 = double.tryParse(v) ?? 0)),
        const SizedBox(width: 8),
        Expanded(child: _measureField('Yükseklik', _side2Ctrl, accent, suffix: _unit.label,
          onChanged: (v) => _side2 = double.tryParse(v) ?? 0)),
      ]),
      const SizedBox(height: 16),
    ]);
  }

  Widget _buildArrowStyles(Color accent) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Başlangıç', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      _arrowChips(accent, isStart: true),
      const SizedBox(height: 10),
      const Text('Bitiş', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      _arrowChips(accent, isStart: false),
      const SizedBox(height: 16),
    ]);
  }

  Widget _arrowChips(Color accent, {required bool isStart}) {
    final styles = [
      (ArrowEndStyle.arrow, 'Ok', Icons.arrow_forward),
      (ArrowEndStyle.line, 'Çizgi', Icons.remove),
      (ArrowEndStyle.circle, 'Daire', Icons.radio_button_unchecked),
      (ArrowEndStyle.filledCircle, 'Dolu', Icons.circle),
      (ArrowEndStyle.none, 'Yok', Icons.close),
    ];
    return Wrap(spacing: 6, runSpacing: 6, children: styles.map((item) {
      final s = item.$1;
      final lbl = item.$2;
      final ic = item.$3;
      final sel = isStart ? _arrowStartStyle == s : _arrowEndStyle == s;
      return GestureDetector(
        onTap: () => _mutate(() => isStart ? _arrowStartStyle = s : _arrowEndStyle = s),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? accent.withValues(alpha: 0.15) : null,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: sel ? accent : Colors.grey.withValues(alpha: 0.3)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 14, color: sel ? accent : null),
            const SizedBox(width: 4),
            Text(lbl, style: TextStyle(fontSize: 12, color: sel ? accent : null,
              fontWeight: sel ? FontWeight.w700 : FontWeight.normal)),
          ]),
        ),
      );
    }).toList());
  }

  // ---------------------------------------------------------------------------
  // Utility widgets
  // ---------------------------------------------------------------------------
  Widget _measureField(String label, TextEditingController ctrl, Color accent,
      {String? suffix, required ValueChanged<String> onChanged}) {
    return TextField(
      controller: ctrl,
      enabled: !widget.readOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: '0.0',
        suffixText: suffix,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }

  Widget _toggleRow(String label, bool value, Color accent, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        Switch.adaptive(value: value, onChanged: widget.readOnly ? null : onChanged,
          activeThumbColor: accent),
      ]),
    );
  }

  Widget _sectionLabel(String title, IconData icon, Color accent) {
    return Row(children: [
      Icon(icon, size: 16, color: accent),
      const SizedBox(width: 6),
      Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent)),
    ]);
  }

  Widget _swatch(
    Color c, {
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: selected ? 30 : 24,
        height: selected ? 30 : 24,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? accent : Colors.grey.withValues(alpha: 0.4),
            width: selected ? 3 : 1.5,
          ),
          boxShadow: selected
              ? [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 6)]
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check,
                size: 14,
                color: c == Colors.white ? Colors.black : Colors.white,
              )
            : null,
      ),
    );
  }

  Widget _colorModeTab(String label, bool active, Color accent, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? accent : Colors.grey.withValues(alpha: 0.4)),
        ),
        child: Text(label, style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : null,
        )),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Şeklin 64×64 mini önizlemesi — renk/kalınlık/şeffaflık anlık yansır
// ---------------------------------------------------------------------------
class _ShapePreviewPainter extends CustomPainter {
  final AnnotationType type;
  final Color color;
  final double strokeWidth;
  final double opacity;

  const _ShapePreviewPainter({
    required this.type,
    required this.color,
    required this.strokeWidth,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity.clamp(0.2, 1.0))
      ..strokeWidth = strokeWidth.clamp(1.0, 8.0)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final r  = size.width * 0.38;

    switch (type) {
      case AnnotationType.circle:
        canvas.drawCircle(Offset(cx, cy), r, paint);
        break;
      case AnnotationType.rectangle:
      case AnnotationType.note:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy), width: r * 1.8, height: r * 1.3),
            const Radius.circular(4),
          ), paint);
        break;
      case AnnotationType.triangle:
        final path = Path()
          ..moveTo(cx, cy - r)
          ..lineTo(cx + r * 0.85, cy + r * 0.55)
          ..lineTo(cx - r * 0.85, cy + r * 0.55)
          ..close();
        canvas.drawPath(path, paint);
        break;
      case AnnotationType.arrow:
        canvas.drawLine(Offset(cx - r, cy), Offset(cx + r * 0.6, cy), paint);
        canvas.drawLine(Offset(cx + r * 0.6, cy), Offset(cx + r * 0.2, cy - r * 0.35), paint);
        canvas.drawLine(Offset(cx + r * 0.6, cy), Offset(cx + r * 0.2, cy + r * 0.35), paint);
        break;
      case AnnotationType.line:
      case AnnotationType.dimension:
      case AnnotationType.dashedLine:
        canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), paint);
        break;
      case AnnotationType.text:
        final tp = TextPainter(
          text: TextSpan(text: 'Aa',
            style: TextStyle(color: color.withValues(alpha: opacity.clamp(0.2, 1.0)),
              fontSize: 22, fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
        break;
      default:
        // Genel: küçük daire
        canvas.drawCircle(Offset(cx, cy), r * 0.5, paint);
    }
  }

  @override
  bool shouldRepaint(_ShapePreviewPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth || old.opacity != opacity || old.type != type;
}

// ---------------------------------------------------------------------------
// Result model
// ---------------------------------------------------------------------------
class AnnotationSettingsResult {
  final String name;
  final String description;
  final double value;
  final UnitType unit;
  final Color color;
  final double strokeWidth;
  final bool showHandles;
  final LabelPlacement placement;
  final double rotation;
  final Color labelColor;
  final double labelFontSize;
  final double labelBoxOpacity;
  final Color labelBoxColor;
  final double labelBoxPadding;
  final bool labelSeparate;
  final LabelPlacement measurementPlacement;
  final ArrowEndStyle arrowStartStyle;
  final ArrowEndStyle arrowEndStyle;
  final TriangleSubtype? triangleSubtype;
  final QuadrilateralSubtype? quadrilateralSubtype;
  final PolygonSubtype? polygonSubtype;
  final double angle1Measurement;
  final double angle2Measurement;
  final double angle3Measurement;
  final double side1Measurement;
  final double side2Measurement;
  final double side3Measurement;
  final double side4Measurement;
  final double radiusMeasurement;
  final double diameterMeasurement;
  final bool showRadius;
  final bool showCircumference;
  final bool showArea;

  const AnnotationSettingsResult({
    required this.name,
    required this.description,
    required this.value,
    required this.unit,
    required this.color,
    required this.strokeWidth,
    required this.showHandles,
    required this.placement,
    required this.rotation,
    required this.labelColor,
    required this.labelFontSize,
    required this.labelBoxOpacity,
    required this.labelBoxColor,
    required this.labelBoxPadding,
    required this.labelSeparate,
    required this.measurementPlacement,
    required this.arrowStartStyle,
    required this.arrowEndStyle,
    required this.triangleSubtype,
    required this.quadrilateralSubtype,
    required this.polygonSubtype,
    required this.angle1Measurement,
    required this.angle2Measurement,
    required this.angle3Measurement,
    required this.side1Measurement,
    required this.side2Measurement,
    required this.side3Measurement,
    required this.side4Measurement,
    required this.radiusMeasurement,
    required this.diameterMeasurement,
    required this.showRadius,
    required this.showCircumference,
    required this.showArea,
  });
}

// ---------------------------------------------------------------------------
// (Section header removed — unused)
// ---------------------------------------------------------------------------
