import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';

// ─── 3D Math ─────────────────────────────────────────────────────────────────

class Vec3 {
  final double x, y, z;
  const Vec3(this.x, this.y, this.z);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  Vec3 cross(Vec3 o) => Vec3(
    y * o.z - z * o.y,
    z * o.x - x * o.z,
    x * o.y - y * o.x,
  );
  double get length => math.sqrt(x * x + y * y + z * z);
  Vec3 get normalized {
    final l = length;
    return l < 1e-10 ? const Vec3(0, 0, 1) : Vec3(x / l, y / l, z / l);
  }

  /// Rotate around Y axis (yaw) then X axis (pitch)
  Vec3 rotateYP(double yaw, double pitch) {
    final cy = math.cos(yaw), sy = math.sin(yaw);
    final cp = math.cos(pitch), sp = math.sin(pitch);
    // Yaw (around Y)
    final x1 = x * cy + z * sy;
    final y1 = y;
    final z1 = -x * sy + z * cy;
    // Pitch (around X)
    final x2 = x1;
    final y2 = y1 * cp - z1 * sp;
    final z2 = y1 * sp + z1 * cp;
    return Vec3(x2, y2, z2);
  }
}

// ─── Mesh builder ────────────────────────────────────────────────────────────

class Mesh3d {
  final List<Vec3> vertices;
  final List<MeshFace> faces;
  const Mesh3d({required this.vertices, required this.faces});
}

class MeshFace {
  final List<int> indices;
  final Color color;
  const MeshFace(this.indices, this.color);
}

// ─── Geometry ────────────────────────────────────────────────────────────────

class Industrial3dGeometry {
  static Mesh3d build(String templateId, Canvas3dParams p, Color base) {
    if (templateId == 'cube' || templateId == 'prism') {
      return _box(p.widthU / 2, p.heightU / 2, p.lengthU / 2, base);
    }
    if (templateId == 'pipe') {
      return _cylinder(p.lengthU, p.diameterU / 2, base, seg: 18);
    }
    if (templateId.startsWith('prof_sq_')) {
      return _squareHollow(p.lengthU, p.profileU, base);
    }
    if (templateId.startsWith('prof_rd_')) {
      return _cylinder(p.lengthU, p.profileU / 2, base, seg: 16);
    }
    if (templateId.startsWith('flange_')) {
      return _flange(p.diameterU / 2, p.holeCount, base);
    }
    if (templateId.startsWith('mill_')) {
      return _cylinder(p.lengthU, p.diameterU / 2, base, seg: 16);
    }
    if (templateId.startsWith('elbow_')) {
      return _elbow(p.diameterU / 2, p.longElbow, base);
    }
    return _box(0.5, 0.5, 0.5, base);
  }

  /// Box centered at origin, extends ±hx, ±hy, ±hz
  static Mesh3d _box(double hx, double hy, double hz, Color c) {
    final v = [
      Vec3(-hx, -hy, -hz), // 0 left-bottom-back
      Vec3( hx, -hy, -hz), // 1 right-bottom-back
      Vec3( hx,  hy, -hz), // 2 right-top-back
      Vec3(-hx,  hy, -hz), // 3 left-top-back
      Vec3(-hx, -hy,  hz), // 4 left-bottom-front
      Vec3( hx, -hy,  hz), // 5 right-bottom-front
      Vec3( hx,  hy,  hz), // 6 right-top-front
      Vec3(-hx,  hy,  hz), // 7 left-top-front
    ];
    return Mesh3d(vertices: v, faces: [
      MeshFace([4, 5, 6, 7], c),           // front  (z+)
      MeshFace([1, 0, 3, 2], c),           // back   (z-)
      MeshFace([0, 4, 7, 3], c),           // left   (x-)
      MeshFace([5, 1, 2, 6], c),           // right  (x+)
      MeshFace([7, 6, 2, 3], c),           // top    (y+)
      MeshFace([0, 1, 5, 4], c),           // bottom (y-)
    ]);
  }

