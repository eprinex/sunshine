import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_geometry.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_mesh_cache.dart';

class Industrial3dRenderer {
  static void paintInRect(
    Canvas canvas,
    Rect bounds, {
    required String templateId,
    double yaw = -0.6,
    double pitch = 0.35,
    Canvas3dParams? params,
    Color baseColor = const Color(0xFF6366F1),
    bool selected = false,
  }) {
    final p = params ?? Canvas3dParams.fromTemplateId(templateId);
    final mesh = Industrial3dMeshCache.meshFor(templateId, p, baseColor);
    final center = bounds.center;
    final scale = math.min(bounds.width, bounds.height) * 0.38;
    if (scale <= 4) return;

    _paintMesh(canvas, mesh, center, scale, yaw, pitch);

    if (selected) {
      canvas.drawRect(
        bounds,
        Paint()
          ..color = Colors.amber.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  static void _paintMesh(
    Canvas canvas,
    Mesh3d mesh,
    Offset center,
    double scale,
    double yaw,
    double pitch,
  ) {
    final sorted = mesh.faces.map((f) {
      final z = f.indices
              .map((i) => _projectZ(mesh.vertices[i], yaw, pitch))
              .reduce((a, b) => a + b) /
          f.indices.length;
      return (face: f, z: z);
    }).toList()
      ..sort((a, b) => a.z.compareTo(b.z));

    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final entry in sorted) {
      final f = entry.face;
      final pts = f.indices.map((i) => _project(mesh.vertices[i], center, scale, yaw, pitch)).toList();
      if (pts.length < 3) continue;
      final path = Path()
        ..moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      path.close();
      fill.color = f.color;
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  static Offset _project(Vec3 p, Offset center, double scale, double yaw, double pitch) {
    final z = _projectZ(p, yaw, pitch);
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);
    final x1 = p.x * cy - p.z * sy;
    final z1 = p.x * sy + p.z * cy;
    final y1 = p.y * cp - z1 * sp;
    final perspective = 2.2 / (2.2 + z);
    return center + Offset(x1 * scale * perspective, y1 * scale * perspective);
  }

  static double _projectZ(Vec3 p, double yaw, double pitch) {
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);
    final z1 = p.x * sy + p.z * cy;
    return p.y * sp + z1 * cp;
  }
}
