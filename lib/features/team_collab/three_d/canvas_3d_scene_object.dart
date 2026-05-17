import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';

class Canvas3dSceneObject {
  final String id;
  final String templateId;
  final double centerX;
  final double centerY;
  final double displayScale;
  final double yaw;
  final double pitch;
  final Canvas3dParams params;
  final int colorValue;

  const Canvas3dSceneObject({
    required this.id,
    required this.templateId,
    required this.centerX,
    required this.centerY,
    this.displayScale = 1.0,
    this.yaw = -0.6,
    this.pitch = 0.35,
    required this.params,
    this.colorValue = 0xFF6366F1,
  });

  factory Canvas3dSceneObject.create({
    required String id,
    required String templateId,
    double centerX = 500,
    double centerY = 500,
    int colorValue = 0xFF6366F1,
  }) {
    return Canvas3dSceneObject(
      id: id,
      templateId: templateId,
      centerX: centerX,
      centerY: centerY,
      params: Canvas3dParams.fromTemplateId(templateId),
      colorValue: colorValue,
    );
  }

  Canvas3dSceneObject copyWith({
    String? id,
    String? templateId,
    double? centerX,
    double? centerY,
    double? displayScale,
    double? yaw,
    double? pitch,
    Canvas3dParams? params,
    int? colorValue,
  }) {
    return Canvas3dSceneObject(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      centerX: centerX ?? this.centerX,
      centerY: centerY ?? this.centerY,
      displayScale: displayScale ?? this.displayScale,
      yaw: yaw ?? this.yaw,
      pitch: pitch ?? this.pitch,
      params: params ?? this.params,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'templateId': templateId,
        'centerX': centerX,
        'centerY': centerY,
        'displayScale': displayScale,
        'yaw': yaw,
        'pitch': pitch,
        'params': params.toMap(),
        'colorValue': colorValue,
      };

  factory Canvas3dSceneObject.fromMap(Map<String, dynamic> map) {
    return Canvas3dSceneObject(
      id: map['id'] as String? ?? '',
      templateId: map['templateId'] as String? ?? 'cube',
      centerX: (map['centerX'] as num?)?.toDouble() ?? 500,
      centerY: (map['centerY'] as num?)?.toDouble() ?? 500,
      displayScale: (map['displayScale'] as num?)?.toDouble() ?? 1,
      yaw: (map['yaw'] as num?)?.toDouble() ?? -0.6,
      pitch: (map['pitch'] as num?)?.toDouble() ?? 0.35,
      params: Canvas3dParams.fromMap(
        Map<String, dynamic>.from(map['params'] as Map? ?? {}),
      ),
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF6366F1,
    );
  }
}
