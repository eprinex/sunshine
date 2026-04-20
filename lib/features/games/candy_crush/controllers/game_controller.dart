import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/candy.dart';
import '../models/candy_type.dart';
import '../models/cell.dart';
import '../models/game_state.dart';
import '../models/special_item.dart';

class GameController extends Notifier<GameState> {
  final _random = math.Random();
  int _candyIdCounter = 0;
  int _specialItemIdCounter = 0;

  @override
  GameState build() {
    const rows = 9;  // 8'den 9'a çıkardık
    const cols = 9;  // 8'den 9'a çıkardık
    
    // Grid'i match olmadan oluştur
    final newGrid = List.generate(
      rows,
      (r) => List.generate(
        cols,
        (c) => Cell(
          row: r,
          col: c,
          type: CellType.candy,
          candy: _createRandomCandy(r, c),
        ),
      ),
    );

    // İlk durumda match olmamasını sağla
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        while (_wouldCreateMatch(newGrid, r, c, rows, cols)) {
          newGrid[r][c] = newGrid[r][c].copyWith(
            candy: _createRandomCandy(r, c),
          );
        }
      }
    }

    return GameState(
      grid: newGrid,
      rows: rows,
      cols: cols,
      moves: 30,  // 25'ten 30'a çıkardık
      movesLeft: 30,
      targetScore: 8000,  // 5000'den 8000'e çıkardık
      specialItems: _generateInitialSpecialItems(), // Başlangıç özel itemleri
    );
  }

  List<SpecialItem> _generateInitialSpecialItems() {
    // Oyun başında 3 rastgele özel item ver
    final availableTypes = [
      SpecialItemType.timeFreezer,
      SpecialItemType.multiplier,
      SpecialItemType.wildCard,
    ];

    return availableTypes.map((type) {
      return SpecialItem(
        id: _specialItemIdCounter++,
        type: type,
        row: 0,
        col: 0,
        remainingUses: type == SpecialItemType.multiplier ? 3 : 5,
      );
    }).toList();
  }

  Candy _createRandomCandy(int row, int col) {
    final types = CandyType.values;
    return Candy(
      id: _candyIdCounter++,
      type: types[_random.nextInt(types.length)],
      row: row,
      col: col,
    );
  }

  bool _wouldCreateMatch(List<List<Cell>> grid, int row, int col, int rows, int cols) {
    final candy = grid[row][col].candy;
    if (candy == null) return false;

    // Yatay kontrol
    int horizontalCount = 1;
    for (int c = col - 1; c >= 0; c--) {
      if (grid[row][c].candy?.type == candy.type) {
        horizontalCount++;
      } else {
        break;
      }
    }
    for (int c = col + 1; c < cols; c++) {
      if (grid[row][c].candy?.type == candy.type) {
        horizontalCount++;
      } else {
        break;
      }
    }
    if (horizontalCount >= 3) return true;

    // Dikey kontrol
    int verticalCount = 1;
    for (int r = row - 1; r >= 0; r--) {
      if (grid[r][col].candy?.type == candy.type) {
        verticalCount++;
      } else {
        break;
      }
    }
    for (int r = row + 1; r < rows; r++) {
      if (grid[r][col].candy?.type == candy.type) {
        verticalCount++;
      } else {
        break;
      }
    }
    return verticalCount >= 3;
  }

  Future<void> swapCandies(int row1, int col1, int row2, int col2) async {
    if (state.status != GameStatus.idle) return;
    if (state.movesLeft <= 0) return;

    // Özel şeker kontrolü
    final candy1 = state.grid[row1][col1].candy;
    final candy2 = state.grid[row2][col2].candy;
    
    if (candy1?.specialType != SpecialCandyType.none) {
      await _activateSpecialCandy(row1, col1, candy1!.specialType);
      return;
    }
    
    if (candy2?.specialType != SpecialCandyType.none) {
      await _activateSpecialCandy(row2, col2, candy2!.specialType);
      return;
    }

    final isAdjacent = (row1 == row2 && (col1 - col2).abs() == 1) ||
        (col1 == col2 && (row1 - row2).abs() == 1);
    if (!isAdjacent) return;

    state = state.copyWith(status: GameStatus.swapping);

    final newGrid = _copyGrid(state.grid);
    final temp = newGrid[row1][col1].candy;
    newGrid[row1][col1] = newGrid[row1][col1].copyWith(
      candy: newGrid[row2][col2].candy?.copyWith(row: row1, col: col1),
    );
    newGrid[row2][col2] = newGrid[row2][col2].copyWith(
      candy: temp?.copyWith(row: row2, col: col2),
    );

    state = state.copyWith(grid: newGrid);
    await Future.delayed(const Duration(milliseconds: 200));

    final hasMatch = _findMatches().isNotEmpty;
    if (!hasMatch) {
      final revertGrid = _copyGrid(state.grid);
      final temp2 = revertGrid[row1][col1].candy;
      revertGrid[row1][col1] = revertGrid[row1][col1].copyWith(
        candy: revertGrid[row2][col2].candy?.copyWith(row: row1, col: col1),
      );
      revertGrid[row2][col2] = revertGrid[row2][col2].copyWith(
        candy: temp2?.copyWith(row: row2, col: col2),
      );
      state = state.copyWith(grid: revertGrid, status: GameStatus.idle);
      return;
    }

    state = state.copyWith(movesLeft: state.movesLeft - 1);
    await _processCascade();
  }

  Future<void> _activateSpecialCandy(int row, int col, SpecialCandyType specialType) async {
    state = state.copyWith(status: GameStatus.matching, movesLeft: state.movesLeft - 1);
    
    final newGrid = _copyGrid(state.grid);
    final matchesToClear = <(int, int)>{};

    switch (specialType) {
      case SpecialCandyType.bomb:
        // 3x3 alan patlatır
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            final nr = row + dr;
            final nc = col + dc;
            if (nr >= 0 && nr < state.rows && nc >= 0 && nc < state.cols) {
              matchesToClear.add((nr, nc));
            }
          }
        }
        break;

      case SpecialCandyType.horizontalLine:
        // Tüm satırı patlatır
        for (int c = 0; c < state.cols; c++) {
          matchesToClear.add((row, c));
        }
        break;

      case SpecialCandyType.verticalLine:
        // Tüm sütunu patlatır
        for (int r = 0; r < state.rows; r++) {
          matchesToClear.add((r, col));
        }
        break;

      case SpecialCandyType.colorBomb:
        // Aynı renkteki tüm şekerleri patlatır
        final targetColor = newGrid[row][col].candy?.type;
        if (targetColor != null) {
          for (int r = 0; r < state.rows; r++) {
            for (int c = 0; c < state.cols; c++) {
              if (newGrid[r][c].candy?.type == targetColor) {
                matchesToClear.add((r, c));
              }
            }
          }
        }
        break;

      case SpecialCandyType.none:
        break;
    }

    // Patlayan şekerleri temizle
    for (final pos in matchesToClear) {
      newGrid[pos.$1][pos.$2] = newGrid[pos.$1][pos.$2].copyWith(clearCandy: true);
    }

    // Puan ver
    final score = matchesToClear.length * 25; // Özel şekerler daha fazla puan
    state = state.copyWith(
      grid: newGrid,
      score: state.score + score,
    );

    await Future.delayed(const Duration(milliseconds: 400));
    await _applyGravity();
    await _processCascade();
  }

  Future<void> _processCascade() async {
    int comboCount = 0;

    while (true) {
      final matches = _findMatches();
      if (matches.isEmpty) break;

      comboCount++;
      
      // Time Freezer aktifse combo sıfırlanmaz
      final actualCombo = state.activeSpecialItem?.type == SpecialItemType.timeFreezer 
          ? math.max(comboCount, state.comboCount)
          : comboCount;
      
      state = state.copyWith(status: GameStatus.matching, comboCount: actualCombo);

      // Özel şeker oluşturma kontrolü
      _checkForSpecialCandyCreation(matches);

      final baseScore = matches.length * 10;
      final comboBonus = actualCombo > 1 ? (actualCombo - 1) * 50 : 0;
      final totalScore = (baseScore + comboBonus) * state.scoreMultiplier;
      state = state.copyWith(score: state.score + totalScore);

      // Multiplier item kullanımını azalt
      if (state.activeSpecialItem?.type == SpecialItemType.multiplier) {
        _deactivateSpecialItem();
      }

      final newGrid = _copyGrid(state.grid);
      
      // Chain Reaction aktifse komşu şekerleri de patlatır
      if (state.activeSpecialItem?.type == SpecialItemType.chainReaction) {
        final chainMatches = <(int, int)>{};
        for (final pos in matches) {
          chainMatches.add(pos);
          // Komşu şekerleri ekle
          for (int dr = -1; dr <= 1; dr++) {
            for (int dc = -1; dc <= 1; dc++) {
              final nr = pos.$1 + dr;
              final nc = pos.$2 + dc;
              if (nr >= 0 && nr < state.rows && nc >= 0 && nc < state.cols) {
                if (newGrid[nr][nc].candy != null) {
                  chainMatches.add((nr, nc));
                }
              }
            }
          }
        }
        
        for (final pos in chainMatches) {
          newGrid[pos.$1][pos.$2] = newGrid[pos.$1][pos.$2].copyWith(clearCandy: true);
        }
      } else {
        for (final pos in matches) {
          newGrid[pos.$1][pos.$2] = newGrid[pos.$1][pos.$2].copyWith(clearCandy: true);
        }
      }
      
      state = state.copyWith(grid: newGrid);
      await Future.delayed(const Duration(milliseconds: 300));

      state = state.copyWith(status: GameStatus.falling);
      await _applyGravity();
      await Future.delayed(const Duration(milliseconds: 400));
    }

    if (state.score >= state.targetScore) {
      state = state.copyWith(status: GameStatus.won);
    } else if (state.movesLeft <= 0) {
      state = state.copyWith(status: GameStatus.lost);
    } else {
      // Time Freezer aktif değilse combo sıfırla
      final finalCombo = state.activeSpecialItem?.type == SpecialItemType.timeFreezer ? state.comboCount : 0;
      state = state.copyWith(status: GameStatus.idle, comboCount: finalCombo);
    }
  }

  void _checkForSpecialCandyCreation(List<(int, int)> matches) {
    if (matches.length >= 5) {
      // 5+ eşleşme = Renk Bombası
      final centerPos = matches[matches.length ~/ 2];
      _createSpecialCandy(centerPos.$1, centerPos.$2, SpecialCandyType.colorBomb);
    } else if (matches.length == 4) {
      // 4 eşleşme = Bomba
      final centerPos = matches[matches.length ~/ 2];
      _createSpecialCandy(centerPos.$1, centerPos.$2, SpecialCandyType.bomb);
    } else if (matches.length >= 3) {
      // 3 eşleşme = Çizgi (yatay/dikey)
      final isHorizontal = matches.every((pos) => pos.$1 == matches[0].$1);
      final centerPos = matches[matches.length ~/ 2];
      _createSpecialCandy(
        centerPos.$1, 
        centerPos.$2, 
        isHorizontal ? SpecialCandyType.horizontalLine : SpecialCandyType.verticalLine
      );
    }
  }

  void _createSpecialCandy(int row, int col, SpecialCandyType specialType) {
    final newGrid = _copyGrid(state.grid);
    final currentCandy = newGrid[row][col].candy;
    
    if (currentCandy != null) {
      newGrid[row][col] = newGrid[row][col].copyWith(
        candy: currentCandy.copyWith(specialType: specialType),
      );
      state = state.copyWith(grid: newGrid);
    }
  }

  List<(int, int)> _findMatches() {
    final matches = <(int, int)>{};

    for (int r = 0; r < state.rows; r++) {
      for (int c = 0; c < state.cols - 2; c++) {
        final c1 = state.grid[r][c].candy;
        final c2 = state.grid[r][c + 1].candy;
        final c3 = state.grid[r][c + 2].candy;
        if (c1 != null && c2 != null && c3 != null && c1.type == c2.type && c2.type == c3.type) {
          matches.addAll([(r, c), (r, c + 1), (r, c + 2)]);
          int extra = c + 3;
          while (extra < state.cols && state.grid[r][extra].candy?.type == c1.type) {
            matches.add((r, extra));
            extra++;
          }
        }
      }
    }

    for (int c = 0; c < state.cols; c++) {
      for (int r = 0; r < state.rows - 2; r++) {
        final c1 = state.grid[r][c].candy;
        final c2 = state.grid[r + 1][c].candy;
        final c3 = state.grid[r + 2][c].candy;
        if (c1 != null && c2 != null && c3 != null && c1.type == c2.type && c2.type == c3.type) {
          matches.addAll([(r, c), (r + 1, c), (r + 2, c)]);
          int extra = r + 3;
          while (extra < state.rows && state.grid[extra][c].candy?.type == c1.type) {
            matches.add((extra, c));
            extra++;
          }
        }
      }
    }

    return matches.toList();
  }

  Future<void> _applyGravity() async {
    final newGrid = _copyGrid(state.grid);

    for (int c = 0; c < state.cols; c++) {
      final candies = <Candy>[];
      for (int r = state.rows - 1; r >= 0; r--) {
        if (newGrid[r][c].candy != null) {
          candies.add(newGrid[r][c].candy!);
        }
      }

      int targetRow = state.rows - 1;
      for (final candy in candies) {
        newGrid[targetRow][c] = newGrid[targetRow][c].copyWith(
          candy: candy.copyWith(row: targetRow, col: c),
        );
        targetRow--;
      }

      while (targetRow >= 0) {
        newGrid[targetRow][c] = newGrid[targetRow][c].copyWith(
          candy: _createRandomCandy(targetRow, c),
        );
        targetRow--;
      }
    }

    state = state.copyWith(grid: newGrid);
  }

  List<List<Cell>> _copyGrid(List<List<Cell>> grid) {
    return List.generate(
      grid.length,
      (r) => List.generate(grid[r].length, (c) => grid[r][c].copyWith()),
    );
  }

  void resetGame() {
    _candyIdCounter = 0;
    _specialItemIdCounter = 0;
    ref.invalidateSelf();
  }

  // Özel item aktivasyonu
  void activateSpecialItem(SpecialItem item) {
    if (state.status != GameStatus.idle) return;
    if (state.activeSpecialItem != null) return; // Zaten aktif bir item varsa

    state = state.copyWith(activeSpecialItem: item);

    // Hemen etkili olan özel güçler
    switch (item.type) {
      case SpecialItemType.timeFreezer:
        // Combo sayacı 5 hamle boyunca sıfırlanmayacak (pasif etki)
        break;
      case SpecialItemType.multiplier:
        // Sonraki 3 eşleşmede 2x puan (pasif etki)
        state = state.copyWith(scoreMultiplier: 2);
        break;
      case SpecialItemType.rainbowCascade:
        _executeRainbowCascade();
        break;
      case SpecialItemType.gravityReverse:
        _executeGravityReverse();
        break;
      default:
        // Diğerleri kullanıcı etkileşimi bekler
        break;
    }
  }

  // Renk değiştirici
  void executeColorSwap((int, int) pos1, (int, int) pos2) {
    final candy1 = state.grid[pos1.$1][pos1.$2].candy;
    final candy2 = state.grid[pos2.$1][pos2.$2].candy;
    
    if (candy1 == null || candy2 == null) return;

    final type1 = candy1.type;
    final type2 = candy2.type;

    // Tüm tahtada bu iki rengi değiştir
    final newGrid = _copyGrid(state.grid);
    for (int r = 0; r < state.rows; r++) {
      for (int c = 0; c < state.cols; c++) {
        final candy = newGrid[r][c].candy;
        if (candy != null) {
          if (candy.type == type1) {
            newGrid[r][c] = newGrid[r][c].copyWith(
              candy: candy.copyWith(type: type2),
            );
          } else if (candy.type == type2) {
            newGrid[r][c] = newGrid[r][c].copyWith(
              candy: candy.copyWith(type: type1),
            );
          }
        }
      }
    }

    state = state.copyWith(grid: newGrid);
    _deactivateSpecialItem();
    _processCascade();
  }

  // Manyetik çekim
  void executeMagneticPull(CandyType targetColor) {
    final newGrid = _copyGrid(state.grid);
    
    // Hedef renkteki şekerleri merkeze doğru çek
    final centerRow = state.rows ~/ 2;
    final centerCol = state.cols ~/ 2;
    
    final targetCandies = <Candy>[];
    
    // Hedef renkteki şekerleri topla
    for (int r = 0; r < state.rows; r++) {
      for (int c = 0; c < state.cols; c++) {
        final candy = newGrid[r][c].candy;
        if (candy != null && candy.type == targetColor) {
          targetCandies.add(candy);
          newGrid[r][c] = newGrid[r][c].copyWith(clearCandy: true);
        }
      }
    }

    // Merkez etrafına yerleştir
    int placed = 0;
    for (int radius = 0; radius < 4 && placed < targetCandies.length; radius++) {
      for (int dr = -radius; dr <= radius && placed < targetCandies.length; dr++) {
        for (int dc = -radius; dc <= radius && placed < targetCandies.length; dc++) {
          if (dr.abs() == radius || dc.abs() == radius) {
            final newR = centerRow + dr;
            final newC = centerCol + dc;
            if (newR >= 0 && newR < state.rows && newC >= 0 && newC < state.cols) {
              if (newGrid[newR][newC].candy == null) {
                newGrid[newR][newC] = newGrid[newR][newC].copyWith(
                  candy: targetCandies[placed].copyWith(row: newR, col: newC),
                );
                placed++;
              }
            }
          }
        }
      }
    }

    state = state.copyWith(grid: newGrid);
    _deactivateSpecialItem();
    Future.delayed(const Duration(milliseconds: 500), () => _applyGravity());
  }

  // Joker ile takas
  void swapCandiesWithWildCard(int row1, int col1, int row2, int col2) {
    // Joker ile herhangi iki şeker değiştirilebilir (komşu olmasına gerek yok)
    final newGrid = _copyGrid(state.grid);
    final temp = newGrid[row1][col1].candy;
    newGrid[row1][col1] = newGrid[row1][col1].copyWith(
      candy: newGrid[row2][col2].candy?.copyWith(row: row1, col: col1),
    );
    newGrid[row2][col2] = newGrid[row2][col2].copyWith(
      candy: temp?.copyWith(row: row2, col: col2),
    );

    state = state.copyWith(grid: newGrid, movesLeft: state.movesLeft - 1);
    _deactivateSpecialItem();
    _processCascade();
  }

  // Zincirleme reaksiyon ile takas
  void swapCandiesWithChainReaction(int row1, int col1, int row2, int col2) {
    // Normal takas yap
    swapCandies(row1, col1, row2, col2);
    // Zincirleme efekt _processCascade içinde uygulanacak
  }

  Future<void> _executeGravityReverse() async {
    // Yerçekimini tersine çevir - şekerler yukarı düşsün
    final newGrid = _copyGrid(state.grid);

    for (int c = 0; c < state.cols; c++) {
      final candies = <Candy>[];
      for (int r = 0; r < state.rows; r++) {
        if (newGrid[r][c].candy != null) {
          candies.add(newGrid[r][c].candy!);
          newGrid[r][c] = newGrid[r][c].copyWith(clearCandy: true);
        }
      }

      // Yukarıdan başlayarak yerleştir
      int targetRow = 0;
      for (final candy in candies) {
        newGrid[targetRow][c] = newGrid[targetRow][c].copyWith(
          candy: candy.copyWith(row: targetRow, col: c),
        );
        targetRow++;
      }

      // Boş yerleri alttan doldur
      while (targetRow < state.rows) {
        newGrid[targetRow][c] = newGrid[targetRow][c].copyWith(
          candy: _createRandomCandy(targetRow, c),
        );
        targetRow++;
      }
    }

    state = state.copyWith(grid: newGrid);
    _deactivateSpecialItem();
    await Future.delayed(const Duration(milliseconds: 800));
    await _processCascade();
  }

  Future<void> _executeRainbowCascade() async {
    // Tüm renkleri sırayla patlatır
    for (final candyType in CandyType.values) {
      final matches = <(int, int)>[];
      for (int r = 0; r < state.rows; r++) {
        for (int c = 0; c < state.cols; c++) {
          if (state.grid[r][c].candy?.type == candyType) {
            matches.add((r, c));
          }
        }
      }

      if (matches.isNotEmpty) {
        final newGrid = _copyGrid(state.grid);
        for (final pos in matches) {
          newGrid[pos.$1][pos.$2] = newGrid[pos.$1][pos.$2].copyWith(clearCandy: true);
        }
        state = state.copyWith(
          grid: newGrid,
          score: state.score + matches.length * 20,
        );
        await Future.delayed(const Duration(milliseconds: 200));
        await _applyGravity();
      }
    }

    // Item kullanımını bitir
    _deactivateSpecialItem();
  }

  void _deactivateSpecialItem() {
    if (state.activeSpecialItem == null) return;

    final updatedItems = state.specialItems.map((item) {
      if (item.id == state.activeSpecialItem!.id) {
        final newUses = item.remainingUses - 1;
        if (newUses <= 0) {
          return null; // Item tükendi, listeden çıkar
        }
        return item.copyWith(remainingUses: newUses);
      }
      return item;
    }).whereType<SpecialItem>().toList();

    state = state.copyWith(
      specialItems: updatedItems,
      clearActiveItem: true,
      scoreMultiplier: 1, // Çarpanı sıfırla
    );
  }
}

final gameControllerProvider = NotifierProvider<GameController, GameState>(() {
  return GameController();
});
