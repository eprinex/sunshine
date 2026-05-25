import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';

class AnnotationSettingsDialog extends ConsumerStatefulWidget {
  final Annotation annotation;
  /// When true, all fields are read-only (view only — no edits allowed)
  final bool readOnly;

  const AnnotationSettingsDialog({
    super.key,
    required this.annotation,
    this.readOnly = false,
  });

  @override
  ConsumerState<AnnotationSettingsDialog> createState() => _AnnotationSettingsDialogState();
}

class _AnnotationSettingsDialogState extends ConsumerState<AnnotationSettingsDialog> {
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _valueController;
  // Measurement controllers — initState'de oluşturulur, build'de yeni controller yaratılmaz
  late TextEditingController _radiusController;
  late TextEditingController _diameterController;
  late TextEditingController _side1Controller;
  late TextEditingController _side2Controller;
  late TextEditingController _side3Controller;
  late TextEditingController _angle1Controller;
  late TextEditingController _angle2Controller;
  late TextEditingController _angle3Controller;
  late UnitType _selectedUnit;
  late Color _selectedColor;
  late double _strokeWidth;
  late bool _showHandles;
  late LabelPlacement _placement;
  double _rotation = 0;
  
  // Label customization
  late Color _labelColor;
  late double _labelFontSize;
  late double _labelBoxOpacity;
  late Color _labelBoxColor;
  late double _labelBoxPadding;
  late bool _labelSeparate;
  late LabelPlacement _measurementPlacement;
  
  // Arrow styles
  late ArrowEndStyle _arrowStartStyle;
  late ArrowEndStyle _arrowEndStyle;
  
  // Shape subtypes
  late TriangleSubtype? _triangleSubtype;
  late QuadrilateralSubtype? _quadrilateralSubtype;
  late PolygonSubtype? _polygonSubtype;
  
  // Triangle angle measurements
  late double _angle1Measurement;
  late double _angle2Measurement;
  late double _angle3Measurement;
  
  // Rectangle/Square side measurements
  late double _side1Measurement;
  late double _side2Measurement;
  late double _side3Measurement;
  late double _side4Measurement;
  
  // Circle measurements
  late double _radiusMeasurement;
  late double _diameterMeasurement;
  
  // Circle display options
  late bool _showRadius;
  late bool _showCircumference;
  late bool _showArea;

  final List<Color> _colors = [
    const Color(0xFF2196F3), // Blue
    const Color(0xFF4CAF50), // Green
    const Color(0xFFF44336), // Red
    const Color(0xFFFF9800), // Orange
    const Color(0xFF9C27B0), // Purple
    const Color(0xFFFFEB3B), // Yellow
    Colors.white,
    Colors.black,
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.annotation.name ?? '');
    _descriptionController = TextEditingController(text: widget.annotation.description ?? '');
    _valueController = TextEditingController(text: widget.annotation.label?.split(' ').firstOrNull ?? '');
    _selectedUnit = widget.annotation.unit ?? UnitType.mm;
    _selectedColor = Color(widget.annotation.colorValue);
    _strokeWidth = widget.annotation.strokeWidth;
    _showHandles = widget.annotation.showHandles;
    _placement = widget.annotation.labelPlacement;
    _rotation = widget.annotation.rotation ?? 0;
    
    // Label customization
    _labelColor = widget.annotation.labelColor != null 
        ? Color(widget.annotation.labelColor!) 
        : _selectedColor;
    _labelFontSize = widget.annotation.labelFontSize;
    _labelBoxOpacity = widget.annotation.labelBoxOpacity;
    _labelBoxColor = widget.annotation.labelBoxColor != null
        ? Color(widget.annotation.labelBoxColor!)
        : Colors.white;
    _labelBoxPadding = widget.annotation.labelBoxPadding;
    _labelSeparate = widget.annotation.labelSeparate;
    _measurementPlacement = widget.annotation.measurementPlacement ?? LabelPlacement.center;
    
    // Arrow styles
    _arrowStartStyle = widget.annotation.arrowStartStyle;
    _arrowEndStyle = widget.annotation.arrowEndStyle;
    
    // Shape subtypes
    _triangleSubtype = widget.annotation.triangleSubtype;
    _quadrilateralSubtype = widget.annotation.quadrilateralSubtype;
    _polygonSubtype = widget.annotation.polygonSubtype;
    
