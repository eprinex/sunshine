import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_geometry.dart';

class Industrial3dMeshCache {
  static final _meshes = <String, Mesh3d>{};

  static Mesh3d meshFor(String templateId, Canvas3dParams params, Color color) {
    final key = [
      templateId,
      params.lengthMm.round(),
      params.diameterMm.round(),
      params.profileSizeMm.round(),
      params.widthMm.round(),
      params.heightMm.round(),
      params.holeCount,
      params.bendAngleDeg.round(),
      params.longElbow,
      color.toARGB32(),
    ].join('_');

    return _meshes.putIfAbsent(
      key,
      () => Industrial3dGeometry.build(templateId, params, color),
    );
  }

  static void clear() => _meshes.clear();
}
