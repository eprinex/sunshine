class Canvas3dParams {
  final double lengthMm;
  final double diameterMm;
  final double profileSizeMm;
  final double widthMm;
  final double heightMm;
  final int holeCount;
  final double bendAngleDeg;
  final bool longElbow;

  const Canvas3dParams({
    this.lengthMm = 300,
    this.diameterMm = 90,
    this.profileSizeMm = 60,
    this.widthMm = 100,
    this.heightMm = 100,
    this.holeCount = 6,
    this.bendAngleDeg = 90,
    this.longElbow = false,
  });

  double get lengthU => lengthMm / 100;
  double get diameterU => diameterMm / 100;
  double get profileU => profileSizeMm / 100;
  double get widthU => widthMm / 100;
  double get heightU => heightMm / 100;

  static Canvas3dParams fromTemplateId(String templateId) {
    final profileSize = _profileSizeFromId(templateId);
    final diameter = _diameterFromId(templateId);
    final holes = _holesFromId(templateId);
    final longElbow = templateId.contains('long');

    if (templateId == 'cube') {
      return Canvas3dParams(lengthMm: 100, widthMm: 100, heightMm: 100, diameterMm: 90);
    }
    if (templateId == 'prism') {
      return Canvas3dParams(lengthMm: 160, widthMm: 80, heightMm: 60, diameterMm: 90);
    }
    if (templateId == 'pipe') {
      return Canvas3dParams(lengthMm: 400, diameterMm: 90);
    }
    if (templateId.startsWith('prof_')) {
      return Canvas3dParams(lengthMm: 500, profileSizeMm: profileSize.toDouble());
    }
    if (templateId.startsWith('flange_')) {
      return Canvas3dParams(diameterMm: diameter, holeCount: holes, lengthMm: 20);
    }
    if (templateId.startsWith('mill_')) {
      return Canvas3dParams(lengthMm: 600, diameterMm: diameter);
    }
    if (templateId.startsWith('elbow_')) {
      return Canvas3dParams(
        diameterMm: diameter,
        bendAngleDeg: 90,
        longElbow: longElbow,
        lengthMm: longElbow ? 180 : 120,
      );
    }
    return Canvas3dParams(diameterMm: diameter, profileSizeMm: profileSize.toDouble());
  }

  static int _profileSizeFromId(String id) {
    if (id.contains('110')) return 110;
    if (id.contains('90')) return 90;
    if (id.contains('60')) return 60;
    if (id.contains('45')) return 45;
    if (id.contains('33')) return 33;
    return 60;
  }

  static double _diameterFromId(String id) {
    if (id.startsWith('flange_') || id.startsWith('elbow_')) {
      final p = id.split('_');
      if (p.length >= 2) return double.tryParse(p[1]) ?? 90;
    }
    if (id.startsWith('mill_')) {
      return double.tryParse(id.split('_').last) ?? 16;
    }
    return 90;
  }

  static int _holesFromId(String id) {
    if (id.startsWith('flange_')) {
      final p = id.split('_');
      if (p.length >= 3) return int.tryParse(p[2]) ?? 6;
    }
    return 6;
  }

  Canvas3dParams copyWith({
    double? lengthMm,
    double? diameterMm,
    double? profileSizeMm,
    double? widthMm,
    double? heightMm,
    int? holeCount,
    double? bendAngleDeg,
    bool? longElbow,
  }) {
    return Canvas3dParams(
      lengthMm: lengthMm ?? this.lengthMm,
      diameterMm: diameterMm ?? this.diameterMm,
      profileSizeMm: profileSizeMm ?? this.profileSizeMm,
      widthMm: widthMm ?? this.widthMm,
      heightMm: heightMm ?? this.heightMm,
      holeCount: holeCount ?? this.holeCount,
      bendAngleDeg: bendAngleDeg ?? this.bendAngleDeg,
      longElbow: longElbow ?? this.longElbow,
    );
  }

  Map<String, dynamic> toMap() => {
        'lengthMm': lengthMm,
        'diameterMm': diameterMm,
        'profileSizeMm': profileSizeMm,
        'widthMm': widthMm,
        'heightMm': heightMm,
        'holeCount': holeCount,
        'bendAngleDeg': bendAngleDeg,
        'longElbow': longElbow,
      };

  factory Canvas3dParams.fromMap(Map<String, dynamic> map) {
    return Canvas3dParams(
      lengthMm: (map['lengthMm'] as num?)?.toDouble() ?? 300,
      diameterMm: (map['diameterMm'] as num?)?.toDouble() ?? 90,
      profileSizeMm: (map['profileSizeMm'] as num?)?.toDouble() ?? 60,
      widthMm: (map['widthMm'] as num?)?.toDouble() ?? 100,
      heightMm: (map['heightMm'] as num?)?.toDouble() ?? 100,
      holeCount: (map['holeCount'] as num?)?.toInt() ?? 6,
      bendAngleDeg: (map['bendAngleDeg'] as num?)?.toDouble() ?? 90,
      longElbow: map['longElbow'] == true,
    );
  }
}
