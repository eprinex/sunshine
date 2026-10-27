import 'dart:ui';
import 'package:sunshine_life_hub/core/units/units.dart';
import 'package:sunshine_life_hub/core/utils/text_sanitizer.dart';

// Sentinel value for copyWith to distinguish between "not provided" and "explicitly null"
const _undefined = Object();

enum ArrowEndStyle {
  arrow,      // Normal arrow
  line,       // Straight line
  circle,     // Hollow circle
  filledCircle, // Filled circle
  none,       // No decoration
}

enum TriangleSubtype {
  equilateral,  // Eşkenar üçgen
  right,        // Dik üçgen
  isosceles,    // İkizkenar üçgen
  obtuse,       // Geniş açılı üçgen
  acute,        // Dar açılı üçgen
  scalene,      // Çeşitkenar üçgen
}

enum QuadrilateralSubtype {
  square,       // Kare
  rectangle,    // Dikdörtgen
  parallelogram,// Paralelkenar
  trapezoid,    // Yamuk
  rhombus,      // Eşkenar dörtgen
  kite,         // Uçurtma
}

enum PolygonSubtype {
  pentagon,     // Beşgen
  hexagon,      // Altıgen
  heptagon,     // Yedigen
  octagon,      // Sekizgen
  nonagon,      // Dokuzgen
  decagon,      // Ongen
}

enum CounterSymbol {
  square,       // Kare
  circle,       // Daire
  triangle,     // Üçgen
  diamond,      // Elmas
  star,         // Yıldız
}

enum AnnotationType { 
  freehand, 
  line, 
  rectangle, 
  circle, 
  triangle, 
  arrow, 
  dashedLine, 
  polygon,
  dimension,
  polyline,
  point,
  angle,
  text,
  counter,  // Sayaç işaretleri
  note,     // Metin kutusu
}

enum LabelPlacement {
  center,
  start,
  end,
  above,
  below,
  left,
  right,
}

class Annotation {
  final String id;
  final AnnotationType type;
  final List<Offset> points;
  final int colorValue;
  final double strokeWidth;
  final String? label;
  final String? name;
  final String? description;
  final UnitType? unit;
  final bool selected;
  final bool showHandles;
  final LabelPlacement labelPlacement;
  final double? rotation;
  
  // Label customization properties
  final int? labelColor;           // Label text color (null = use annotation color)
  final double labelFontSize;      // Label font size
  final double labelBoxOpacity;    // Label box background opacity (0.0 - 1.0)
  final int? labelBoxColor;        // Label box background color (null = semi-transparent white)
  final double labelBoxPadding;    // Label box padding
  final bool labelSeparate;        // If true, label and measurement shown separately
  final LabelPlacement? measurementPlacement; // Placement for measurement (when separate)
  
  // Arrow endpoint styles
  final ArrowEndStyle arrowStartStyle;  // Start endpoint style
  final ArrowEndStyle arrowEndStyle;    // End endpoint style
  
  // Shape subtypes
  final TriangleSubtype? triangleSubtype;
  final QuadrilateralSubtype? quadrilateralSubtype;
  final PolygonSubtype? polygonSubtype;
  
  // Triangle angle measurements (in mm/cm for each of the 3 angles)
  final double? angle1Measurement;
  final double? angle2Measurement;
  final double? angle3Measurement;
  
  // Rectangle/Square side measurements
  final double? side1Measurement;  // Width/Side 1
  final double? side2Measurement;  // Height/Side 2
  final double? side3Measurement;  // Side 3 (for irregular shapes)
  final double? side4Measurement;  // Side 4 (for irregular shapes)
  
  // Circle measurements
  final double? radiusMeasurement;     // Radius value
  final double? diameterMeasurement;   // Diameter value
  
  // Counter properties
  final String? counterName;        // Counter group name (e.g., "deneme kare")
  final CounterSymbol? counterSymbol; // Symbol shape
  final int? counterNumber;         // Auto-increment number (1, 2, 3...)
  
