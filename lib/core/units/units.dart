enum UnitType { mm, cm, m, inch, ft }

extension UnitTypeX on UnitType {
  String get label => switch (this) {
        UnitType.mm => 'mm',
        UnitType.cm => 'cm',
        UnitType.m => 'm',
        UnitType.inch => 'in',
        UnitType.ft => 'ft',
      };

  static UnitType fromLabel(String s) {
    switch (s) {
      case 'mm':
        return UnitType.mm;
      case 'cm':
        return UnitType.cm;
      case 'm':
        return UnitType.m;
      case 'inch':
      case 'in':
        return UnitType.inch;
      case 'ft':
        return UnitType.ft;
      default:
        return UnitType.cm;
    }
  }
}
