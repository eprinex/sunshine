import 'package:flutter/material.dart';

/// Çizim elementlerinin temel sınıfı
enum DrawingElementType {
  line,
  rectangle,
  circle,
  polygon,
  text,
  image,
  path,
  group,
}

class DrawingElement {
  final String id;
  final DrawingElementType type;
  final String layerId;
  final Map<String, dynamic> properties;
  final Transform2D transform;
  final DrawingStyle style;
  final bool visible;
  final bool locked;
  final DateTime createdAt;
  final String createdBy;

  const DrawingElement({
    required this.id,
    required this.type,
    required this.layerId,
    required this.properties,
    required this.transform,
    required this.style,
    this.visible = true,
    this.locked = false,
    required this.createdAt,
    required this.createdBy,
  });

  factory DrawingElement.fromMap(Map<String, dynamic> map) {
    return DrawingElement(
      id: map['id'] ?? '',
      type: DrawingElementType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => DrawingElementType.line,
      ),
      layerId: map['layerId'] ?? '',
      properties: Map<String, dynamic>.from(map['properties'] ?? {}),
      transform: Transform2D.fromMap(map['transform'] ?? {}),
      style: DrawingStyle.fromMap(map['style'] ?? {}),
      visible: map['visible'] ?? true,
      locked: map['locked'] ?? false,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      createdBy: map['createdBy'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'layerId': layerId,
      'properties': properties,
      'transform': transform.toMap(),
      'style': style.toMap(),
      'visible': visible,
      'locked': locked,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'createdBy': createdBy,
    };
  }

  /// Firebase Realtime Database için JSON serialization
  Map<String, dynamic> toJson() => toMap();

  DrawingElement copyWith({
    String? id,
    DrawingElementType? type,
    String? layerId,
    Map<String, dynamic>? properties,
    Transform2D? transform,
    DrawingStyle? style,
    bool? visible,
    bool? locked,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return DrawingElement(
      id: id ?? this.id,
      type: type ?? this.type,
      layerId: layerId ?? this.layerId,
      properties: properties ?? this.properties,
      transform: transform ?? this.transform,
      style: style ?? this.style,
      visible: visible ?? this.visible,
      locked: locked ?? this.locked,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }
}

class Transform2D {
  final double x;
  final double y;
  final double scaleX;
  final double scaleY;
  final double rotation;
  final double skewX;
  final double skewY;

  const Transform2D({
    this.x = 0.0,
    this.y = 0.0,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.rotation = 0.0,
    this.skewX = 0.0,
    this.skewY = 0.0,
  });

  factory Transform2D.fromMap(Map<String, dynamic> map) {
    return Transform2D(
      x: (map['x'] ?? 0.0).toDouble(),
      y: (map['y'] ?? 0.0).toDouble(),
      scaleX: (map['scaleX'] ?? 1.0).toDouble(),
      scaleY: (map['scaleY'] ?? 1.0).toDouble(),
      rotation: (map['rotation'] ?? 0.0).toDouble(),
      skewX: (map['skewX'] ?? 0.0).toDouble(),
      skewY: (map['skewY'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'x': x,
      'y': y,
      'scaleX': scaleX,
      'scaleY': scaleY,
      'rotation': rotation,
      'skewX': skewX,
      'skewY': skewY,
    };
  }
}

class DrawingStyle {
  final Color? fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final StrokeStyle strokeStyle;
  final double opacity;
  final BlendMode blendMode;

  const DrawingStyle({
    this.fillColor,
    this.strokeColor,
    this.strokeWidth = 1.0,
    this.strokeStyle = StrokeStyle.solid,
    this.opacity = 1.0,
    this.blendMode = BlendMode.srcOver,
  });

  factory DrawingStyle.fromMap(Map<String, dynamic> map) {
    return DrawingStyle(
      fillColor: map['fillColor'] != null ? Color(map['fillColor']) : null,
      strokeColor: map['strokeColor'] != null ? Color(map['strokeColor']) : null,
      strokeWidth: (map['strokeWidth'] ?? 1.0).toDouble(),
      strokeStyle: StrokeStyle.values.firstWhere(
        (e) => e.name == map['strokeStyle'],
        orElse: () => StrokeStyle.solid,
      ),
      opacity: (map['opacity'] ?? 1.0).toDouble(),
      blendMode: BlendMode.values.firstWhere(
        (e) => e.name == map['blendMode'],
        orElse: () => BlendMode.srcOver,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fillColor': fillColor?.value,
      'strokeColor': strokeColor?.value,
      'strokeWidth': strokeWidth,
      'strokeStyle': strokeStyle.name,
      'opacity': opacity,
      'blendMode': blendMode.name,
    };
  }

  DrawingStyle copyWith({
    Color? fillColor,
    Color? strokeColor,
    double? strokeWidth,
    StrokeStyle? strokeStyle,
    double? opacity,
    BlendMode? blendMode,
  }) {
    return DrawingStyle(
      fillColor: fillColor ?? this.fillColor,
      strokeColor: strokeColor ?? this.strokeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      strokeStyle: strokeStyle ?? this.strokeStyle,
      opacity: opacity ?? this.opacity,
      blendMode: blendMode ?? this.blendMode,
    );
  }
}

enum StrokeStyle {
  solid,
  dashed,
  dotted,
}

/// Çizim araçları
enum DrawingTool {
  select,
  pen,
  line,
  rectangle,
  circle,
  polygon,
  text,
  eraser,
  pan,
  zoom,
}