  // Circle display properties
  final bool showRadius;            // Show radius line and value
  final bool showCircumference;     // Show circumference value
  final bool showArea;              // Show area value
  /// When true, circle is drawn as a perspective ellipse (photo-matched flange).
  /// points: [center, majorEnd, minorEnd]
  final bool perspectiveCircle;
  
  // Note/TextBox properties
  final bool isResizable;           // Can resize with handles
  final double? boxWidth;           // Box width for note
  final double? boxHeight;          // Box height for note
  final bool locked;                // Locked (cannot be edited)
  final DateTime? deletedAt;        // For trash functionality
  final DateTime? updatedAt;
  final String? parentId;           // Parent node ID for mind-map branching
  final int pageIndex;              // PDF page this annotation belongs to (0 = first/only page)

  const Annotation({
    required this.id,
    required this.type,
    required this.points,
    this.colorValue = 0xFFF59E0B,
    this.strokeWidth = 3.0,
    this.label,
    this.name,
    this.description,
    this.unit,
    this.selected = false,
    this.showHandles = true,
    this.labelPlacement = LabelPlacement.center,
    this.rotation,
    this.labelColor,
    this.labelFontSize = 14.0,
    this.labelBoxOpacity = 0.85,
    this.labelBoxColor,
    this.labelBoxPadding = 8.0,
    this.labelSeparate = false,
    this.measurementPlacement,
    this.arrowStartStyle = ArrowEndStyle.none,
    this.arrowEndStyle = ArrowEndStyle.arrow,
    this.triangleSubtype,
    this.quadrilateralSubtype,
    this.polygonSubtype,
    this.angle1Measurement,
    this.angle2Measurement,
    this.angle3Measurement,
    this.side1Measurement,
    this.side2Measurement,
    this.side3Measurement,
    this.side4Measurement,
    this.radiusMeasurement,
    this.diameterMeasurement,
    this.counterName,
    this.counterSymbol,
    this.counterNumber,
    this.showRadius = false,
    this.showCircumference = false,
    this.showArea = false,
    this.perspectiveCircle = false,
    this.isResizable = false,
    this.boxWidth,
    this.boxHeight,
    this.locked = false,
    this.deletedAt,
    this.updatedAt,
    this.parentId,
    this.pageIndex = 0,
  });

