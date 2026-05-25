import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_geometry.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_mesh_cache.dart';

/// Renders a 3D mesh into a given rect on canvas.
/// Uses painter's algorithm (sort by average Z) with Lambertian shading.
class Industrial3dRenderer {
  // Key light direction (normalized) — upper-left-front
  static const _light = Vec3(0.5, 0.8, 1.0);
  static final _lightN = Vec3(
    _light.x / math.sqrt(_light.x * _light.x + _light.y * _light.y + _light.z * _light.z),
    _light.y / math.sqrt(_light.x * _light.x + _light.y * _light.y + _light.z * _light.z),
    _light.z / math.sqrt(_light.x * _light.x + _light.y * _light.y + _light.z * _light.z),
  );

  static void paintInRect(
    Canvas canvas,
    Rect bounds, {
    required String templateId,
    double yaw = 0.5,
    double pitch = 0.4,
    Canvas3dParams? params,
    Color baseColor = const Color(0xFF6366F1),
    bool selected = false,
  }) {
    final p = params ?? Canvas3dParams.fromTemplateId(templateId);
    final mesh = Industrial3dMeshCache.meshFor(templateId, p, baseColor);
    if (mesh.vertices.isEmpty || mesh.faces.isEmpty) return;

    final center = bounds.center;
    // Scale so the mesh fits nicely in bounds regardless of aspect ratio
    final scale = math.min(bounds.width, bounds.height) * 0.40;
    if (scale < 4) return;

    _paintMesh(canvas, mesh, center, scale, yaw, pitch);

    if (selected) {
      canvas.drawRect(
        bounds,
        Paint()
          ..color = Colors.amber.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  static void _paintMesh(
    Canvas canvas,
    Mesh3d mesh,
    Offset screenCenter,
    double scale,
    double yaw,
    double pitch,
  ) {
    // ── 1. Rotate all vertices ──────────────────────────────────────────────
    final rotated = mesh.vertices.map((v) => v.rotateYP(yaw, pitch)).toList();

    // ── 2. Build face list with normals, depth, and shading ────────────────
    final renderFaces = <_RenderFace>[];

    for (final face in mesh.faces) {
      if (face.indices.length < 3) continue;

      // Collect rotated verts for this face
      final fv = face.indices.map((i) => rotated[i]).toList();

      // Compute face normal via cross product of first two edges
      final e1 = fv[1] - fv[0];
      final e2 = fv[2] - fv[0];
      final normal = e1.cross(e2).normalized;

      // Back-face culling: skip faces pointing away from camera (camera is at +Z)
      if (normal.z < -0.05) continue; // face normal pointing away from viewer

      // Average Z for painter's algorithm (far → near order)
      final avgZ = fv.map((v) => v.z).reduce((a, b) => a + b) / fv.length;

      // Lambertian diffuse shading
      final diffuse = (normal.dot(_lightN)).clamp(0.0, 1.0);
      final ambient = 0.35;
      final brightness = ambient + (1.0 - ambient) * diffuse;

      // Project to screen
      final screenPts = fv.map((v) => _project(v, screenCenter, scale)).toList();

      renderFaces.add(_RenderFace(
        pts: screenPts,
        baseColor: face.color,
        brightness: brightness,
        avgZ: avgZ,
        normal: normal,
      ));
    }

    // ── 3. Sort back to front (painter's algorithm) ─────────────────────────
    renderFaces.sort((a, b) => a.avgZ.compareTo(b.avgZ));

    // ── 4. Draw ──────────────────────────────────────────────────────────────
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..strokeJoin = StrokeJoin.round;

    for (final rf in renderFaces) {
      if (rf.pts.length < 3) continue;

      // Build path
      final path = Path()..moveTo(rf.pts[0].dx, rf.pts[0].dy);
      for (int i = 1; i < rf.pts.length; i++) {
        path.lineTo(rf.pts[i].dx, rf.pts[i].dy);
      }
      path.close();

      // Shade the base color
      final bc = rf.baseColor;
      final r = (bc.r * rf.brightness).clamp(0.0, 1.0);
      final g = (bc.g * rf.brightness).clamp(0.0, 1.0);
      final b = (bc.b * rf.brightness).clamp(0.0, 1.0);
      fillPaint.color = Color.from(alpha: bc.a, red: r, green: g, blue: b);
      canvas.drawPath(path, fillPaint);

      // Edge highlight
      final edgeBrightness = (rf.brightness * 0.6 + 0.15).clamp(0.1, 0.55);
      edgePaint.color = Colors.white.withValues(alpha: edgeBrightness);
      canvas.drawPath(path, edgePaint);
    }
  }

  /// Perspective projection: maps 3D Vec3 (already rotated) to 2D screen offset.
  static Offset _project(Vec3 v, Offset center, double scale) {
    // Simple perspective: camera at z = 3.5
    const camZ = 3.5;
    final persp = camZ / (camZ + v.z.clamp(-camZ + 0.5, 10.0));
    return center + Offset(v.x * scale * persp, -v.y * scale * persp);
    // Note: Y is negated because screen Y increases downward
  }
}

class _RenderFace {
  final List<Offset> pts;
  final Color baseColor;
  final double brightness;
  final double avgZ;
  final Vec3 normal;
  _RenderFace({
    required this.pts,
    required this.baseColor,
    required this.brightness,
    required this.avgZ,
    required this.normal,
  });
}
