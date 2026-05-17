import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';

class Mesh3d {
  final List<Vec3> vertices;
  final List<MeshFace> faces;

  const Mesh3d({required this.vertices, required this.faces});
}

class Vec3 {
  final double x;
  final double y;
  final double z;
  const Vec3(this.x, this.y, this.z);
}

class MeshFace {
  final List<int> indices;
  final Color color;
  const MeshFace(this.indices, this.color);
}

class Industrial3dGeometry {
  static Mesh3d build(String templateId, Canvas3dParams p, Color base) {
    if (templateId == 'cube') {
      return _box(p.widthU / 2, p.heightU / 2, p.lengthU / 2, base);
    }
    if (templateId == 'prism') {
      return _box(p.widthU / 2, p.heightU / 2, p.lengthU / 2, base);
    }
    if (templateId == 'pipe') {
      return _cylinderX(p.lengthU, p.diameterU / 2, base, seg: 14);
    }
    if (templateId.startsWith('prof_sq_')) {
      return _squareHollowProfile(p.lengthU, p.profileU, base);
    }
    if (templateId.startsWith('prof_rd_')) {
      return _cylinderX(p.lengthU, p.profileU / 2, base, seg: 14);
    }
    if (templateId.startsWith('flange_')) {
      return _flange(p.diameterU / 2, p.holeCount, base);
    }
    if (templateId.startsWith('mill_')) {
      return _cylinderX(p.lengthU, p.diameterU / 2, base, seg: 16);
    }
    if (templateId.startsWith('elbow_')) {
      return _elbow(p.diameterU / 2, p.longElbow, base);
    }
    return _box(0.5, 0.5, 0.5, base);
  }

  static Mesh3d _box(double hx, double hy, double hz, Color c) {
    final v = <Vec3>[
      Vec3(-hx, -hy, -hz),
      Vec3(hx, -hy, -hz),
      Vec3(hx, hy, -hz),
      Vec3(-hx, hy, -hz),
      Vec3(-hx, -hy, hz),
      Vec3(hx, -hy, hz),
      Vec3(hx, hy, hz),
      Vec3(-hx, hy, hz),
    ];
    return Mesh3d(
      vertices: v,
      faces: [
        MeshFace([0, 1, 2, 3], c.withValues(alpha: 0.75)),
        MeshFace([5, 4, 7, 6], c.withValues(alpha: 0.85)),
        MeshFace([4, 0, 3, 7], c.withValues(alpha: 0.65)),
        MeshFace([1, 5, 6, 2], c.withValues(alpha: 0.7)),
        MeshFace([4, 5, 1, 0], c.withValues(alpha: 0.9)),
        MeshFace([3, 2, 6, 7], c.withValues(alpha: 0.55)),
      ],
    );
  }

