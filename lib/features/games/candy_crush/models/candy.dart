import 'candy_type.dart';

class Candy {
  final int id;
  final CandyType type;
  final SpecialCandyType specialType;
  final int row;
  final int col;
  bool isMatched;
  bool isMoving;

  Candy({
    required this.id,
    required this.type,
    this.specialType = SpecialCandyType.none,
    required this.row,
    required this.col,
    this.isMatched = false,
    this.isMoving = false,
  });

  Candy copyWith({
    int? id,
    CandyType? type,
    SpecialCandyType? specialType,
    int? row,
    int? col,
    bool? isMatched,
    bool? isMoving,
  }) {
    return Candy(
      id: id ?? this.id,
      type: type ?? this.type,
      specialType: specialType ?? this.specialType,
      row: row ?? this.row,
      col: col ?? this.col,
      isMatched: isMatched ?? this.isMatched,
      isMoving: isMoving ?? this.isMoving,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Candy && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
