import 'candy.dart';
import 'candy_type.dart';

class Cell {
  final int row;
  final int col;
  final CellType type;
  Candy? candy;
  int iceLevel; // 0 = no ice, 1-3 = ice layers

  Cell({
    required this.row,
    required this.col,
    required this.type,
    this.candy,
    this.iceLevel = 0,
  });

  bool get isEmpty => candy == null && type == CellType.candy;
  bool get isBlocked => type == CellType.stone || type == CellType.empty;
  bool get hasIce => iceLevel > 0;
  bool get isLocked => type == CellType.locked;
  bool get isChocolate => type == CellType.chocolate;

  Cell copyWith({
    int? row,
    int? col,
    CellType? type,
    Candy? candy,
    int? iceLevel,
    bool clearCandy = false,
  }) {
    return Cell(
      row: row ?? this.row,
      col: col ?? this.col,
      type: type ?? this.type,
      candy: clearCandy ? null : (candy ?? this.candy),
      iceLevel: iceLevel ?? this.iceLevel,
    );
  }
}