  Annotation copyWith({
    String? id,
    AnnotationType? type,
    List<Offset>? points,
    int? colorValue,
    double? strokeWidth,
    Object? label = _undefined,
    Object? name = _undefined,
    Object? description = _undefined,
    Object? unit = _undefined,
    bool? selected,
    bool? showHandles,
    LabelPlacement? labelPlacement,
    Object? rotation = _undefined,
    Object? labelColor = _undefined,
    double? labelFontSize,
    double? labelBoxOpacity,
    Object? labelBoxColor = _undefined,
    double? labelBoxPadding,
    bool? labelSeparate,
    Object? measurementPlacement = _undefined,
    ArrowEndStyle? arrowStartStyle,
    ArrowEndStyle? arrowEndStyle,
    Object? triangleSubtype = _undefined,
    Object? quadrilateralSubtype = _undefined,
    Object? polygonSubtype = _undefined,
    Object? angle1Measurement = _undefined,
    Object? angle2Measurement = _undefined,
    Object? angle3Measurement = _undefined,
    Object? side1Measurement = _undefined,
    Object? side2Measurement = _undefined,
    Object? side3Measurement = _undefined,
    Object? side4Measurement = _undefined,
    Object? radiusMeasurement = _undefined,
    Object? diameterMeasurement = _undefined,
    Object? counterName = _undefined,
    Object? counterSymbol = _undefined,
    Object? counterNumber = _undefined,
    bool? showRadius,
    bool? showCircumference,
    bool? showArea,
    bool? perspectiveCircle,
    bool? isResizable,
    Object? boxWidth = _undefined,
    Object? boxHeight = _undefined,
    bool? locked,
    Object? deletedAt = _undefined,
    DateTime? updatedAt,
    Object? parentId = _undefined,
    int? pageIndex,
  }) => Annotation(
        id: id ?? this.id,
        type: type ?? this.type,
        points: points ?? this.points,
        colorValue: colorValue ?? this.colorValue,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        label: label == _undefined ? this.label : label as String?,
        name: name == _undefined ? this.name : name as String?,
        description: description == _undefined ? this.description : description as String?,
        unit: unit == _undefined ? this.unit : unit as UnitType?,
        selected: selected ?? this.selected,
        showHandles: showHandles ?? this.showHandles,
        labelPlacement: labelPlacement ?? this.labelPlacement,
        rotation: rotation == _undefined ? this.rotation : rotation as double?,
        labelColor: labelColor == _undefined ? this.labelColor : labelColor as int?,
        labelFontSize: labelFontSize ?? this.labelFontSize,
        labelBoxOpacity: labelBoxOpacity ?? this.labelBoxOpacity,
        labelBoxColor: labelBoxColor == _undefined ? this.labelBoxColor : labelBoxColor as int?,
        labelBoxPadding: labelBoxPadding ?? this.labelBoxPadding,
        labelSeparate: labelSeparate ?? this.labelSeparate,
        measurementPlacement: measurementPlacement == _undefined ? this.measurementPlacement : measurementPlacement as LabelPlacement?,
        arrowStartStyle: arrowStartStyle ?? this.arrowStartStyle,
        arrowEndStyle: arrowEndStyle ?? this.arrowEndStyle,
        triangleSubtype: triangleSubtype == _undefined ? this.triangleSubtype : triangleSubtype as TriangleSubtype?,
        quadrilateralSubtype: quadrilateralSubtype == _undefined ? this.quadrilateralSubtype : quadrilateralSubtype as QuadrilateralSubtype?,
        polygonSubtype: polygonSubtype == _undefined ? this.polygonSubtype : polygonSubtype as PolygonSubtype?,
        angle1Measurement: angle1Measurement == _undefined ? this.angle1Measurement : angle1Measurement as double?,
        angle2Measurement: angle2Measurement == _undefined ? this.angle2Measurement : angle2Measurement as double?,
        angle3Measurement: angle3Measurement == _undefined ? this.angle3Measurement : angle3Measurement as double?,
        side1Measurement: side1Measurement == _undefined ? this.side1Measurement : side1Measurement as double?,
        side2Measurement: side2Measurement == _undefined ? this.side2Measurement : side2Measurement as double?,
        side3Measurement: side3Measurement == _undefined ? this.side3Measurement : side3Measurement as double?,
        side4Measurement: side4Measurement == _undefined ? this.side4Measurement : side4Measurement as double?,
        radiusMeasurement: radiusMeasurement == _undefined ? this.radiusMeasurement : radiusMeasurement as double?,
        diameterMeasurement: diameterMeasurement == _undefined ? this.diameterMeasurement : diameterMeasurement as double?,
        counterName: counterName == _undefined ? this.counterName : counterName as String?,
        counterSymbol: counterSymbol == _undefined ? this.counterSymbol : counterSymbol as CounterSymbol?,
        counterNumber: counterNumber == _undefined ? this.counterNumber : counterNumber as int?,
        showRadius: showRadius ?? this.showRadius,
        showCircumference: showCircumference ?? this.showCircumference,
        showArea: showArea ?? this.showArea,
        perspectiveCircle: perspectiveCircle ?? this.perspectiveCircle,
        isResizable: isResizable ?? this.isResizable,
        boxWidth: boxWidth == _undefined ? this.boxWidth : boxWidth as double?,
        boxHeight: boxHeight == _undefined ? this.boxHeight : boxHeight as double?,
        locked: locked ?? this.locked,
        deletedAt: deletedAt == _undefined ? this.deletedAt : deletedAt as DateTime?,
        updatedAt: updatedAt ?? this.updatedAt,
        parentId: parentId == _undefined ? this.parentId : parentId as String?,
        pageIndex: pageIndex ?? this.pageIndex,
      );

