import 'dart:math';

import 'package:flutter/material.dart';

enum ArrowDir { up, down, left, right }

extension ArrowDirX on ArrowDir {
  int get dr => switch (this) {
        ArrowDir.up => -1,
        ArrowDir.down => 1,
        ArrowDir.left => 0,
        ArrowDir.right => 0,
      };

  int get dc => switch (this) {
        ArrowDir.up => 0,
        ArrowDir.down => 0,
        ArrowDir.left => -1,
        ArrowDir.right => 1,
      };

  IconData get icon => switch (this) {
        ArrowDir.up => Icons.arrow_upward_rounded,
        ArrowDir.down => Icons.arrow_downward_rounded,
        ArrowDir.left => Icons.arrow_back_rounded,
        ArrowDir.right => Icons.arrow_forward_rounded,
      };
}

class SunArrowCell {
  final ArrowDir dir;
  const SunArrowCell(this.dir);
}

class SunArrowsBoard {
  final int rows;
  final int cols;
  final List<SunArrowCell?> cells;

  SunArrowsBoard({
    required this.rows,
    required this.cols,
    required this.cells,
  }) : assert(cells.length == rows * cols);

  factory SunArrowsBoard.empty(int rows, int cols) {
    return SunArrowsBoard(
      rows: rows,
      cols: cols,
      cells: List<SunArrowCell?>.filled(rows * cols, null),
    );
  }

  int index(int r, int c) => r * cols + c;

  SunArrowCell? at(int r, int c) {
    if (r < 0 || c < 0 || r >= rows || c >= cols) return null;
    return cells[index(r, c)];
  }

  void setAt(int r, int c, SunArrowCell? cell) {
    cells[index(r, c)] = cell;
  }

  int get arrowCount => cells.where((c) => c != null).length;

  bool get isCleared => arrowCount == 0;

  bool canExit(int r, int c) {
    final cell = at(r, c);
    if (cell == null) return false;
    var nr = r + cell.dir.dr;
    var nc = c + cell.dir.dc;
    while (nr >= 0 && nc >= 0 && nr < rows && nc < cols) {
      if (at(nr, nc) != null) return false;
      nr += cell.dir.dr;
      nc += cell.dir.dc;
    }
    return true;
  }

  /// Çıkış yolu hücreleri (başlangıç dahil, tahta dışı hariç).
  List<(int, int)> exitPath(int r, int c) {
    final cell = at(r, c);
    if (cell == null) return const [];
    final path = <(int, int)>[(r, c)];
    var nr = r + cell.dir.dr;
    var nc = c + cell.dir.dc;
    while (nr >= 0 && nc >= 0 && nr < rows && nc < cols) {
      if (at(nr, nc) != null) return const [];
      path.add((nr, nc));
      nr += cell.dir.dr;
      nc += cell.dir.dc;
    }
    return path;
  }

  /// Animasyon bitiş noktası: tahtanın biraz dışındaki hücre indeksi.
  (int, int) exitTarget(int r, int c) {
    final cell = at(r, c);
    if (cell == null) return (r, c);
    return switch (cell.dir) {
      ArrowDir.up => (-1, c),
      ArrowDir.down => (rows, c),
      ArrowDir.left => (r, -1),
      ArrowDir.right => (r, cols),
    };
  }

  List<(int, int)> validMoves() {
    final out = <(int, int)>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (at(r, c) != null && canExit(r, c)) out.add((r, c));
      }
    }
    return out;
  }

  bool removeIfValid(int r, int c) {
    if (!canExit(r, c)) return false;
    setAt(r, c, null);
    return true;
  }
}

class SunArrowsLevel {
  final int number;
  final int rows;
  final int cols;
  final List<SunArrowCell?> cells;
  final int hearts;

  const SunArrowsLevel({
    required this.number,
    required this.rows,
    required this.cols,
    required this.cells,
    this.hearts = 3,
  });

  SunArrowsBoard toBoard() => SunArrowsBoard(
        rows: rows,
        cols: cols,
        cells: List<SunArrowCell?>.from(cells),
      );
}

class SunArrowsLevelBank {
  static const int totalLevels = 60;

  static SunArrowsLevel level(int number) {
    final n = number.clamp(1, totalLevels);
    return _generate(n);
  }

  /// Tersine inşa → her yerleştirilen okun çıkış yolu açıktır (çözülebilir).
  static SunArrowsLevel _generate(int number) {
    final rng = Random(number * 7919 + 42);
    final size = number <= 8
        ? 4
        : number <= 20
            ? 5
            : number <= 35
                ? 6
                : number <= 50
                    ? 7
                    : 8;
    final arrowTarget = (size * size * (0.28 + number * 0.006))
        .round()
        .clamp(4, size * size - 2);
    final hearts = number <= 40 ? 3 : 2;

    final board = SunArrowsBoard.empty(size, size);
    final dirs = ArrowDir.values;
    var placed = 0;
    var attempts = 0;
    while (placed < arrowTarget && attempts < 8000) {
      attempts++;
      final r = rng.nextInt(size);
      final c = rng.nextInt(size);
      if (board.at(r, c) != null) continue;
      final dir = dirs[rng.nextInt(dirs.length)];
      board.setAt(r, c, SunArrowCell(dir));
      if (board.canExit(r, c)) {
        placed++;
      } else {
        board.setAt(r, c, null);
      }
    }

    if (placed < 3) {
      for (final d in dirs) {
        for (var i = 0; i < size && placed < 3; i++) {
          final r = d == ArrowDir.up
              ? size - 1
              : d == ArrowDir.down
                  ? 0
                  : i;
          final c = d == ArrowDir.left
              ? size - 1
              : d == ArrowDir.right
                  ? 0
                  : i;
          if (board.at(r, c) == null) {
            board.setAt(r, c, SunArrowCell(d));
            if (board.canExit(r, c)) {
              placed++;
            } else {
              board.setAt(r, c, null);
            }
          }
        }
      }
    }

    return SunArrowsLevel(
      number: number,
      rows: size,
      cols: size,
      cells: board.cells,
      hearts: hearts,
    );
  }
}
