import 'dart:ui';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';

enum TemplateCategory {
  trailer,
  tanker,
  productionFacility,
  pipeline,
  steelStructure,
}

class IndustrialTemplate {
  final String id;
  final String name;
  final String description;
  final TemplateCategory category;
  final List<Annotation> Function(Offset center) buildAnnotations;

  const IndustrialTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.buildAnnotations,
  });

  String get categoryLabel {
    switch (category) {
      case TemplateCategory.trailer:
        return 'Trailer';
      case TemplateCategory.tanker:
        return 'Tanker';
      case TemplateCategory.productionFacility:
        return 'Üretim Tesisi';
      case TemplateCategory.pipeline:
        return 'Boru Hattı';
      case TemplateCategory.steelStructure:
        return 'Çelik Konstrüksiyon';
    }
  }
}

const _uuid = Uuid();

final industrialTemplates = <IndustrialTemplate>[
  IndustrialTemplate(
    id: 'trailer_flatbed',
    name: 'Düz Yataklı Trailer',
    description: '13.6m standart düz yataklı trailer şablonu',
    category: TemplateCategory.trailer,
    buildAnnotations: (center) => _buildTrailerFlatbed(center),
  ),
  IndustrialTemplate(
    id: 'trailer_curtain',
    name: 'Tenteli Trailer',
    description: '13.6m tenteli yarı römork şablonu',
    category: TemplateCategory.trailer,
    buildAnnotations: (center) => _buildTrailerCurtain(center),
  ),
  IndustrialTemplate(
    id: 'tanker_cylindrical',
    name: 'Silindirik Tanker',
    description: 'Standart silindirik sıvı taşıma tankeri',
    category: TemplateCategory.tanker,
    buildAnnotations: (center) => _buildCylindricalTanker(center),
  ),
  IndustrialTemplate(
    id: 'tanker_compartment',
    name: 'Bölmeli Tanker',
    description: '3 bölmeli sıvı taşıma tankeri',
    category: TemplateCategory.tanker,
    buildAnnotations: (center) => _buildCompartmentTanker(center),
  ),
  IndustrialTemplate(
    id: 'facility_warehouse',
    name: 'Depo Binası',
    description: 'Standart üretim deposu planı',
    category: TemplateCategory.productionFacility,
    buildAnnotations: (center) => _buildWarehouse(center),
  ),
  IndustrialTemplate(
    id: 'facility_workshop',
    name: 'Atölye',
    description: 'Üretim atölyesi planı',
    category: TemplateCategory.productionFacility,
    buildAnnotations: (center) => _buildWorkshop(center),
  ),
  IndustrialTemplate(
    id: 'pipeline_straight',
    name: 'Düz Boru Hattı',
    description: 'Flanşlı düz boru hattı segmenti',
    category: TemplateCategory.pipeline,
    buildAnnotations: (center) => _buildStraightPipeline(center),
  ),
  IndustrialTemplate(
    id: 'pipeline_elbow',
    name: 'Dirsekli Boru Hattı',
    description: '90° dirsekli boru hattı segmenti',
    category: TemplateCategory.pipeline,
    buildAnnotations: (center) => _buildElbowPipeline(center),
  ),
  IndustrialTemplate(
    id: 'steel_ibeam',
    name: 'I-Profil Kolon',
    description: 'HEA/HEB I-profil çelik kolon',
    category: TemplateCategory.steelStructure,
    buildAnnotations: (center) => _buildIBeamColumn(center),
  ),
  IndustrialTemplate(
    id: 'steel_truss',
    name: 'Çelik Kafes Kiriş',
    description: 'Üçgen kafes kiriş yapısı',
    category: TemplateCategory.steelStructure,
    buildAnnotations: (center) => _buildSteelTruss(center),
  ),
];

List<Annotation> _buildTrailerFlatbed(Offset c) {
  final x = c.dx - 200;
  final y = c.dy - 40;
  return [
    _rect(x, y, 400, 80, 'Şasi – 13600mm', 0xFF3B82F6),
    _line(x, y + 80, x + 40, y + 100, 'Aks 1', 0xFF6B7280),
    _line(x + 180, y + 80, x + 220, y + 100, 'Aks 2', 0xFF6B7280),
    _line(x + 360, y + 80, x + 400, y + 100, 'Aks 3', 0xFF6B7280),
    _dim(x, y - 10, x + 400, y - 10, '13600 mm'),
    _dim(x - 10, y, x - 10, y + 80, '2500 mm'),
  ];
}

