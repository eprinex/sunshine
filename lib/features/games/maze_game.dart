import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class MazeGame extends StatefulWidget {
  const MazeGame({super.key});

  @override
  State<MazeGame> createState() => _MazeGameState();
}

class _MazeGameState extends State<MazeGame> with SingleTickerProviderStateMixin {
  static const int minSize = 1;
  static const int maxSize = 15;
  
  int gridSize = 5;
  late List<List<bool>> horizontalWalls;
  late List<List<bool>> verticalWalls;
  late Offset playerPos;
  late Offset exitPos;
  int moves = 0;
  int bestMoves = 999;
  Timer? _timer;
  int seconds = 0;
  late AnimationController _winController;
  late Animation<double> _winAnimation;

  @override
  void initState() {
    super.initState();
    _winController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _winAnimation = CurvedAnimation(
      parent: _winController,
      curve: Curves.elasticOut,
    );
    _generateDailyMaze();
  }

  void _generateDailyMaze() {
    // Günlük seed: bugünün tarihi
    final now = DateTime.now();
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final random = math.Random(seed);

    horizontalWalls = List.generate(
      gridSize + 1,
      (_) => List.filled(gridSize, true),
    );
    verticalWalls = List.generate(
      gridSize,
      (_) => List.filled(gridSize + 1, true),
    );

    // Prim's algoritması ile labirent oluştur
    final visited = List.generate(gridSize, (_) => List.filled(gridSize, false));
    final walls = <_Wall>[];

    // Başlangıç hücresi
    final startX = random.nextInt(gridSize);
    final startY = random.nextInt(gridSize);
    visited[startY][startX] = true;

    // Komşu duvarları ekle
    _addWalls(startX, startY, walls, visited);

    while (walls.isNotEmpty) {
      final wallIdx = random.nextInt(walls.length);
      final wall = walls.removeAt(wallIdx);

      final nx = wall.x + (wall.isVertical ? 1 : 0);
      final ny = wall.y + (wall.isVertical ? 0 : 1);

      if (nx >= 0 && nx < gridSize && ny >= 0 && ny < gridSize) {
        if (visited[wall.y][wall.x] != visited[ny][nx]) {
          // Duvarı kaldır
          if (wall.isVertical) {
            verticalWalls[wall.y][wall.x + 1] = false;
          } else {
            horizontalWalls[wall.y + 1][wall.x] = false;
          }

          // Ziyaret edilmemiş hücreyi işaretle
          if (!visited[ny][nx]) {
            visited[ny][nx] = true;
            _addWalls(nx, ny, walls, visited);
          } else if (!visited[wall.y][wall.x]) {
            visited[wall.y][wall.x] = true;
            _addWalls(wall.x, wall.y, walls, visited);
          }
        }
      }
    }

    // Oyuncu ve çıkış pozisyonları
    playerPos = const Offset(0, 0);
    exitPos = Offset((gridSize - 1).toDouble(), (gridSize - 1).toDouble());

    // Dış duvarları aç (giriş ve çıkış)
    verticalWalls[0][0] = false; // Sol üst giriş
    verticalWalls[gridSize - 1][gridSize] = false; // Sağ alt çıkış

    moves = 0;
    seconds = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => seconds++);
    });
  }

  void _addWalls(int x, int y, List<_Wall> walls, List<List<bool>> visited) {
    // Üst
    if (y > 0 && !visited[y - 1][x]) {
      walls.add(_Wall(x, y, false));
    }
    // Alt
    if (y < gridSize - 1 && !visited[y + 1][x]) {
      walls.add(_Wall(x, y, false));
    }
    // Sol
    if (x > 0 && !visited[y][x - 1]) {
      walls.add(_Wall(x, y, true));
    }
    // Sağ
    if (x < gridSize - 1 && !visited[y][x + 1]) {
      walls.add(_Wall(x, y, true));
    }
  }

  void _move(int dx, int dy) {
    final newX = playerPos.dx + dx;
    final newY = playerPos.dy + dy;

    if (newX < 0 || newX >= gridSize || newY < 0 || newY >= gridSize) return;

    // Duvar kontrolü
    if (dx == 1 && verticalWalls[playerPos.dy.toInt()][playerPos.dx.toInt() + 1]) return;
    if (dx == -1 && verticalWalls[playerPos.dy.toInt()][playerPos.dx.toInt()]) return;
    if (dy == 1 && horizontalWalls[playerPos.dy.toInt() + 1][playerPos.dx.toInt()]) return;
    if (dy == -1 && horizontalWalls[playerPos.dy.toInt()][playerPos.dx.toInt()]) return;

    setState(() {
      playerPos = Offset(newX, newY);
      moves++;

      if (playerPos == exitPos) {
        _timer?.cancel();
        if (moves < bestMoves) bestMoves = moves;
        _winController.forward(from: 0);
        _showWinDialog();
      }
    });
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => ScaleTransition(
        scale: _winAnimation,
        child: AlertDialog(
          title: const Text('🎉 Tebrikler!'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Labirenti ${gridSize}x$gridSize boyutunda çözdün!'),
              const SizedBox(height: 8),
              Text('Süre: ${_formatTime(seconds)}'),
              Text('Hamle: $moves'),
              if (bestMoves < 999) Text('En İyi: $bestMoves hamle'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() => _generateDailyMaze());
              },
              child: const Text('Yeni Oyun'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text('Çıkış'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _winController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Labirent'),
        actions: [
          PopupMenuButton<int>(
            onSelected: (size) {
              setState(() {
                gridSize = size;
                _generateDailyMaze();
              });
            },
            itemBuilder: (_) => List.generate(
              maxSize - minSize + 1,
              (i) => PopupMenuItem(
                value: minSize + i,
                child: Text('${minSize + i}x${minSize + i}'),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${gridSize}x$gridSize'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('⏱️ ${_formatTime(seconds)}'),
                Text('👣 $moves hamle'),
                if (bestMoves < 999) Text('🏆 $bestMoves'),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  margin: const EdgeInsets.all(16),
                  child: CustomPaint(
                    painter: _MazePainter(
                      gridSize: gridSize,
                      horizontalWalls: horizontalWalls,
                      verticalWalls: verticalWalls,
                      playerPos: playerPos,
                      exitPos: exitPos,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                IconButton(
                  iconSize: 48,
                  icon: const Icon(Icons.keyboard_arrow_up),
                  onPressed: () => _move(0, -1),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 48,
                      icon: const Icon(Icons.keyboard_arrow_left),
                      onPressed: () => _move(-1, 0),
                    ),
                    const SizedBox(width: 48),
                    IconButton(
                      iconSize: 48,
                      icon: const Icon(Icons.keyboard_arrow_right),
                      onPressed: () => _move(1, 0),
                    ),
                  ],
                ),
                IconButton(
                  iconSize: 48,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  onPressed: () => _move(0, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Wall {
  final int x, y;
  final bool isVertical;
  _Wall(this.x, this.y, this.isVertical);
}

class _MazePainter extends CustomPainter {
  final int gridSize;
  final List<List<bool>> horizontalWalls;
  final List<List<bool>> verticalWalls;
  final Offset playerPos;
  final Offset exitPos;

  _MazePainter({
    required this.gridSize,
    required this.horizontalWalls,
    required this.verticalWalls,
    required this.playerPos,
    required this.exitPos,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / gridSize;
    final wallPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    // Zemin
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.grey.shade200,
    );

    // Yatay duvarlar
    for (int r = 0; r <= gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        if (horizontalWalls[r][c]) {
          canvas.drawLine(
            Offset(c * cellSize, r * cellSize),
            Offset((c + 1) * cellSize, r * cellSize),
            wallPaint,
          );
        }
      }
    }

    // Dikey duvarlar
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c <= gridSize; c++) {
        if (verticalWalls[r][c]) {
          canvas.drawLine(
            Offset(c * cellSize, r * cellSize),
            Offset(c * cellSize, (r + 1) * cellSize),
            wallPaint,
          );
        }
      }
    }

    // Çıkış
    final exitRect = Rect.fromLTWH(
      exitPos.dx * cellSize + cellSize * 0.2,
      exitPos.dy * cellSize + cellSize * 0.2,
      cellSize * 0.6,
      cellSize * 0.6,
    );
    canvas.drawRect(
      exitRect,
      Paint()..color = Colors.green.shade400,
    );
    final textPainter = TextPainter(
      text: const TextSpan(text: '🏁', style: TextStyle(fontSize: 24)),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        exitPos.dx * cellSize + (cellSize - textPainter.width) / 2,
        exitPos.dy * cellSize + (cellSize - textPainter.height) / 2,
      ),
    );

    // Oyuncu
    canvas.drawCircle(
      Offset(
        playerPos.dx * cellSize + cellSize / 2,
        playerPos.dy * cellSize + cellSize / 2,
      ),
      cellSize * 0.3,
      Paint()..color = Colors.blue.shade600,
    );
  }

  @override
  bool shouldRepaint(covariant _MazePainter oldDelegate) =>
      oldDelegate.playerPos != playerPos ||
      oldDelegate.gridSize != gridSize;
}
