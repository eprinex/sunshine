import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

/// Perspective (tilted) circle drawn as an ellipse in the image plane.
/// For a real circular flange in a photo, the ellipse major axis ≈ true diameter.
class PerspectiveCircleGeom {
  final Offset center;
  final Offset majorEnd;
  final Offset minorEnd;

  const PerspectiveCircleGeom({
    required this.center,
    required this.majorEnd,
    required this.minorEnd,
  });

  factory PerspectiveCircleGeom.fromPoints(List<Offset> points) {
    final c = points[0];
    final major = points.length > 1 ? points[1] : c;
    final minor = points.length > 2 ? points[2] : _defaultMinor(c, major);
    return PerspectiveCircleGeom(center: c, majorEnd: major, minorEnd: minor);
  }

  static Offset _defaultMinor(Offset center, Offset majorEnd, [double ratio = 0.55]) {
    final majorVec = majorEnd - center;
    final majorLen = majorVec.distance;
    if (majorLen < 1e-6) return center + const Offset(0, 20);
    final perp = Offset(-majorVec.dy, majorVec.dx) / majorLen;
    return center + perp * (majorLen * ratio);
  }

  double get majorRadius => (majorEnd - center).distance;
  double get minorRadius => (minorEnd - center).distance;
  double get rotation => (majorEnd - center).direction;

  Offset get majorNeg => center - (majorEnd - center);
  Offset get minorNeg => center - (minorEnd - center);

  /// Four axis-end handles (easier to stretch the ellipse over a flange).
  /// Order: major+, major-, minor+, minor-
  List<Offset> get axisHandles => [majorEnd, majorNeg, minorEnd, minorNeg];

  /// True circle radius for a circular object under perspective ≈ major semi-axis.
  double get trueRadius => majorRadius;
  double get trueDiameter => majorRadius * 2;
  double get circumference => 2 * math.pi * trueRadius;
  double get area => math.pi * trueRadius * trueRadius;

  /// `clamp` throws when the lower bound is above the upper bound.
  /// A tiny major axis makes `majorLen * 1.5` smaller than 1.
  static double _clampMinor(double requested, double majorLen) {
    final hi = math.max(majorLen * 1.5, 0.0);
    final lo = math.min(1.0, hi);
    final value = requested.isFinite ? requested : lo;
    return value.clamp(lo, hi);
  }

  /// Rebuild points after editing major tip (keeps minor length, perpendicular).
  static List<Offset> withMajor(Offset center, Offset majorEnd, double minorLen) {
    final majorVec = majorEnd - center;
    final majorLen = majorVec.distance;
    if (majorLen < 1e-6) {
      return [center, center + const Offset(40, 0), center + const Offset(0, 22)];
    }
    final unit = majorVec / majorLen;
    final perp = Offset(-unit.dy, unit.dx);
    final mLen = _clampMinor(minorLen, majorLen);
    return [center, majorEnd, center + perp * mLen];
  }

  /// Rebuild points after editing minor tip (project onto major's perpendicular).
  static List<Offset> withMinor(Offset center, Offset majorEnd, Offset finger) {
    final majorVec = majorEnd - center;
    final majorLen = majorVec.distance;
    if (majorLen < 1e-6) {
      return [center, majorEnd, finger];
    }
    final unit = majorVec / majorLen;
    final perp = Offset(-unit.dy, unit.dx);
    final signed = (finger - center).dx * perp.dx + (finger - center).dy * perp.dy;
    final mLen = _clampMinor(signed.abs(), majorLen);
    return [center, majorEnd, center + perp * mLen * signed.sign];
  }

  /// Live drag helper: major follows [finger], minor is default ratio on perpendicular.
  static List<Offset> fromCenterAndMajor(Offset center, Offset finger, [double ratio = 0.55]) {
    return withMajor(center, finger, (finger - center).distance * ratio);
  }
}

/// Axis-aligned rect → 4 corners (TL, TR, BR, BL) for perspective quad editing.
List<Offset> perspectiveRectCorners(Offset a, Offset b) {
  final r = Rect.fromPoints(a, b);
  return [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft];
}

Offset perspectivePolygonCentroid(List<Offset> pts) {
  if (pts.isEmpty) return Offset.zero;
  var sx = 0.0, sy = 0.0;
  for (final p in pts) {
    sx += p.dx;
    sy += p.dy;
  }
  return Offset(sx / pts.length, sy / pts.length);
}