List<Annotation> _buildTrailerCurtain(Offset c) {
  final x = c.dx - 200;
  final y = c.dy - 60;
  return [
    _rect(x, y, 400, 120, 'Kasa – 13620mm x 2480mm', 0xFF3B82F6),
    _rect(x + 10, y + 5, 380, 70, 'Yük alanı', 0xFF10B981),
    _line(x, y + 120, x + 40, y + 140, 'Aks 1', 0xFF6B7280),
    _line(x + 360, y + 120, x + 400, y + 140, 'Aks 3', 0xFF6B7280),
    _dim(x, y - 10, x + 400, y - 10, '13620 mm'),
    _dim(x - 10, y, x - 10, y + 120, '2700 mm'),
  ];
}

List<Annotation> _buildCylindricalTanker(Offset c) {
  final x = c.dx - 150;
  final y = c.dy - 50;
  return [
    _rect(x, y, 300, 100, 'Tank gövdesi', 0xFF06B6D4),
    _circle(x, y + 50, 50, 'Sol elips kapak', 0xFF06B6D4),
    _circle(x + 300, y + 50, 50, 'Sağ elips kapak', 0xFF06B6D4),
    _rect(x + 120, y - 20, 60, 20, 'Üst manhol', 0xFFF59E0B),
    _dim(x, y - 30, x + 300, y - 30, '8000 mm'),
    _dim(x - 10, y, x - 10, y + 100, 'Ø2000 mm'),
  ];
}

List<Annotation> _buildCompartmentTanker(Offset c) {
  final x = c.dx - 150;
  final y = c.dy - 50;
  return [
    _rect(x, y, 300, 100, 'Tank gövdesi', 0xFF06B6D4),
    _line(x + 100, y, x + 100, y + 100, 'Bölme 1-2', 0xFFEF4444),
    _line(x + 200, y, x + 200, y + 100, 'Bölme 2-3', 0xFFEF4444),
    _text(x + 40, y + 45, 'B1: 8m³'),
    _text(x + 135, y + 45, 'B2: 10m³'),
    _text(x + 235, y + 45, 'B3: 8m³'),
    _dim(x, y - 10, x + 300, y - 10, '9500 mm'),
  ];
}

List<Annotation> _buildWarehouse(Offset c) {
  final x = c.dx - 180;
  final y = c.dy - 120;
  return [
    _rect(x, y, 360, 240, 'Dış duvarlar – 36m x 24m', 0xFF374151),
    _rect(x + 10, y + 10, 160, 100, 'Üretim alanı', 0xFF3B82F6),
    _rect(x + 190, y + 10, 160, 100, 'Depolama alanı', 0xFF10B981),
    _rect(x + 10, y + 130, 100, 100, 'Ofis', 0xFFF59E0B),
    _rect(x + 130, y + 130, 60, 100, 'WC/Soyunma', 0xFF8B5CF6),
    _rect(x + 210, y + 130, 140, 100, 'Yükleme alanı', 0xFFEF4444),
    _dim(x, y - 10, x + 360, y - 10, '36000 mm'),
    _dim(x - 10, y, x - 10, y + 240, '24000 mm'),
  ];
}

List<Annotation> _buildWorkshop(Offset c) {
  final x = c.dx - 150;
  final y = c.dy - 100;
  return [
    _rect(x, y, 300, 200, 'Atölye – 18m x 12m', 0xFF374151),
    _rect(x + 10, y + 10, 130, 80, 'CNC Tezgah alanı', 0xFF3B82F6),
    _rect(x + 160, y + 10, 130, 80, 'Kaynak alanı', 0xFFF59E0B),
    _rect(x + 10, y + 110, 280, 80, 'Montaj alanı', 0xFF10B981),
    _dim(x, y - 10, x + 300, y - 10, '18000 mm'),
  ];
}

