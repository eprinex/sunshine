import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/game_controller.dart';
import '../models/game_state.dart';
import 'candy_widget.dart';

class GameBoard extends ConsumerStatefulWidget {
  const GameBoard({super.key});

  @override
  ConsumerState<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends ConsumerState<GameBoard> {
  int? selectedRow;
  int? selectedCol;

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameControllerProvider);
    final controller = ref.read(gameControllerProvider.notifier);

    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth;
        final cellSize = boardSize / gameState.cols;

        return Container(
          width: boardSize,
          height: boardSize,
          decoration: BoxDecoration(
            color: Colors.purple.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.purple.shade200, width: 3),
          ),
          child: Stack(
            children: [
              // Grid background
              ...List.generate(
                gameState.rows * gameState.cols,
                (index) {
                  final row = index ~/ gameState.cols;
                  final col = index % gameState.cols;
                  return Positioned(
                    left: col * cellSize,
                    top: row * cellSize,
                    width: cellSize,
                    height: cellSize,
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                },
              ),

              // Candies
              ...List.generate(
                gameState.rows,
                (row) => List.generate(
                  gameState.cols,
                  (col) {
                    final cell = gameState.grid[row][col];
                    if (cell.candy == null) return const SizedBox.shrink();

                    final isSelected =
                        selectedRow == row && selectedCol == col;

                    return AnimatedPositioned(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                      left: col * cellSize + cellSize * 0.1,
                      top: row * cellSize + cellSize * 0.1,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 150),
                        scale: isSelected ? 1.1 : 1.0,
                        child: CandyWidget(
                          candy: cell.candy!,
                          size: cellSize * 0.8,
                          onTap: gameState.status == GameStatus.idle
                              ? () => _onCandyTap(row, col, controller)
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ).expand((e) => e),

              // Combo indicator
              if (gameState.comboCount > 1)
                Positioned(
                  top: 20,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade600,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Text(
                        'COMBO x${gameState.comboCount}! 🔥',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _onCandyTap(int row, int col, GameController controller) {
    if (selectedRow == null || selectedCol == null) {
      // İlk seçim
      setState(() {
        selectedRow = row;
        selectedCol = col;
      });
    } else {
      // İkinci seçim - swap yap
      controller.swapCandies(selectedRow!, selectedCol!, row, col);
      setState(() {
        selectedRow = null;
        selectedCol = null;
      });
    }
  }
}