    // Triangle angle measurements
    _angle1Measurement = widget.annotation.angle1Measurement ?? 0.0;
    _angle2Measurement = widget.annotation.angle2Measurement ?? 0.0;
    _angle3Measurement = widget.annotation.angle3Measurement ?? 0.0;
    
    // Rectangle/Square side measurements
    _side1Measurement = widget.annotation.side1Measurement ?? 0.0;
    _side2Measurement = widget.annotation.side2Measurement ?? 0.0;
    _side3Measurement = widget.annotation.side3Measurement ?? 0.0;
    _side4Measurement = widget.annotation.side4Measurement ?? 0.0;
    
    // Circle measurements
    _radiusMeasurement = widget.annotation.radiusMeasurement ?? 0.0;
    _diameterMeasurement = widget.annotation.diameterMeasurement ?? 0.0;
    
    // Circle display options
    _showRadius = widget.annotation.showRadius;
    _showCircumference = widget.annotation.showCircumference;
    _showArea = widget.annotation.showArea;

    // Measurement TextEditingController'ları — build'de yeni controller yaratmamak için burada oluştur
    _radiusController = TextEditingController(text: _radiusMeasurement > 0 ? _radiusMeasurement.toString() : '');
    _diameterController = TextEditingController(text: _diameterMeasurement > 0 ? _diameterMeasurement.toString() : '');
    _side1Controller = TextEditingController(text: _side1Measurement > 0 ? _side1Measurement.toString() : '');
    _side2Controller = TextEditingController(text: _side2Measurement > 0 ? _side2Measurement.toString() : '');
    _side3Controller = TextEditingController(text: _side3Measurement > 0 ? _side3Measurement.toString() : '');
    _angle1Controller = TextEditingController(text: _angle1Measurement > 0 ? _angle1Measurement.toString() : '');
    _angle2Controller = TextEditingController(text: _angle2Measurement > 0 ? _angle2Measurement.toString() : '');
    _angle3Controller = TextEditingController(text: _angle3Measurement > 0 ? _angle3Measurement.toString() : '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _valueController.dispose();
    _radiusController.dispose();
    _diameterController.dispose();
    _side1Controller.dispose();
    _side2Controller.dispose();
    _side3Controller.dispose();
    _angle1Controller.dispose();
    _angle2Controller.dispose();
    _angle3Controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = ref.watch(accentControllerProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          color: Theme.of(context).cardColor,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sürükleme çubuğu
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.readOnly ? Colors.red : accentColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      widget.readOnly ? Icons.lock : Icons.tune,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.readOnly ? 'Ölçüm Detayları' : 'Ölçüm Ayarları',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).textTheme.titleLarge?.color,
                          ),
                        ),
                        if (widget.readOnly)
                          Text(
                            'Salt okunur — değişiklik yapılamaz',
                            style: TextStyle(fontSize: 11, color: Colors.red.shade400),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 16),
            
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // STİL Section
                    _SectionHeader(icon: Icons.edit, title: 'STİL', color: accentColor),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                      ),
                      child: TextField(
                        controller: _nameController,
                        autofocus: widget.annotation.type == AnnotationType.text && !widget.readOnly,
                        enableInteractiveSelection: true,
                        enabled: !widget.readOnly,
                        decoration: InputDecoration(
                          labelText: widget.annotation.type == AnnotationType.text ? 'Metin İçeriği' : 'Etiket',
                          hintText: 'Örn: Duvar uzunluğu',
                          border: InputBorder.none,
                          labelStyle: TextStyle(color: accentColor, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildStrokeWidthSlider(),
                    const SizedBox(height: 12),
                    
                    // Show Handles Switch
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                      ),
                      child: SwitchListTile(
                        title: Text(
                          'Handle\'ları Göster',
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).textTheme.bodyMedium?.color,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          'Kapalıysa sadece çizimi gösterir',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                        value: _showHandles,
                        onChanged: (value) => setState(() => _showHandles = value),
                        activeColor: accentColor,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // AÇIKLAMA Section
                    _SectionHeader(icon: Icons.description, title: 'AÇIKLAMA', color: accentColor),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                      ),
                      child: TextField(
                        controller: _descriptionController,
                        autofocus: false,
                        maxLines: 3,
                        enabled: !widget.readOnly,
                        decoration: const InputDecoration(
                          hintText: 'Açıklama ekleyin...',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // RENK Section
                    _SectionHeader(icon: Icons.palette, title: 'RENK', color: accentColor),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _colors.map((color) => _buildColorButton(color)).toList(),
                    ),
                    const SizedBox(height: 20),

                    // ETİKET KONUMU Section
                    _SectionHeader(icon: Icons.label_important_outline, title: 'ETİKET KONUMU', color: accentColor),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _placementChip('Ortada', Icons.my_location, LabelPlacement.center),
                        _placementChip('Başta', Icons.keyboard_arrow_left, LabelPlacement.start),
                        _placementChip('Sonda', Icons.keyboard_arrow_right, LabelPlacement.end),
                        _placementChip('Üstte', Icons.keyboard_arrow_up, LabelPlacement.above),
                        _placementChip('Altta', Icons.keyboard_arrow_down, LabelPlacement.below),
                        _placementChip('Solda', Icons.keyboard_double_arrow_left, LabelPlacement.left),
                        _placementChip('Sağda', Icons.keyboard_double_arrow_right, LabelPlacement.right),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // BİRİM Section
                    _SectionHeader(icon: Icons.straighten, title: 'BİRİM', color: accentColor),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                            ),
                            child: TextField(
                              controller: _valueController,
                              autofocus: false,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                hintText: 'Değer',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                          ),
                          child: DropdownButton<UnitType>(
                            value: _selectedUnit,
                            underline: const SizedBox(),
                            items: UnitType.values
                                .map((u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(u.label),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedUnit = v);
                            },
                          ),
                        ),
                      ],
                    ),

                    if (widget.annotation.type == AnnotationType.text) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(icon: Icons.rotate_right, title: 'YAZI DÖNDÜR', color: accentColor),
                      const SizedBox(height: 12),
                      SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: accentColor,
                          inactiveTrackColor: accentColor.withOpacity(0.3),
                          thumbColor: accentColor,
                          overlayColor: accentColor.withOpacity(0.2),
                        ),
                        child: Slider(
                          value: _rotation,
                          min: -3.14159,
                          max: 3.14159,
                          onChanged: (v) => setState(() => _rotation = v),
                        ),
                      ),
                    ],
                    
                    // ETİKET ÖZELLEŞTİRME Section
                    const SizedBox(height: 20),
                    _SectionHeader(icon: Icons.text_fields, title: 'ETİKET ÖZELLEŞTİRME', color: accentColor),
                    const SizedBox(height: 12),
                    
                    Text('Etiket Yazı Rengi', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _colors.map((color) => _buildColorButton(color, isForLabel: true)).toList(),
                    ),
                    
                    const SizedBox(height: 12),
                    Text('Etiket Yazı Boyutu: ${_labelFontSize.toStringAsFixed(0)}px', 
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                    SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: accentColor,
                        inactiveTrackColor: accentColor.withOpacity(0.3),
                        thumbColor: accentColor,
                        overlayColor: accentColor.withOpacity(0.2),
                      ),
                      child: Slider(
                        value: _labelFontSize,
                        min: 10.0,
                        max: 24.0,
                        divisions: 14,
                        onChanged: (v) => setState(() => _labelFontSize = v),
                      ),
                    ),
                    
                    const SizedBox(height: 12),
                    Text('Etiket Kutusu Rengi', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _colors.map((color) => _buildColorButton(color, isForLabelBox: true)).toList(),
                    ),
                    
                    const SizedBox(height: 12),
                    Text('Etiket Kutusu Şeffaflık: ${(_labelBoxOpacity * 100).toStringAsFixed(0)}%', 
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                    SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: accentColor,
                        inactiveTrackColor: accentColor.withOpacity(0.3),
                        thumbColor: accentColor,
                        overlayColor: accentColor.withOpacity(0.2),
                      ),
                      child: Slider(
                        value: _labelBoxOpacity,
                        min: 0.0,
                        max: 1.0,
                        divisions: 20,
                        onChanged: (v) => setState(() => _labelBoxOpacity = v),
                      ),
                    ),
                    
                    const SizedBox(height: 12),
                    Text('Etiket Kutusu İç Boşluk: ${_labelBoxPadding.toStringAsFixed(0)}px', 
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                    SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: accentColor,
                        inactiveTrackColor: accentColor.withOpacity(0.3),
                        thumbColor: accentColor,
                        overlayColor: accentColor.withOpacity(0.2),
                      ),
                      child: Slider(
                        value: _labelBoxPadding,
                        min: 4.0,
                        max: 16.0,
                        divisions: 12,
                        onChanged: (v) => setState(() => _labelBoxPadding = v),
                      ),
                    ),
                    
                    // AYRI ETİKET/ÖLÇÜM Section
                    const SizedBox(height: 20),
                    _SectionHeader(icon: Icons.splitscreen, title: 'ETİKET VE ÖLÇÜM AYIRIMI', color: accentColor),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                      ),
                      child: SwitchListTile(
                        title: Text('Etiket ve Ölçümü Ayrı Göster', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                        subtitle: Text('Açıksa etiket ve ölçüm değerini farklı yerlere koyabilirsiniz', style: TextStyle(fontSize: 12)),
                        value: _labelSeparate,
                        onChanged: (value) => setState(() => _labelSeparate = value),
                        activeColor: accentColor,
                      ),
                    ),
                    
                    if (_labelSeparate) ...[
                      const SizedBox(height: 12),
                      Text('Ölçüm Değeri Konumu', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _placementChip('Ortada', Icons.my_location, LabelPlacement.center, isForMeasurement: true),
                          _placementChip('Başta', Icons.keyboard_arrow_left, LabelPlacement.start, isForMeasurement: true),
                          _placementChip('Sonda', Icons.keyboard_arrow_right, LabelPlacement.end, isForMeasurement: true),
                          _placementChip('Üstte', Icons.keyboard_arrow_up, LabelPlacement.above, isForMeasurement: true),
                          _placementChip('Altta', Icons.keyboard_arrow_down, LabelPlacement.below, isForMeasurement: true),
                          _placementChip('Solda', Icons.keyboard_double_arrow_left, LabelPlacement.left, isForMeasurement: true),
                          _placementChip('Sağda', Icons.keyboard_double_arrow_right, LabelPlacement.right, isForMeasurement: true),
                        ],
                      ),
                    ],
                    
                    // OK UÇLARI Section (sadece arrow tipi için)
                    if (widget.annotation.type == AnnotationType.arrow) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(icon: Icons.arrow_forward, title: 'OK UÇLARI', color: accentColor),
                      const SizedBox(height: 12),
                      
                      Text('Başlangıç Ucu', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _arrowStyleChip('Ok', Icons.arrow_back, ArrowEndStyle.arrow, isStart: true),
                          _arrowStyleChip('Çizgi', Icons.remove, ArrowEndStyle.line, isStart: true),
                          _arrowStyleChip('Daire', Icons.radio_button_unchecked, ArrowEndStyle.circle, isStart: true),
                          _arrowStyleChip('Dolu Daire', Icons.circle, ArrowEndStyle.filledCircle, isStart: true),
                          _arrowStyleChip('Yok', Icons.close, ArrowEndStyle.none, isStart: true),
                        ],
                      ),
                      
                      const SizedBox(height: 12),
                      Text('Bitiş Ucu', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _arrowStyleChip('Ok', Icons.arrow_forward, ArrowEndStyle.arrow, isStart: false),
                          _arrowStyleChip('Çizgi', Icons.remove, ArrowEndStyle.line, isStart: false),
                          _arrowStyleChip('Daire', Icons.radio_button_unchecked, ArrowEndStyle.circle, isStart: false),
                          _arrowStyleChip('Dolu Daire', Icons.circle, ArrowEndStyle.filledCircle, isStart: false),
                          _arrowStyleChip('Yok', Icons.close, ArrowEndStyle.none, isStart: false),
                        ],
                      ),
                    ],
                    
                    // DAİRE ÖLÇÜMLER Section (sadece circle tipi için)
                    if (widget.annotation.type == AnnotationType.circle) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(icon: Icons.circle_outlined, title: 'DAİRE ÖLÇÜMLER', color: accentColor),
                      const SizedBox(height: 12),
                      
                      CheckboxListTile(
                        title: const Text('Yarıçap Göster'),
                        subtitle: const Text('Merkez noktasından kenara çizgi ve yarıçap değeri'),
                        value: _showRadius,
                        onChanged: (val) => setState(() => _showRadius = val ?? false),
                        activeColor: accentColor,
                      ),
                      
                      CheckboxListTile(
                        title: const Text('Çevre Göster'),
                        subtitle: const Text('Dairenin çevre uzunluğu'),
                        value: _showCircumference,
                        onChanged: (val) => setState(() => _showCircumference = val ?? false),
                        activeColor: accentColor,
                      ),
                      
                      CheckboxListTile(
                        title: const Text('Alan Göster'),
                        subtitle: const Text('Dairenin alanı'),
                        value: _showArea,
                        onChanged: (val) => setState(() => _showArea = val ?? false),
                        activeColor: accentColor,
                      ),
                      
                      // Daire özel ölçümler
                      const SizedBox(height: 12),
                      Text('Özel Ölçümler', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Flexible(
                            child: TextField(
                              decoration: InputDecoration(
                                labelText: 'Yarıçap',
                                hintText: '0.0',
                                border: OutlineInputBorder(),
                                suffixText: _selectedUnit.label,
                              ),
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              controller: _radiusController,
                              onChanged: (val) => _radiusMeasurement = double.tryParse(val) ?? 0.0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: TextField(
                              decoration: InputDecoration(
                                labelText: 'Çap',
                                hintText: '0.0',
                                border: OutlineInputBorder(),
                                suffixText: _selectedUnit.label,
                              ),
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              controller: _diameterController,
                              onChanged: (val) => _diameterMeasurement = double.tryParse(val) ?? 0.0,
                            ),
                          ),
                        ],
                      ),
                    ],
                    
                    // ÜÇGEN ÖLÇÜMLER Section (sadece triangle tipi için)
                    if (widget.annotation.type == AnnotationType.triangle) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(icon: Icons.change_history, title: 'ÜÇGEN ÖLÇÜMLER', color: accentColor),
                      const SizedBox(height: 12),
                      
                      Text('Kenar Uzunlukları', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Column(
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: '1. Kenar',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: _selectedUnit.label,
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  controller: _side1Controller,
                                  onChanged: (val) => _side1Measurement = double.tryParse(val) ?? 0.0,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: '2. Kenar',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: _selectedUnit.label,
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  controller: _side2Controller,
                                  onChanged: (val) => _side2Measurement = double.tryParse(val) ?? 0.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            decoration: InputDecoration(
                              labelText: '3. Kenar',
                              hintText: '0.0',
                              border: OutlineInputBorder(),
                              suffixText: _selectedUnit.label,
                            ),
                            keyboardType: TextInputType.numberWithOptions(decimal: true),
                            controller: _side3Controller,
                            onChanged: (val) => _side3Measurement = double.tryParse(val) ?? 0.0,
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 12),
                      Text('Açı Ölçümleri', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Column(
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: '1. Açı',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: '°',
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  controller: _angle1Controller,
                                  onChanged: (val) => _angle1Measurement = double.tryParse(val) ?? 0.0,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: '2. Açı',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: '°',
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  controller: _angle2Controller,
                                  onChanged: (val) => _angle2Measurement = double.tryParse(val) ?? 0.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            decoration: InputDecoration(
                              labelText: '3. Açı',
                              hintText: '0.0',
                              border: OutlineInputBorder(),
                              suffixText: '°',
                            ),
                            keyboardType: TextInputType.numberWithOptions(decimal: true),
                            onChanged: (val) => _angle3Measurement = double.tryParse(val) ?? 0.0,
                            controller: _angle3Controller,
                          ),
                        ],
                      ),
                    ],
                    
                    // KARE/DİKDÖRTGEN ÖLÇÜMLER Section (sadece rectangle tipi için)
                    if (widget.annotation.type == AnnotationType.rectangle) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(icon: Icons.crop_square, title: 'KARE/DİKDÖRTGEN ÖLÇÜMLER', color: accentColor),
                      const SizedBox(height: 12),
                      
                      Text('Kenar Uzunlukları', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color)),
                      const SizedBox(height: 8),
                      Column(
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: 'Genişlik',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: _selectedUnit.label,
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (val) => _side1Measurement = double.tryParse(val) ?? 0.0,
                                  controller: _side1Controller,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: TextField(
                                  decoration: InputDecoration(
                                    labelText: 'Yükseklik',
                                    hintText: '0.0',
                                    border: OutlineInputBorder(),
                                    suffixText: _selectedUnit.label,
                                  ),
                                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (val) => _side2Measurement = double.tryParse(val) ?? 0.0,
                                  controller: _side2Controller,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Action Buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: widget.readOnly ? Colors.red : accentColor, width: 2),
                      ),
                      child: Text(
                        widget.readOnly ? 'Kapat' : 'İptal',
                        style: TextStyle(
                          color: widget.readOnly ? Colors.red : accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                   const SizedBox(width: 12),
                   if (!widget.readOnly)
                   Expanded(
                     flex: 2,
                     child: ElevatedButton(

                      onPressed: () {
                        final val = double.tryParse(_valueController.text) ?? 0;
                        Navigator.pop(
                          context,
                          AnnotationSettingsResult(
                            name: _nameController.text,
                            description: _descriptionController.text,
                            value: val,
                            unit: _selectedUnit,
                            color: _selectedColor,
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
                            quadrilateralSubtype: _quadrilateralSubtype,
                            polygonSubtype: _polygonSubtype,
                            angle1Measurement: _angle1Measurement,
                            angle2Measurement: _angle2Measurement,
                            angle3Measurement: _angle3Measurement,
                            side1Measurement: _side1Measurement,
                            side2Measurement: _side2Measurement,
                            side3Measurement: _side3Measurement,
                            side4Measurement: _side4Measurement,
                            radiusMeasurement: _radiusMeasurement,
                            diameterMeasurement: _diameterMeasurement,
                            showRadius: _showRadius,
                            showCircumference: _showCircumference,
                            showArea: _showArea,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Kaydet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildStrokeWidthSlider() {
    final accentColor = ref.watch(accentControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kalınlık: ${_strokeWidth.toStringAsFixed(1)}px',
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: accentColor,
            inactiveTrackColor: accentColor.withOpacity(0.3),
            thumbColor: accentColor,
            overlayColor: accentColor.withOpacity(0.2),
          ),
          child: Slider(
            value: _strokeWidth,
            min: 1.0,
            max: 10.0,
            divisions: 18,
            onChanged: (v) => setState(() => _strokeWidth = v),
          ),
        ),
      ],
    );
  }

  Widget _buildColorButton(Color color, {bool isForLabel = false, bool isForLabelBox = false}) {
    final isSelected = isForLabel 
        ? _labelColor == color 
        : isForLabelBox 
            ? _labelBoxColor == color 
            : _selectedColor == color;
    return GestureDetector(
      onTap: () => setState(() {
        if (isForLabel) {
          _labelColor = color;
        } else if (isForLabelBox) {
          _labelBoxColor = color;
        } else {
          _selectedColor = color;
        }
      }),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? ref.watch(accentControllerProvider)
                : (Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.shade700
                    : Colors.grey.shade300),
            width: isSelected ? 4 : 2,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withOpacity(0.5), blurRadius: 8, spreadRadius: 2)]
              : null,
        ),
        child: isSelected
            ? const Icon(Icons.check, color: Colors.white, size: 24)
            : null,
      ),
    );
  }

  Widget _placementChip(String label, IconData icon, LabelPlacement placement, {bool isForMeasurement = false}) {
    final isSelected = isForMeasurement ? _measurementPlacement == placement : _placement == placement;
    final accentColor = ref.watch(accentControllerProvider);
    return ChoiceChip(
      selected: isSelected,
      onSelected: (_) => setState(() {
        if (isForMeasurement) {
          _measurementPlacement = placement;
        } else {
          _placement = placement;
        }
      }),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(label)],
      ),
      selectedColor: accentColor.withOpacity(0.2),
      labelStyle: TextStyle(
        color: Theme.of(context).textTheme.bodyMedium?.color,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: isSelected ? accentColor : Colors.grey.withOpacity(0.4)),
    );
  }
  
  Widget _arrowStyleChip(String label, IconData icon, ArrowEndStyle style, {required bool isStart}) {
    final isSelected = isStart ? _arrowStartStyle == style : _arrowEndStyle == style;
    final accentColor = ref.watch(accentControllerProvider);
    return ChoiceChip(
      selected: isSelected,
      onSelected: (_) => setState(() {
        if (isStart) {
          _arrowStartStyle = style;
        } else {
          _arrowEndStyle = style;
        }
      }),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(label)],
      ),
      selectedColor: accentColor.withOpacity(0.2),
      labelStyle: TextStyle(
        color: Theme.of(context).textTheme.bodyMedium?.color,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: isSelected ? accentColor : Colors.grey.withOpacity(0.4)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;

  const _SectionHeader({required this.icon, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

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

  AnnotationSettingsResult({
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
    this.triangleSubtype,
    this.quadrilateralSubtype,
    this.polygonSubtype,
    this.angle1Measurement = 0.0,
    this.angle2Measurement = 0.0,
    this.angle3Measurement = 0.0,
    this.side1Measurement = 0.0,
    this.side2Measurement = 0.0,
    this.side3Measurement = 0.0,
    this.side4Measurement = 0.0,
    this.radiusMeasurement = 0.0,
    this.diameterMeasurement = 0.0,
    this.showRadius = false,
    this.showCircumference = false,
    this.showArea = false,
  });
}