  static Mesh3d _cylinderX(double length, double r, Color c, {int seg = 20}) {
    final hl = length / 2;
    final ringL = <Vec3>[];
    final ringR = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final t = (i / seg) * 2 * math.pi;
      ringL.add(Vec3(-hl, r * math.cos(t), r * math.sin(t)));
      ringR.add(Vec3(hl, r * math.cos(t), r * math.sin(t)));
    }
    final verts = <Vec3>[...ringL, ...ringR];
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c.withValues(alpha: 0.82)));
    }
    faces.add(MeshFace(List.generate(seg, (i) => i), c.withValues(alpha: 0.7)));
    faces.add(MeshFace(List.generate(seg, (i) => seg + (seg - 1 - i)), c.withValues(alpha: 0.7)));
    return Mesh3d(vertices: verts, faces: faces);
  }

  static Mesh3d _squareHollowProfile(double length, double s, Color c) {
    final hl = length / 2;
    final t = s * 0.18;
    final o = s / 2;
    final i = o - t;
    final walls = <Mesh3d>[];
    walls.add(_boxStrip(-hl, hl, -o, -i, -o, o, c));
    walls.add(_boxStrip(-hl, hl, i, o, -o, o, c));
    walls.add(_boxStrip(-hl, hl, -o, o, -o, -i, c));
    walls.add(_boxStrip(-hl, hl, -o, o, i, o, c));
    return _merge(walls);
  }

  static Mesh3d _boxStrip(
    double x0,
    double x1,
    double y0,
    double y1,
    double z0,
    double z1,
    Color c,
  ) {
    final hx = (x1 - x0) / 2;
    final hy = (y1 - y0) / 2;
    final hz = (z1 - z0) / 2;
    final cx = (x0 + x1) / 2;
    final cy = (y0 + y1) / 2;
    final cz = (z0 + z1) / 2;
    final m = _box(hx, hy, hz, c);
    final shifted = m.vertices.map((v) => Vec3(v.x + cx, v.y + cy, v.z + cz)).toList();
    return Mesh3d(vertices: shifted, faces: m.faces);
  }

  static Mesh3d _flange(double radius, int holes, Color c) {
    const seg = 20;
    const thick = 0.12;
    final ringF = <Vec3>[];
    final ringB = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final t = (i / seg) * 2 * math.pi;
      ringF.add(Vec3(radius * math.cos(t), radius * math.sin(t), thick / 2));
      ringB.add(Vec3(radius * math.cos(t), radius * math.sin(t), -thick / 2));
    }
    final verts = <Vec3>[...ringF, ...ringB, Vec3(0, 0, thick / 2), Vec3(0, 0, -thick / 2)];
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c.withValues(alpha: 0.85)));
    }
    final fCenter = verts.length - 2;
    final bCenter = verts.length - 1;
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([fCenter, i, j], c.withValues(alpha: 0.9)));
      faces.add(MeshFace([bCenter, seg + j, seg + i], c.withValues(alpha: 0.75)));
    }

    final holeMeshes = <Mesh3d>[];
    final boltR = radius * 0.72;
    final holeR = radius * 0.12;
    for (int h = 0; h < holes; h++) {
      final t = (h / holes) * 2 * math.pi;
      final cx = boltR * math.cos(t);
      final cy = boltR * math.sin(t);
      holeMeshes.add(_cylinderZ(holeR, thick * 1.1, const Color(0xFF0F172A), cx, cy));
    }
    return _merge([Mesh3d(vertices: verts, faces: faces), ...holeMeshes]);
  }

  static Mesh3d _cylinderZ(
    double r,
    double h,
    Color c, [
    double cx = 0,
    double cy = 0,
  ]) {
    const seg = 12;
    final hf = h / 2;
    final top = <Vec3>[];
    final bot = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final t = (i / seg) * 2 * math.pi;
      top.add(Vec3(cx + r * math.cos(t), cy + r * math.sin(t), hf));
      bot.add(Vec3(cx + r * math.cos(t), cy + r * math.sin(t), -hf));
    }
    final verts = <Vec3>[...top, ...bot];
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c.withValues(alpha: 0.95)));
    }
    return Mesh3d(vertices: verts, faces: faces);
  }

  static Mesh3d _elbow(double r, bool long, Color c) {
    final bendR = long ? r * 3.2 : r * 2.0;
    final leg = long ? r * 3.5 : r * 2.2;
    final meshes = <Mesh3d>[
      _cylinderX(leg, r, c, seg: 16),
    ];
    final shifted1 = meshes[0].vertices.map((v) => Vec3(v.x - leg / 2, v.y, v.z + bendR + r)).toList();
    meshes[0] = Mesh3d(vertices: shifted1, faces: meshes[0].faces);

    final bendSeg = 12;
    final bendVerts = <Vec3>[];
    final bendFaces = <MeshFace>[];
    for (int i = 0; i <= bendSeg; i++) {
      final t = (i / bendSeg) * math.pi / 2;
      final cx = bendR * math.cos(t);
      final cz = bendR * math.sin(t);
      for (int j = 0; j < 12; j++) {
        final a = (j / 12) * 2 * math.pi;
        bendVerts.add(Vec3(
          cx + r * math.cos(a) * math.sin(t),
          r * math.sin(a),
          cz + r * math.cos(a) * math.cos(t),
        ));
      }
    }
    for (int i = 0; i < bendSeg; i++) {
      for (int j = 0; j < 12; j++) {
        final j2 = (j + 1) % 12;
        final a = i * 12 + j;
        final b = i * 12 + j2;
        final d = (i + 1) * 12 + j;
        final e = (i + 1) * 12 + j2;
        bendFaces.add(MeshFace([a, b, e, d], c.withValues(alpha: 0.8)));
      }
    }
    meshes.add(Mesh3d(vertices: bendVerts, faces: bendFaces));

    final leg2 = _cylinderVertical(r, leg, c);
    final leg2shift = leg2.vertices.map((v) => Vec3(v.x + bendR + r, v.y, v.z - leg / 2)).toList();
    meshes.add(Mesh3d(vertices: leg2shift, faces: leg2.faces));

    return _merge(meshes);
  }

  static Mesh3d _cylinderVertical(double r, double length, Color c) {
    const seg = 16;
    final hl = length / 2;
    final ringT = <Vec3>[];
    final ringB = <Vec3>[];
    for (int i = 0; i < seg; i++) {
      final t = (i / seg) * 2 * math.pi;
      ringT.add(Vec3(r * math.cos(t), r * math.sin(t), hl));
      ringB.add(Vec3(r * math.cos(t), r * math.sin(t), -hl));
    }
    final verts = <Vec3>[...ringT, ...ringB];
    final faces = <MeshFace>[];
    for (int i = 0; i < seg; i++) {
      final j = (i + 1) % seg;
      faces.add(MeshFace([i, j, seg + j, seg + i], c.withValues(alpha: 0.82)));
    }
    return Mesh3d(vertices: verts, faces: faces);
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