List<Annotation> _buildStraightPipeline(Offset c) {
  final x = c.dx - 150;
  final y = c.dy - 20;
  return [
    _rect(x, y, 300, 40, 'DN200 boru – 6m', 0xFF6366F1),
    _rect(x - 15, y - 10, 15, 60, 'Flanş 1', 0xFF374151),
    _rect(x + 300, y - 10, 15, 60, 'Flanş 2', 0xFF374151),
    _dim(x, y - 20, x + 300, y - 20, '6000 mm'),
    _dim(x - 20, y, x - 20, y + 40, 'DN200'),
  ];
}

List<Annotation> _buildElbowPipeline(Offset c) {
  final x = c.dx - 80;
  final y = c.dy - 80;
  return [
    _rect(x, y, 160, 40, 'Yatay segment', 0xFF6366F1),
    _rect(x, y + 40, 40, 120, 'Dikey segment', 0xFF6366F1),
    _rect(x, y + 30, 50, 50, '90° dirsek', 0xFFF59E0B),
    _dim(x, y - 10, x + 160, y - 10, '3000 mm'),
    _dim(x - 10, y + 40, x - 10, y + 160, '3000 mm'),
  ];
}

List<Annotation> _buildIBeamColumn(Offset c) {
  final x = c.dx - 30;
  final y = c.dy - 100;
  return [
    _rect(x, y, 60, 10, 'Üst flanş', 0xFF374151),
    _rect(x + 22, y + 10, 16, 180, 'Gövde', 0xFF374151),
    _rect(x, y + 190, 60, 10, 'Alt flanş', 0xFF374151),
    _dim(x - 20, y, x - 20, y + 200, '6000 mm'),
    _dim(x, y - 15, x + 60, y - 15, '200 mm'),
  ];
}

List<Annotation> _buildSteelTruss(Offset c) {
  final x = c.dx - 200;
  final y = c.dy - 60;
  return [
    _line(x, y + 60, x + 400, y + 60, 'Alt başlık', 0xFF374151),
    _line(x, y + 60, x + 200, y, 'Sol üst çapraz', 0xFF374151),
    _line(x + 200, y, x + 400, y + 60, 'Sağ üst çapraz', 0xFF374151),
    _line(x + 100, y + 60, x + 200, y, 'Dikme 1', 0xFF6B7280),
    _line(x + 200, y, x + 300, y + 60, 'Dikme 2', 0xFF6B7280),
    _line(x + 200, y, x + 200, y + 60, 'Orta dikme', 0xFF6B7280),
    _dim(x, y + 70, x + 400, y + 70, '12000 mm'),
    _dim(x - 10, y, x - 10, y + 60, '2000 mm'),
  ];
}

Annotation _rect(double x, double y, double w, double h, String label, int color) {
  return Annotation(
    id: _uuid.v4(),
    type: AnnotationType.rectangle,
    points: [Offset(x, y), Offset(x + w, y + h)],
    colorValue: color,
    strokeWidth: 2,
    label: label,
  );
}

Annotation _line(double x1, double y1, double x2, double y2, String label, int color) {
  return Annotation(
    id: _uuid.v4(),
    type: AnnotationType.line,
    points: [Offset(x1, y1), Offset(x2, y2)],
    colorValue: color,
    strokeWidth: 2,
    label: label,
  );
}

Annotation _circle(double cx, double cy, double r, String label, int color) {
  return Annotation(
    id: _uuid.v4(),
    type: AnnotationType.circle,
    points: [Offset(cx, cy), Offset(cx + r, cy)],
    colorValue: color,
    strokeWidth: 2,
    label: label,
  );
}

Annotation _dim(double x1, double y1, double x2, double y2, String label) {
  return Annotation(
    id: _uuid.v4(),
    type: AnnotationType.dimension,
    points: [Offset(x1, y1), Offset(x2, y2)],
    colorValue: 0xFFEF4444,
    strokeWidth: 1.5,
    label: label,
  );
}

Annotation _text(double x, double y, String text) {
  return Annotation(
    id: _uuid.v4(),
    type: AnnotationType.text,
    points: [Offset(x, y)],
    colorValue: 0xFF374151,
    strokeWidth: 1,
    label: text,
  );
}