  Offset get center {
    if (points.isEmpty) return Offset.zero;
    // Perspective ellipse stores true center at points[0].
    if (perspectiveCircle &&
        type == AnnotationType.circle &&
        points.isNotEmpty) {
      return points[0];
    }
    double sumX = 0, sumY = 0;
    for (final p in points) {
      sumX += p.dx;
      sumY += p.dy;
    }
    return Offset(sumX / points.length, sumY / points.length);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'points': points.map((e) => {'x': e.dx, 'y': e.dy}).toList(),
        'colorValue': colorValue,
        'strokeWidth': strokeWidth,
        if (label != null) 'label': label,
        if (name != null) 'name': name,
        if (description != null) 'description': description,
        if (unit != null) 'unit': unit!.name,
        'showHandles': showHandles,
        'labelPlacement': labelPlacement.name,
        if (rotation != null) 'rotation': rotation,
        if (labelColor != null) 'labelColor': labelColor,
        'labelFontSize': labelFontSize,
        'labelBoxOpacity': labelBoxOpacity,
        if (labelBoxColor != null) 'labelBoxColor': labelBoxColor,
        'labelBoxPadding': labelBoxPadding,
        'labelSeparate': labelSeparate,
        if (measurementPlacement != null) 'measurementPlacement': measurementPlacement!.name,
        'arrowStartStyle': arrowStartStyle.name,
        'arrowEndStyle': arrowEndStyle.name,
        if (triangleSubtype != null) 'triangleSubtype': triangleSubtype!.name,
        if (quadrilateralSubtype != null) 'quadrilateralSubtype': quadrilateralSubtype!.name,
        if (polygonSubtype != null) 'polygonSubtype': polygonSubtype!.name,
        if (angle1Measurement != null) 'angle1Measurement': angle1Measurement,
        if (angle2Measurement != null) 'angle2Measurement': angle2Measurement,
        if (angle3Measurement != null) 'angle3Measurement': angle3Measurement,
        if (side1Measurement != null) 'side1Measurement': side1Measurement,
        if (side2Measurement != null) 'side2Measurement': side2Measurement,
        if (side3Measurement != null) 'side3Measurement': side3Measurement,
        if (side4Measurement != null) 'side4Measurement': side4Measurement,
        if (radiusMeasurement != null) 'radiusMeasurement': radiusMeasurement,
        if (diameterMeasurement != null) 'diameterMeasurement': diameterMeasurement,
        if (counterName != null) 'counterName': counterName,
        if (counterSymbol != null) 'counterSymbol': counterSymbol!.name,
        if (counterNumber != null) 'counterNumber': counterNumber,
        'showRadius': showRadius,
        'showCircumference': showCircumference,
        'showArea': showArea,
        'perspectiveCircle': perspectiveCircle,
        'isResizable': isResizable,
        if (boxWidth != null) 'boxWidth': boxWidth,
        if (boxHeight != null) 'boxHeight': boxHeight,
        'locked': locked,
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        if (parentId != null) 'parentId': parentId,
        'pageIndex': pageIndex,
      };

