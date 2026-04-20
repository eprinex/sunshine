import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum Direction { up, down, left, right }

class SnakeGame extends StatefulWidget {
  const SnakeGame({super.key});

  @override
  State<SnakeGame> createState() => _SnakeGameState();
}

class _SnakeGameState extends State<SnakeGame> {
  static const int gridSize = 20;
  static const Duration _tickFast = Duration(milliseconds: 120);
  static const Duration _tickNormal = Duration(milliseconds: 200);
  static const Duration _tickSlow = Duration(milliseconds: 300);

  List<Offset> snake = [];
  Offset food = Offset.zero;
  Direction direction = Direction.right;
  Direction nextDirection = Direction.right;
  Timer? _timer;
  int score = 0;
  bool isPlaying = false;
  bool isGameOver = false;
  String difficulty = 'Orta';

  final math.Random _random = math.Random();

  Duration get _tickDuration {
    switch (difficulty) {
      case 'Kolay':
        return _tickSlow;
      case 'Zor':
        return _tickFast;
      default:
        return _tickNormal;
    }
  }

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  void _initGame() {
    snake = [
      const Offset(10, 10),
      const Offset(9, 10),
      const Offset(8, 10),
    ];
    direction = Direction.right;
    nextDirection = Direction.right;
    score = 0;
    isGameOver = false;
    isPlaying = false;
    _spawnFood();
  }

  void _spawnFood() {
    Offset newFood;
    do {
      newFood = Offset(
        _random.nextInt(gridSize).toDouble(),
        _random.nextInt(gridSize).toDouble(),
      );
    } while (snake.contains(newFood));
    food = newFood;
  }

  void _startGame() {
    _timer?.cancel();
    setState(() {
      isPlaying = true;
      isGameOver = false;
    });
    _timer = Timer.periodic(_tickDuration, (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      direction = nextDirection;
      final head = snake.first;
      Offset newHead;

      switch (direction) {
        case Direction.up:
          newHead = Offset(head.dx, head.dy - 1);
          break;
        case Direction.down:
          newHead = Offset(head.dx, head.dy + 1);
          break;
        case Direction.left:
          newHead = Offset(head.dx - 1, head.dy);
          break;
        case Direction.right:
          newHead = Offset(head.dx + 1, head.dy);
          break;
      }

      // Duvar çarpışması
      if (newHead.dx < 0 ||
          newHead.dx >= gridSize ||
          newHead.dy < 0 ||
          newHead.dy >= gridSize) {
        _gameOver();
        return;
      }

      // Kendine çarpışma
      if (snake.contains(newHead)) {
        _gameOver();
        return;
      }

      snake.insert(0, newHead);

      if (newHead == food) {
        score += 10;
        _spawnFood();
      } else {
        snake.removeLast();
      }
    });
  }

  void _gameOver() {
    _timer?.cancel();
    isPlaying = false;
    isGameOver = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('💀 Oyun Bitti!'),
        content: Text('Skorunuz: $score'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _initGame());
            },
            child: const Text('Tekrar Oyna'),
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
    );
  }

  void _changeDirection(Direction newDir) {
    // Ters yöne gidemez
    if (newDir == Direction.up && direction == Direction.down) return;
    if (newDir == Direction.down && direction == Direction.up) return;
    if (newDir == Direction.left && direction == Direction.right) return;
    if (newDir == Direction.right && direction == Direction.left) return;
    nextDirection = newDir;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yılan Oyunu'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                difficulty = value;
                _initGame();
              });
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'Kolay', child: Text('Kolay')),
              const PopupMenuItem(value: 'Orta', child: Text('Orta')),
              const PopupMenuItem(value: 'Zor', child: Text('Zor')),
            ],
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(difficulty),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Skor: $score',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400, width: 2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cellSize = constraints.maxWidth / gridSize;
                      return GestureDetector(
                        onVerticalDragUpdate: (d) {
                          if (d.delta.dy < 0) _changeDirection(Direction.up);
                          if (d.delta.dy > 0) _changeDirection(Direction.down);
                        },
                        onHorizontalDragUpdate: (d) {
                          if (d.delta.dx < 0) _changeDirection(Direction.left);
                          if (d.delta.dx > 0) _changeDirection(Direction.right);
                        },
                        child: Stack(
                          children: [
                            // Yılan
                            ...snake.asMap().entries.map((entry) {
                              final i = entry.key;
                              final cell = entry.value;
                              return Positioned(
                                left: cell.dx * cellSize,
                                top: cell.dy * cellSize,
                                width: cellSize,
                                height: cellSize,
                                child: Container(
                                  margin: const EdgeInsets.all(1),
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? Colors.green.shade700
                                        : Colors.green.shade400,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              );
                            }),
                            // Yem
                            Positioned(
                              left: food.dx * cellSize,
                              top: food.dy * cellSize,
                              width: cellSize,
                              height: cellSize,
                              child: Container(
                                margin: const EdgeInsets.all(1),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade500,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: Text('🍎', style: TextStyle(fontSize: 10)),
                                ),
                              ),
                            ),
                            // Başlangıç ekranı
                            if (!isPlaying && !isGameOver)
                              Center(
                                child: ElevatedButton(
                                  onPressed: _startGame,
                                  child: const Text('Başla'),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          // D-pad kontroller
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                IconButton(
                  iconSize: 36,
                  icon: const Icon(Icons.keyboard_arrow_up),
                  onPressed: () => _changeDirection(Direction.up),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 36,
                      icon: const Icon(Icons.keyboard_arrow_left),
                      onPressed: () => _changeDirection(Direction.left),
                    ),
                    const SizedBox(width: 36),
                    IconButton(
                      iconSize: 36,
                      icon: const Icon(Icons.keyboard_arrow_right),
                      onPressed: () => _changeDirection(Direction.right),
                    ),
                  ],
                ),
                IconButton(
                  iconSize: 36,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  onPressed: () => _changeDirection(Direction.down),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
