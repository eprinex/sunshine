/// Grid cell index — immutable.
class GridPos {
  final int r;
  final int c;

  const GridPos(this.r, this.c);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridPos && r == other.r && c == other.c;

  @override
  int get hashCode => Object.hash(r, c);

  @override
  String toString() => '($r,$c)';
}

/// Walls on the south and east edges of a cell (north/west from neighbors).
class CellWalls {
  final bool south;
  final bool east;

  const CellWalls({this.south = true, this.east = true});

  CellWalls copyWith({bool? south, bool? east}) => CellWalls(
        south: south ?? this.south,
        east: east ?? this.east,
      );
}

/// Complete maze — immutable domain model.
class MazeGrid {
  final int rows;
  final int cols;
  final int seed;
  final SunShapeType shape;
  final List<bool> inside; // row-major, length rows*cols
  final List<CellWalls> walls; // only meaningful for inside cells
  final GridPos entry;
  final GridPos exit;
  final double cellSize; // logical paint size per cell

  const MazeGrid({
    required this.rows,
    required this.cols,
    required this.seed,
    required this.shape,
    required this.inside,
    required this.walls,
    required this.entry,
    required this.exit,
    this.cellSize = 28,
  });

  int index(int r, int c) => r * cols + c;

  bool isInside(int r, int c) {
    if (r < 0 || c < 0 || r >= rows || c >= cols) return false;
    return inside[index(r, c)];
  }

  bool hasWallBetween(GridPos a, GridPos b) {
    if (!isInside(a.r, a.c) || !isInside(b.r, b.c)) return true;
    final dr = b.r - a.r;
    final dc = b.c - a.c;
    if (dr == 1 && dc == 0) return walls[index(a.r, a.c)].south;
    if (dr == -1 && dc == 0) return walls[index(b.r, b.c)].south;
    if (dc == 1 && dr == 0) return walls[index(a.r, a.c)].east;
    if (dc == -1 && dr == 0) return walls[index(b.r, b.c)].east;
    return true;
  }

  double get width => cols * cellSize;
  double get height => rows * cellSize;
}

// ignore: unused_import — used via type in MazeGrid
import 'package:sunshine_life_hub/features/games/sun_labyrinth/domain/enums/sun_labyrinth_enums.dart';