  static Annotation fromJson(Map<String, dynamic> m) => Annotation(
        id: m['id'] as String? ?? '',
        type: AnnotationType.values.firstWhere((e) => e.name == m['type']),
        points: (m['points'] as List)
            .map((p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()))
            .toList(),
        colorValue: (m['colorValue'] as num).toInt(),
        strokeWidth: (m['strokeWidth'] as num).toDouble(),
        label: sanitizeOptionalText(m['label'] as String?),
        name: sanitizeOptionalText(m['name'] as String?),
        description: sanitizeOptionalText(m['description'] as String?),
        unit: m['unit'] != null ? UnitType.values.firstWhere((e) => e.name == m['unit']) : null,
        showHandles: m['showHandles'] as bool? ?? true,
        labelPlacement: m['labelPlacement'] != null
            ? LabelPlacement.values.firstWhere((e) => e.name == m['labelPlacement'])
            : LabelPlacement.center,
        rotation: (m['rotation'] as num?)?.toDouble(),
        labelColor: (m['labelColor'] as num?)?.toInt(),
        labelFontSize: (m['labelFontSize'] as num?)?.toDouble() ?? 14.0,
        labelBoxOpacity: (m['labelBoxOpacity'] as num?)?.toDouble() ?? 0.85,
        labelBoxColor: (m['labelBoxColor'] as num?)?.toInt(),
        labelBoxPadding: (m['labelBoxPadding'] as num?)?.toDouble() ?? 8.0,
        labelSeparate: m['labelSeparate'] as bool? ?? false,
        measurementPlacement: m['measurementPlacement'] != null
            ? LabelPlacement.values.firstWhere((e) => e.name == m['measurementPlacement'])
            : null,
        arrowStartStyle: m['arrowStartStyle'] != null
            ? ArrowEndStyle.values.firstWhere((e) => e.name == m['arrowStartStyle'])
            : ArrowEndStyle.none,
        arrowEndStyle: m['arrowEndStyle'] != null
            ? ArrowEndStyle.values.firstWhere((e) => e.name == m['arrowEndStyle'])
            : ArrowEndStyle.arrow,
        triangleSubtype: m['triangleSubtype'] != null
            ? TriangleSubtype.values.firstWhere((e) => e.name == m['triangleSubtype'])
            : null,
        quadrilateralSubtype: m['quadrilateralSubtype'] != null
            ? QuadrilateralSubtype.values.firstWhere((e) => e.name == m['quadrilateralSubtype'])
            : null,
        polygonSubtype: m['polygonSubtype'] != null
            ? PolygonSubtype.values.firstWhere((e) => e.name == m['polygonSubtype'])
            : null,
        angle1Measurement: (m['angle1Measurement'] as num?)?.toDouble(),
        angle2Measurement: (m['angle2Measurement'] as num?)?.toDouble(),
        angle3Measurement: (m['angle3Measurement'] as num?)?.toDouble(),
        side1Measurement: (m['side1Measurement'] as num?)?.toDouble(),
        side2Measurement: (m['side2Measurement'] as num?)?.toDouble(),
        side3Measurement: (m['side3Measurement'] as num?)?.toDouble(),
        side4Measurement: (m['side4Measurement'] as num?)?.toDouble(),
        radiusMeasurement: (m['radiusMeasurement'] as num?)?.toDouble(),
        diameterMeasurement: (m['diameterMeasurement'] as num?)?.toDouble(),
        counterName: sanitizeOptionalText(m['counterName'] as String?),
        counterSymbol: m['counterSymbol'] != null
            ? CounterSymbol.values.firstWhere((e) => e.name == m['counterSymbol'])
            : null,
        counterNumber: (m['counterNumber'] as num?)?.toInt(),
        showRadius: m['showRadius'] as bool? ?? false,
        showCircumference: m['showCircumference'] as bool? ?? false,
        showArea: m['showArea'] as bool? ?? false,
        perspectiveCircle: m['perspectiveCircle'] as bool? ?? false,
        isResizable: m['isResizable'] as bool? ?? false,
        boxWidth: (m['boxWidth'] as num?)?.toDouble(),
        boxHeight: (m['boxHeight'] as num?)?.toDouble(),
        locked: m['locked'] as bool? ?? false,
        deletedAt: m['deletedAt'] != null ? DateTime.parse(m['deletedAt'] as String) : null,
        updatedAt: m['updatedAt'] != null ? DateTime.tryParse(m['updatedAt'] as String) : null,
        parentId: m['parentId'] as String?,
        pageIndex: (m['pageIndex'] as num?)?.toInt() ?? 0,
      );
}