  /// Cylinder along X axis, centered at origin
  static Mesh3d _cylinder(double length, double r, Color c, {int seg = 18}) {
    final hl = length / 2;
    final verts = <Vec3>[];
    // left cap ring (x = -hl), right cap ring (x = hl)
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(-hl, r * math.cos(a), r * math.sin(a))); // left ring
    }
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3( hl, r * math.cos(a), r * math.sin(a))); // right ring
    }
    final faces = <MeshFace>[];
    // Side faces
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c));
    }
    // Left cap
    faces.add(MeshFace(List.generate(seg, (i) => seg - 1 - i), c));
    // Right cap
    faces.add(MeshFace(List.generate(seg, (i) => seg + i), c));
    return Mesh3d(vertices: verts, faces: faces);
  }

  /// Square hollow profile along X axis
  static Mesh3d _squareHollow(double length, double s, Color c) {
    final o = s / 2;
    final t = (s * 0.15).clamp(0.04, 0.08);
    final i = o - t;
    return _merge([
      _wall(length, -o, -i, -o, o, c),  // left wall
      _wall(length,  i,  o, -o, o, c),  // right wall
      _wall(length, -o,  o, -o, -i, c), // bottom wall
      _wall(length, -o,  o,  i,  o, c), // top wall
    ]);
  }

  /// Rectangular wall along X axis: y in [y0,y1], z in [z0,z1]
  static Mesh3d _wall(double length, double y0, double y1, double z0, double z1, Color c) {
    final hl = length / 2;
    final v = [
      Vec3(-hl, y0, z0), Vec3(-hl, y1, z0),
      Vec3(-hl, y1, z1), Vec3(-hl, y0, z1),
      Vec3( hl, y0, z0), Vec3( hl, y1, z0),
      Vec3( hl, y1, z1), Vec3( hl, y0, z1),
    ];
    return Mesh3d(vertices: v, faces: [
      MeshFace([0, 1, 2, 3], c), // left
      MeshFace([7, 6, 5, 4], c), // right
      MeshFace([4, 5, 1, 0], c), // bottom
      MeshFace([3, 2, 6, 7], c), // top
      MeshFace([1, 5, 6, 2], c), // front (y1)
      MeshFace([0, 3, 7, 4], c), // back  (y0)
    ]);
  }

  /// Flat flange disk in XY plane
  static Mesh3d _flange(double radius, int holes, Color c) {
    const seg = 24;
    const thick = 0.1;
    final verts = <Vec3>[];
    // Front ring, back ring
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(radius * math.cos(a), radius * math.sin(a),  thick / 2));
    }
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(radius * math.cos(a), radius * math.sin(a), -thick / 2));
    }
    // Center verts
    verts.add(Vec3(0, 0,  thick / 2)); // front center = 2*seg
    verts.add(Vec3(0, 0, -thick / 2)); // back center  = 2*seg+1

    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      // Side ring
      faces.add(MeshFace([i, j, seg + j, seg + i], c));
      // Front disk
      faces.add(MeshFace([2 * seg, i, j], c));
      // Back disk
      faces.add(MeshFace([2 * seg + 1, seg + j, seg + i], c));
    }

    // Bolt holes as dark cylinders
    final boltR = radius * 0.72;
    final holeR = radius * 0.11;
    final holeMeshes = <Mesh3d>[];
    for (int h = 0; h < holes; h++) {
      final a = (h / holes) * 2 * math.pi;
      final cx = boltR * math.cos(a);
      final cy = boltR * math.sin(a);
      holeMeshes.add(_holeZ(holeR, thick * 1.2, const Color(0xFF0D1117), cx, cy));
    }
    return _merge([Mesh3d(vertices: verts, faces: faces), ...holeMeshes]);
  }

  /// Small vertical cylinder for bolt holes
  static Mesh3d _holeZ(double r, double h, Color c, double cx, double cy) {
    const seg = 10;
    final verts = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(cx + r * math.cos(a), cy + r * math.sin(a),  h / 2));
      verts.add(Vec3(cx + r * math.cos(a), cy + r * math.sin(a), -h / 2));
    }
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i*2, j*2, j*2+1, i*2+1], c));
    }
    return Mesh3d(vertices: verts, faces: faces);
  }

  /// 90° elbow: one leg along X, one leg along Z, torus bend
  static Mesh3d _elbow(double r, bool longElbow, Color c) {
    final bendR = longElbow ? r * 3.0 : r * 1.8;
    final legLen = longElbow ? r * 4.0 : r * 2.5;
    const tubeSeg = 14; // tube cross-section
    const bendSeg = 10; // bend sweep steps

    final verts = <Vec3>[];
    final faces = <MeshFace>[];

    // Torus sweep: sweeps from angle=0 (pointing +X) to angle=π/2 (pointing +Z)
    // Center of torus is at (bendR, 0, 0) in XZ plane
    for (int i = 0; i <= bendSeg; i++) {
      final sweepA = (i / bendSeg) * math.pi / 2;
      // Center of this ring on the torus path
      final cx = bendR * math.cos(sweepA);
      final cz = bendR * math.sin(sweepA);
      // (tangent direction unused — we use the sweep angle directly for radial)
      for (int j = 0; j < tubeSeg; j++) {
        final a = (j / tubeSeg) * 2 * math.pi;
        // Circle in plane perp to tangent: radial = (cos(sweepA), 0, sin(sweepA)) rotated around tangent
        final radX = math.cos(a) * math.cos(sweepA);
        final radY = math.sin(a);
        final radZ = math.cos(a) * math.sin(sweepA);
        verts.add(Vec3(cx + r * radX, r * radY, cz + r * radZ));
      }
    }

    for (int i = 0; i < bendSeg; i++) {
      for (int j = 0; j < tubeSeg; j++) {
        final j2 = (j + 1) % tubeSeg;
        final a = i * tubeSeg + j;
        final b = i * tubeSeg + j2;
        final d = (i + 1) * tubeSeg + j;
        final e = (i + 1) * tubeSeg + j2;
        faces.add(MeshFace([a, b, e, d], c));
      }
    }

    final bendMesh = Mesh3d(vertices: verts, faces: faces);

    // Leg 1: along -X axis, from bend start to outside
    final leg1 = _cylinderShifted(_cylinder(legLen, r, c, seg: tubeSeg),
        Vec3(-legLen / 2, 0, 0));

    // Leg 2: along +Z axis, from bend end to outside
    // The bend end is at (0, 0, bendR). Leg goes from there in +Z.
    final leg2Raw = _cylinderZ(legLen, r, c, seg: tubeSeg);
    final leg2 = _cylinderShifted(leg2Raw, Vec3(0, 0, bendR + legLen / 2));

    return _merge([bendMesh, leg1, leg2]);
  }

  /// Cylinder along Z axis
  static Mesh3d _cylinderZ(double length, double r, Color c, {int seg = 16}) {
    final hl = length / 2;
    final verts = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(r * math.cos(a), r * math.sin(a), -hl)); // bottom
    }
    for (int i = 0; i < seg; i++) {
      final a = (i / seg) * 2 * math.pi;
      verts.add(Vec3(r * math.cos(a), r * math.sin(a),  hl)); // top
    }
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c));
    }
    faces.add(MeshFace(List.generate(seg, (i) => seg - 1 - i), c));
    faces.add(MeshFace(List.generate(seg, (i) => seg + i), c));
    return Mesh3d(vertices: verts, faces: faces);
  }

  static Mesh3d _cylinderShifted(Mesh3d m, Vec3 shift) {
    final v = m.vertices.map((v) => v + shift).toList();
    return Mesh3d(vertices: v, faces: m.faces);
  }

  static Mesh3d _merge(List<Mesh3d> parts) {
    final verts = <Vec3>[];
    final faces = <MeshFace>[];
    for (final p in parts) {
      final offset = verts.length;
      verts.addAll(p.vertices);
      for (final f in p.faces) {
        faces.add(MeshFace(f.indices.map((i) => i + offset).toList(), f.color));
      }
    }
    return Mesh3d(vertices: verts, faces: faces);
  }
}
