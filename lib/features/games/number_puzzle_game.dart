import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class NumberPuzzleGame extends StatefulWidget {
  const NumberPuzzleGame({super.key});
  @override
  State<NumberPuzzleGame> createState() => _NumberPuzzleGameState();
}

class _NumberPuzzleGameState extends State<NumberPuzzleGame>
    with TickerProviderStateMixin {
  List<List<int>> board = [];
  int emptyRow = 3;
  int emptyCol = 3;
  int moves = 0;
  bool gameWon = false;
  int gridSize = 4;
  int elapsedSeconds = 0;
  Timer? _timer;
  bool _isPlaying = false;
  int _bestMoves = 0;
  int _bestTime = 0;

  late AnimationController _tileAnimController;
  late AnimationController _winAnimController;
  int? _animatingTileRow;
  int? _animatingTileCol;

  @override
  void initState() {
    super.initState();
    _tileAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _winAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _initializeBoard();
    _shuffleBoard();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tileAnimController.dispose();
    _winAnimController.dispose();
    super.dispose();
  }

  void _initializeBoard() {
    board = List.generate(
      gridSize,
      (i) => List.generate(gridSize, (j) => i * gridSize + j + 1),
    );
    board[gridSize - 1][gridSize - 1] = 0;
    emptyRow = gridSize - 1;
    emptyCol = gridSize - 1;
  }

  void _shuffleBoard() {
    final random = math.Random();

    // 1000 rastgele geçerli hamle yap
    for (int i = 0; i < 1000; i++) {
      List<List<int>> possibleMoves = _getPossibleMoves();
      if (possibleMoves.isNotEmpty) {
        var move = possibleMoves[random.nextInt(possibleMoves.length)];
        _moveTile(move[0], move[1], false);
      }
    }

    setState(() {
      moves = 0;
      gameWon = false;
      elapsedSeconds = 0;
      _isPlaying = false;
    });
  }

  List<List<int>> _getPossibleMoves() {
    List<List<int>> moves = [];

    List<List<int>> directions = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1]
    ];

    for (var dir in directions) {
      int newRow = emptyRow + dir[0];
      int newCol = emptyCol + dir[1];

      if (newRow >= 0 &&
          newRow < gridSize &&
          newCol >= 0 &&
          newCol < gridSize) {
        moves.add([newRow, newCol]);
      }
    }

    return moves;
  }

  void _startTimer() {
    if (!_isPlaying) {
      _isPlaying = true;
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            elapsedSeconds++;
          });
        }
      });
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    _isPlaying = false;
  }

  void _moveTile(int row, int col, bool countMove) {
    if ((row == emptyRow && (col == emptyCol - 1 || col == emptyCol + 1)) ||
        (col == emptyCol && (row == emptyRow - 1 || row == emptyRow + 1))) {
      if (countMove) {
        _startTimer();
        HapticFeedback.lightImpact();
        _animatingTileRow = row;
        _animatingTileCol = col;
        _tileAnimController.forward(from: 0);
      }

      setState(() {
        board[emptyRow][emptyCol] = board[row][col];
        board[row][col] = 0;

        emptyRow = row;
        emptyCol = col;

        if (countMove) {
          moves++;
          _checkWin();
        }
      });
    }
  }

  void _checkWin() {
    bool won = true;

    for (int i = 0; i < gridSize; i++) {
      for (int j = 0; j < gridSize; j++) {
        int expectedValue = i * gridSize + j + 1;
        if (i == gridSize - 1 && j == gridSize - 1) {
          expectedValue = 0;
        }

        if (board[i][j] != expectedValue) {
          won = false;
          break;
        }
      }
      if (!won) break;
    }

    if (won) {
      _stopTimer();
      gameWon = true;
      HapticFeedback.heavyImpact();
      _winAnimController.forward(from: 0);

      // Rekor kontrolü
      if (_bestMoves == 0 || moves < _bestMoves) {
        _bestMoves = moves;
      }
      if (_bestTime == 0 || elapsedSeconds < _bestTime) {
        _bestTime = elapsedSeconds;
      }

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _showWinDialog();
      });
    }
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ScaleTransition(
        scale: CurvedAnimation(
          parent: _winAnimController,
          curve: Curves.elasticOut,
        ),
        child: AlertDialog(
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
                  'Tebrikler!',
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
              _StatCard(
                icon: Icons.touch_app,
                label: 'Hamle',
                value: moves.toString(),
                color: Colors.blue,
              ),
              const SizedBox(height: 12),
              _StatCard(
                icon: Icons.timer,
                label: 'Süre',
                value: _formatTime(elapsedSeconds),
                color: Colors.green,
              ),
              if (_bestMoves > 0) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'En İyi Performans',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Icon(Icons.star, color: Colors.amber.shade600, size: 20),
                        const SizedBox(height: 4),
                        Text(
                          '$_bestMoves hamle',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Icon(Icons.speed, color: Colors.amber.shade600, size: 20),
                        const SizedBox(height: 4),
                        Text(
                          _formatTime(_bestTime),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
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
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _newGame();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Yeni Oyun'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _newGame() {
    _stopTimer();
    _initializeBoard();
    _shuffleBoard();
  }

  String _formatTime(int seconds) {
    int minutes = seconds ~/ 60;
    int secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Color _getTileColor(int value) {
    if (value == 0) return Colors.transparent;

    final colors = [
      const Color(0xFF3B82F6), // Blue
      const Color(0xFF8B5CF6), // Purple
      const Color(0xFFEC4899), // Pink
      const Color(0xFFF59E0B), // Amber
      const Color(0xFF10B981), // Green
      const Color(0xFF06B6D4), // Cyan
    ];

    return colors[(value - 1) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sayı Bulmacası'),
        elevation: 0,
        actions: [
          PopupMenuButton<int>(
            onSelected: (value) {
              setState(() {
                gridSize = value;
              });
              _newGame();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 3,
                child: Row(
                  children: [
                    Icon(Icons.sentiment_satisfied, size: 20),
                    SizedBox(width: 8),
                    Text('3x3 (Kolay)'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 4,
                child: Row(
                  children: [
                    Icon(Icons.sentiment_neutral, size: 20),
                    SizedBox(width: 8),
                    Text('4x4 (Orta)'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 5,
                child: Row(
                  children: [
                    Icon(Icons.sentiment_very_dissatisfied, size: 20),
                    SizedBox(width: 8),
                    Text('5x5 (Zor)'),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    '${gridSize}x$gridSize',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Durum kartları
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _InfoCard(
                    icon: Icons.touch_app,
                    label: 'Hamle',
                    value: moves.toString(),
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _InfoCard(
                    icon: Icons.timer,
                    label: 'Süre',
                    value: _formatTime(elapsedSeconds),
                    color: Colors.green,
                  ),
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
                  margin: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.shade900
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: gridSize,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: gridSize * gridSize,
                    itemBuilder: (context, index) {
                      int row = index ~/ gridSize;
                      int col = index % gridSize;
                      int value = board[row][col];

                      bool isAnimating = _animatingTileRow == row &&
                          _animatingTileCol == col;

                      return GestureDetector(
                        onTap: () => _moveTile(row, col, true),
                        child: AnimatedBuilder(
                          animation: _tileAnimController,
                          builder: (context, child) {
                            double scale = 1.0;
                            if (isAnimating) {
                              scale = 1.0 -
                                  (_tileAnimController.value * 0.1);
                            }

                            return Transform.scale(
                              scale: scale,
                              child: child,
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            decoration: BoxDecoration(
                              color: value == 0
                                  ? Colors.transparent
                                  : _getTileColor(value),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: value != 0
                                  ? [
                                      BoxShadow(
                                        color: _getTileColor(value)
                                            .withValues(alpha: 0.4),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: value != 0
                                ? Center(
                                    child: Text(
                                      value.toString(),
                                      style: TextStyle(
                                        fontSize: gridSize == 3
                                            ? 36
                                            : gridSize == 4
                                                ? 28
                                                : 20,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // Alt butonlar
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _newGame,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Yeni Oyun'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          title: const Row(
                            children: [
                              Icon(Icons.help_outline, size: 28),
                              SizedBox(width: 12),
                              Text('Nasıl Oynanır?'),
                            ],
                          ),
                          content: const Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '🎯 Amaç',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Sayıları 1\'den başlayarak sırayla dizin.',
                                style: TextStyle(height: 1.5),
                              ),
                              SizedBox(height: 16),
                              Text(
                                '🎮 Kontroller',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Boş alana komşu olan karoları hareket ettirebilirsiniz. Karoya dokunarak boş alana kaydırın.',
                                style: TextStyle(height: 1.5),
                              ),
                              SizedBox(height: 16),
                              Text(
                                '⭐ İpucu',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'En az hamle ve en kısa sürede çözmeye çalışın!',
                                style: TextStyle(height: 1.5),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Anladım'),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.help_outline),
                    label: const Text('Yardım'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color.withValues(alpha: 0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
