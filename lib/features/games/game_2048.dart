import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Game2048 extends StatefulWidget {
  const Game2048({super.key});

  @override
  State<Game2048> createState() => _Game2048State();
}

class _Game2048State extends State<Game2048>
    with SingleTickerProviderStateMixin {
  static const int gridSize = 4;
  List<List<int>> grid = [];
  int score = 0;
  int bestScore = 0;
  bool gameOver = false;
  bool won = false;

  late AnimationController _moveController;
  final List<_TileAnimation> _animations = [];

  @override
  void initState() {
    super.initState();
    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _initGame();
  }

  @override
  void dispose() {
    _moveController.dispose();
    super.dispose();
  }

  void _initGame() {
    grid = List.generate(gridSize, (_) => List.filled(gridSize, 0));
    score = 0;
    gameOver = false;
    won = false;
    _addRandomTile();
    _addRandomTile();
  }

  void _addRandomTile() {
    final emptyCells = <_Position>[];
    for (int i = 0; i < gridSize; i++) {
      for (int j = 0; j < gridSize; j++) {
        if (grid[i][j] == 0) {
          emptyCells.add(_Position(i, j));
        }
      }
    }

    if (emptyCells.isEmpty) return;

    final random = math.Random();
    final pos = emptyCells[random.nextInt(emptyCells.length)];
    grid[pos.row][pos.col] = random.nextDouble() < 0.9 ? 2 : 4;
  }

  bool _canMove() {
    // Boş hücre var mı?
    for (int i = 0; i < gridSize; i++) {
      for (int j = 0; j < gridSize; j++) {
        if (grid[i][j] == 0) return true;
      }
    }

    // Birleştirilebilir komşu var mı?
    for (int i = 0; i < gridSize; i++) {
      for (int j = 0; j < gridSize; j++) {
        final current = grid[i][j];
        if (j < gridSize - 1 && grid[i][j + 1] == current) return true;
        if (i < gridSize - 1 && grid[i + 1][j] == current) return true;
      }
    }

    return false;
  }

  void _move(Direction direction) {
    if (gameOver) return;

    final oldGrid = grid.map((row) => List<int>.from(row)).toList();
    bool moved = false;

    switch (direction) {
      case Direction.up:
        moved = _moveUp();
        break;
      case Direction.down:
        moved = _moveDown();
        break;
      case Direction.left:
        moved = _moveLeft();
        break;
      case Direction.right:
        moved = _moveRight();
        break;
    }

    if (moved) {
      HapticFeedback.lightImpact();
      _addRandomTile();

      if (!_canMove()) {
        gameOver = true;
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _showGameOverDialog();
        });
      }

      if (score > bestScore) {
        bestScore = score;
      }

      setState(() {});
    }
  }

  bool _moveLeft() {
    bool moved = false;
    for (int i = 0; i < gridSize; i++) {
      final row = grid[i].where((val) => val != 0).toList();
      final merged = <int>[];

      int j = 0;
      while (j < row.length) {
        if (j + 1 < row.length && row[j] == row[j + 1]) {
          final value = row[j] * 2;
          merged.add(value);
          score += value;
          if (value == 2048 && !won) {
            won = true;
            _showWinDialog();
          }
          j += 2;
        } else {
          merged.add(row[j]);
          j++;
        }
      }

      while (merged.length < gridSize) {
        merged.add(0);
      }

      if (grid[i].toString() != merged.toString()) {
        moved = true;
      }
      grid[i] = merged;
    }
    return moved;
  }

  bool _moveRight() {
    bool moved = false;
    for (int i = 0; i < gridSize; i++) {
      final row = grid[i].where((val) => val != 0).toList();
      final merged = <int>[];

      int j = row.length - 1;
      while (j >= 0) {
        if (j - 1 >= 0 && row[j] == row[j - 1]) {
          final value = row[j] * 2;
          merged.insert(0, value);
          score += value;
          if (value == 2048 && !won) {
            won = true;
            _showWinDialog();
          }
          j -= 2;
        } else {
          merged.insert(0, row[j]);
          j--;
        }
      }

      while (merged.length < gridSize) {
        merged.insert(0, 0);
      }

      if (grid[i].toString() != merged.toString()) {
        moved = true;
      }
      grid[i] = merged;
    }
    return moved;
  }

  bool _moveUp() {
    bool moved = false;
    for (int j = 0; j < gridSize; j++) {
      final col = <int>[];
      for (int i = 0; i < gridSize; i++) {
        if (grid[i][j] != 0) col.add(grid[i][j]);
      }

      final merged = <int>[];
      int i = 0;
      while (i < col.length) {
        if (i + 1 < col.length && col[i] == col[i + 1]) {
          final value = col[i] * 2;
          merged.add(value);
          score += value;
          if (value == 2048 && !won) {
            won = true;
            _showWinDialog();
          }
          i += 2;
        } else {
          merged.add(col[i]);
          i++;
        }
      }

      while (merged.length < gridSize) {
        merged.add(0);
      }

      for (int i = 0; i < gridSize; i++) {
        if (grid[i][j] != merged[i]) {
          moved = true;
        }
        grid[i][j] = merged[i];
      }
    }
    return moved;
  }

  bool _moveDown() {
    bool moved = false;
    for (int j = 0; j < gridSize; j++) {
      final col = <int>[];
      for (int i = 0; i < gridSize; i++) {
        if (grid[i][j] != 0) col.add(grid[i][j]);
      }

      final merged = <int>[];
      int i = col.length - 1;
      while (i >= 0) {
        if (i - 1 >= 0 && col[i] == col[i - 1]) {
          final value = col[i] * 2;
          merged.insert(0, value);
          score += value;
          if (value == 2048 && !won) {
            won = true;
            _showWinDialog();
          }
          i -= 2;
        } else {
          merged.insert(0, col[i]);
          i--;
        }
      }

      while (merged.length < gridSize) {
        merged.insert(0, 0);
      }

      for (int i = 0; i < gridSize; i++) {
        if (grid[i][j] != merged[i]) {
          moved = true;
        }
        grid[i][j] = merged[i];
      }
    }
    return moved;
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.emoji_events,
                color: Colors.amber.shade700,
                size: 32,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Kazandın!',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '2048 karosuna ulaştın!',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Text(
              'Skor: $score',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text('Devam Et'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _initGame());
            },
            child: const Text('Yeni Oyun'),
          ),
        ],
      ),
    );
  }

  void _showGameOverDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: const Row(
          children: [
            Icon(Icons.sentiment_dissatisfied, size: 32, color: Colors.red),
            SizedBox(width: 12),
            Text(
              'Oyun Bitti',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Daha fazla hamle yapılamıyor',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Text(
              'Skor: $score',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (bestScore > 0) ...[
              const SizedBox(height: 8),
              Text(
                'En İyi: $bestScore',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.amber.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Çıkış'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _initGame());
            },
            child: const Text('Yeni Oyun'),
          ),
        ],
      ),
    );
  }

  Color _getTileColor(int value) {
    switch (value) {
      case 2:
        return const Color(0xFFEEE4DA);
      case 4:
        return const Color(0xFFEDE0C8);
      case 8:
        return const Color(0xFFF2B179);
      case 16:
        return const Color(0xFFF59563);
      case 32:
        return const Color(0xFFF67C5F);
      case 64:
        return const Color(0xFFF65E3B);
      case 128:
        return const Color(0xFFEDCF72);
      case 256:
        return const Color(0xFFEDCC61);
      case 512:
        return const Color(0xFFEDC850);
      case 1024:
        return const Color(0xFFEDC53F);
      case 2048:
        return const Color(0xFFEDC22E);
      default:
        return const Color(0xFF3C3A32);
    }
  }

  Color _getTextColor(int value) {
    return value <= 4 ? const Color(0xFF776E65) : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8EF),
      appBar: AppBar(
        title: const Text('2048'),
        backgroundColor: const Color(0xFFFAF8EF),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _initGame());
            },
          ),
        ],
      ),
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity! < -300) {
            _move(Direction.up);
          } else if (details.primaryVelocity! > 300) {
            _move(Direction.down);
          }
        },
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity! < -300) {
            _move(Direction.left);
          } else if (details.primaryVelocity! > 300) {
            _move(Direction.right);
          }
        },
        child: Column(
          children: [
            // Skor kartları
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ScoreCard(
                    label: 'SKOR',
                    value: score.toString(),
                  ),
                  const SizedBox(width: 16),
                  _ScoreCard(
                    label: 'EN İYİ',
                    value: bestScore.toString(),
                  ),
                ],
              ),
            ),

            // Oyun tahtası
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFBBADA0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: gridSize,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: gridSize * gridSize,
                      itemBuilder: (context, index) {
                        final row = index ~/ gridSize;
                        final col = index % gridSize;
                        final value = grid[row][col];

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          decoration: BoxDecoration(
                            color: value == 0
                                ? const Color(0xFFCDC1B4)
                                : _getTileColor(value),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: value != 0
                              ? Center(
                                  child: Text(
                                    value.toString(),
                                    style: TextStyle(
                                      fontSize: value < 100
                                          ? 48
                                          : value < 1000
                                              ? 40
                                              : 32,
                                      fontWeight: FontWeight.w900,
                                      color: _getTextColor(value),
                                    ),
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // Yönergeler
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text(
                    'Kaydırarak karoları hareket ettir',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF776E65),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Aynı sayıları birleştir ve 2048\'e ulaş!',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF776E65),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ArrowButton(
                        icon: Icons.keyboard_arrow_up,
                        onPressed: () => _move(Direction.up),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ArrowButton(
                        icon: Icons.keyboard_arrow_left,
                        onPressed: () => _move(Direction.left),
                      ),
                      const SizedBox(width: 80),
                      _ArrowButton(
                        icon: Icons.keyboard_arrow_right,
                        onPressed: () => _move(Direction.right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ArrowButton(
                        icon: Icons.keyboard_arrow_down,
                        onPressed: () => _move(Direction.down),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final String label;
  final String value;

  const _ScoreCard({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFBBADA0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFFEEE4DA),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _ArrowButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFBBADA0),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        iconSize: 32,
        icon: Icon(icon),
        color: Colors.white,
        onPressed: onPressed,
      ),
    );
  }
}

enum Direction { up, down, left, right }

class _Position {
  final int row;
  final int col;
  _Position(this.row, this.col);
}

class _TileAnimation {
  final int row;
  final int col;
  final int value;
  _TileAnimation(this.row, this.col, this.value);
}
