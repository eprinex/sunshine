import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MazeGame extends StatefulWidget {
  const MazeGame({super.key});

  @override
  State<MazeGame> createState() => _MazeGameState();
}

class _MazeGameState extends State<MazeGame>
    with SingleTickerProviderStateMixin {
  int gridSize = 10;
  late List<List<int>> maze; // 0: yol, 1: duvar, 2: çıkış, 3: bonus
  late Offset playerPos;
  late Offset exitPos;
  int moves = 0;
  int level = 1;
  int score = 0;
  int bonusCollected = 0;
  Timer? _timer;
  int seconds = 0;
  bool _isPlaying = false;

  late AnimationController _moveController;
  Offset? _animatingFrom;
  Offset? _animatingTo;

  @override
  void initState() {
    super.initState();
    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _generateMaze();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _moveController.dispose();
    super.dispose();
  }

  void _generateMaze() {
    // Labirent oluştur (DFS algoritması)
    maze = List.generate(gridSize, (_) => List.filled(gridSize, 1));

    final random = math.Random();
    final stack = <Offset>[];

    // Başlangıç noktası
    playerPos = const Offset(1, 1);
    maze[1][1] = 0;
    stack.add(playerPos);

    while (stack.isNotEmpty) {
      final current = stack.last;
      final x = current.dx.toInt();
      final y = current.dy.toInt();

      // Komşuları bul
      final neighbors = <Offset>[];
      final directions = [
        const Offset(0, -2), // Yukarı
        const Offset(2, 0), // Sağ
        const Offset(0, 2), // Aşağı
        const Offset(-2, 0), // Sol
      ];

      for (final dir in directions) {
        final nx = x + dir.dx.toInt();
        final ny = y + dir.dy.toInt();

        if (nx > 0 &&
            nx < gridSize - 1 &&
            ny > 0 &&
            ny < gridSize - 1 &&
            maze[ny][nx] == 1) {
          neighbors.add(Offset(nx.toDouble(), ny.toDouble()));
        }
      }

      if (neighbors.isNotEmpty) {
        final next = neighbors[random.nextInt(neighbors.length)];
        final nx = next.dx.toInt();
        final ny = next.dy.toInt();

        // Duvarı kaldır
        maze[ny][nx] = 0;
        maze[(y + ny) ~/ 2][(x + nx) ~/ 2] = 0;

        stack.add(next);
      } else {
        stack.removeLast();
      }
    }

    // Çıkış noktası
    exitPos = Offset(
      (gridSize - 2).toDouble(),
      (gridSize - 2).toDouble(),
    );
    maze[exitPos.dy.toInt()][exitPos.dx.toInt()] = 2;

    // Bonus yerleştir (seviye başına 3-5 bonus)
    final bonusCount = 3 + (level ~/ 2).clamp(0, 2);
    int placed = 0;
    while (placed < bonusCount) {
      final x = 1 + random.nextInt(gridSize - 2);
      final y = 1 + random.nextInt(gridSize - 2);

      if (maze[y][x] == 0 &&
          Offset(x.toDouble(), y.toDouble()) != playerPos &&
          Offset(x.toDouble(), y.toDouble()) != exitPos) {
        maze[y][x] = 3;
        placed++;
      }
    }

    playerPos = const Offset(1, 1);
    moves = 0;
    bonusCollected = 0;
    _isPlaying = false;
  }

  void _startTimer() {
    if (!_isPlaying) {
      _isPlaying = true;
      _timer?.cancel();
      seconds = 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => seconds++);
      });
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    _isPlaying = false;
  }

  void _move(int dx, int dy) {
    final newX = playerPos.dx.toInt() + dx;
    final newY = playerPos.dy.toInt() + dy;

    if (newX < 0 ||
        newX >= gridSize ||
        newY < 0 ||
        newY >= gridSize ||
        maze[newY][newX] == 1) {
      HapticFeedback.lightImpact();
      return;
    }

    _startTimer();
    HapticFeedback.selectionClick();

    _animatingFrom = playerPos;
    _animatingTo = Offset(newX.toDouble(), newY.toDouble());
    _moveController.forward(from: 0);

    setState(() {
      // Bonus topla
      if (maze[newY][newX] == 3) {
        maze[newY][newX] = 0;
        bonusCollected++;
        score += 10;
        HapticFeedback.mediumImpact();
      }

      playerPos = Offset(newX.toDouble(), newY.toDouble());
      moves++;

      // Çıkışa ulaştı mı?
      if (maze[newY][newX] == 2) {
        _stopTimer();
        _calculateScore();
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _showWinDialog();
        });
      }
    });
  }

  void _calculateScore() {
    // Skor hesaplama: Seviye * 100 + Bonus * 10 - Hamle - Süre
    final baseScore = level * 100;
    final bonusScore = bonusCollected * 10;
    final penalty = moves + seconds;
    score += baseScore + bonusScore - penalty;
    if (score < 0) score = 0;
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
                'Seviye Tamamlandı!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StatRow(
              icon: Icons.stars,
              label: 'Seviye',
              value: level.toString(),
              color: Colors.purple,
            ),
            const SizedBox(height: 8),
            _StatRow(
              icon: Icons.score,
              label: 'Toplam Skor',
              value: score.toString(),
              color: Colors.blue,
            ),
            const SizedBox(height: 8),
            _StatRow(
              icon: Icons.diamond,
              label: 'Bonus',
              value: '$bonusCollected toplandı',
              color: Colors.amber,
            ),
            const SizedBox(height: 8),
            _StatRow(
              icon: Icons.touch_app,
              label: 'Hamle',
              value: moves.toString(),
              color: Colors.green,
            ),
            const SizedBox(height: 8),
            _StatRow(
              icon: Icons.timer,
              label: 'Süre',
              value: _formatTime(seconds),
              color: Colors.orange,
            ),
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
              setState(() {
                level++;
                gridSize = (10 + level).clamp(10, 20);
                _generateMaze();
              });
            },
            icon: const Icon(Icons.arrow_forward),
            label: Text('Seviye ${level + 1}'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Labirent'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                level = 1;
                score = 0;
                gridSize = 10;
                _generateMaze();
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // İstatistikler
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _InfoCard(
                    icon: Icons.stars,
                    label: 'Seviye',
                    value: level.toString(),
                    color: Colors.purple,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _InfoCard(
                    icon: Icons.score,
                    label: 'Skor',
                    value: score.toString(),
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _InfoCard(
                    icon: Icons.timer,
                    label: 'Süre',
                    value: _formatTime(seconds),
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ),

          // Labirent
          Expanded(
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                if (details.primaryVelocity! < -500) {
                  _move(0, -1); // Yukarı
                } else if (details.primaryVelocity! > 500) {
                  _move(0, 1); // Aşağı
                }
              },
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity! < -500) {
                  _move(-1, 0); // Sol
                } else if (details.primaryVelocity! > 500) {
                  _move(1, 0); // Sağ
                }
              },
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade900
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AnimatedBuilder(
                        animation: _moveController,
                        builder: (context, child) {
                          return CustomPaint(
                            painter: _MazePainter(
                              gridSize: gridSize,
                              maze: maze,
                              playerPos: playerPos,
                              exitPos: exitPos,
                              animatingFrom: _animatingFrom,
                              animatingTo: _animatingTo,
                              animationValue: _moveController.value,
                              isDark:
                                  Theme.of(context).brightness == Brightness.dark,
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Kontroller
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  'Kaydırarak hareket et',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ControlButton(
                      icon: Icons.keyboard_arrow_up,
                      onPressed: () => _move(0, -1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ControlButton(
                      icon: Icons.keyboard_arrow_left,
                      onPressed: () => _move(-1, 0),
                    ),
                    const SizedBox(width: 80),
                    _ControlButton(
                      icon: Icons.keyboard_arrow_right,
                      onPressed: () => _move(1, 0),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ControlButton(
                      icon: Icons.keyboard_arrow_down,
                      onPressed: () => _move(0, 1),
                    ),
                  ],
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color.withValues(alpha: 0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _ControlButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: IconButton(
        iconSize: 32,
        icon: Icon(icon),
        color: Theme.of(context).primaryColor,
        onPressed: onPressed,
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MazePainter extends CustomPainter {
  final int gridSize;
  final List<List<int>> maze;
  final Offset playerPos;
  final Offset exitPos;
  final Offset? animatingFrom;
  final Offset? animatingTo;
  final double animationValue;
  final bool isDark;

  _MazePainter({
    required this.gridSize,
    required this.maze,
    required this.playerPos,
    required this.exitPos,
    this.animatingFrom,
    this.animatingTo,
    required this.animationValue,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / gridSize;

    // Zemin ve duvarlar
    for (int y = 0; y < gridSize; y++) {
      for (int x = 0; x < gridSize; x++) {
        final rect = Rect.fromLTWH(
          x * cellSize,
          y * cellSize,
          cellSize,
          cellSize,
        );

        if (maze[y][x] == 1) {
          // Duvar
          canvas.drawRect(
            rect,
            Paint()
              ..color = isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFF475569),
          );
        } else {
          // Yol
          canvas.drawRect(
            rect,
            Paint()
              ..color = isDark
                  ? const Color(0xFF0F172A)
                  : const Color(0xFFF1F5F9),
          );

          // Bonus
          if (maze[y][x] == 3) {
            final center = Offset(
              x * cellSize + cellSize / 2,
              y * cellSize + cellSize / 2,
            );
            canvas.drawCircle(
              center,
              cellSize * 0.2,
              Paint()
                ..color = Colors.amber.shade400
                ..style = PaintingStyle.fill,
            );
            canvas.drawCircle(
              center,
              cellSize * 0.2,
              Paint()
                ..color = Colors.amber.shade600
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2,
            );
          }

          // Çıkış
          if (maze[y][x] == 2) {
            final exitRect = Rect.fromLTWH(
              x * cellSize + cellSize * 0.15,
              y * cellSize + cellSize * 0.15,
              cellSize * 0.7,
              cellSize * 0.7,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(exitRect, Radius.circular(cellSize * 0.1)),
              Paint()
                ..color = Colors.green.shade400
                ..style = PaintingStyle.fill,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(exitRect, Radius.circular(cellSize * 0.1)),
              Paint()
                ..color = Colors.green.shade700
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2,
            );
          }
        }
      }
    }

    // Oyuncu (animasyonlu)
    Offset currentPos = playerPos;
    if (animatingFrom != null && animatingTo != null && animationValue < 1.0) {
      currentPos = Offset.lerp(animatingFrom!, animatingTo!, animationValue)!;
    }

    final playerCenter = Offset(
      currentPos.dx * cellSize + cellSize / 2,
      currentPos.dy * cellSize + cellSize / 2,
    );

    // Oyuncu gölgesi
    canvas.drawCircle(
      playerCenter + const Offset(2, 2),
      cellSize * 0.3,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Oyuncu
    canvas.drawCircle(
      playerCenter,
      cellSize * 0.3,
      Paint()
        ..color = Colors.blue.shade600
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      playerCenter,
      cellSize * 0.3,
      Paint()
        ..color = Colors.blue.shade800
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _MazePainter oldDelegate) =>
      oldDelegate.playerPos != playerPos ||
      oldDelegate.animationValue != animationValue ||
      oldDelegate.maze != maze;
}
