import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

// Tetromino şekilleri
const List<List<List<int>>> tetrominoes = [
  // I
  [
    [1, 1, 1, 1],
  ],
  // O
  [
    [1, 1],
    [1, 1],
  ],
  // T
  [
    [0, 1, 0],
    [1, 1, 1],
  ],
  // S
  [
    [0, 1, 1],
    [1, 1, 0],
  ],
  // Z
  [
    [1, 1, 0],
    [0, 1, 1],
  ],
  // J
  [
    [1, 0, 0],
    [1, 1, 1],
  ],
  // L
  [
    [0, 0, 1],
    [1, 1, 1],
  ],
];

const List<Color> tetrominoColors = [
  Colors.cyan,
  Colors.yellow,
  Colors.purple,
  Colors.green,
  Colors.red,
  Colors.blue,
  Colors.orange,
];

class TetrisGame extends StatefulWidget {
  const TetrisGame({super.key});

  @override
  State<TetrisGame> createState() => _TetrisGameState();
}

class _TetrisGameState extends State<TetrisGame> {
  static const int cols = 10;
  static const int rows = 20;

  // Tahta: 0 = boş, 1-7 = renk indeksi
  late List<List<int>> board;
  late List<List<int>> currentPiece;
  late Color currentColor;
  int pieceX = 0;
  int pieceY = 0;
  int score = 0;
  int level = 1;
  int linesCleared = 0;
  bool isPlaying = false;
  bool isGameOver = false;
  Timer? _timer;
  final math.Random _random = math.Random();

  Duration get _tickDuration =>
      Duration(milliseconds: (500 - (level - 1) * 40).clamp(100, 500));

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  void _initGame() {
    board = List.generate(rows, (_) => List.filled(cols, 0));
    score = 0;
    level = 1;
    linesCleared = 0;
    isGameOver = false;
    isPlaying = false;
    _spawnPiece();
  }

  void _spawnPiece() {
    final idx = _random.nextInt(tetrominoes.length);
    currentPiece = tetrominoes[idx].map((row) => List<int>.from(row)).toList();
    currentColor = tetrominoColors[idx];
    pieceX = (cols ~/ 2) - (currentPiece[0].length ~/ 2);
    pieceY = 0;

    if (!_isValidPosition(currentPiece, pieceX, pieceY)) {
      isGameOver = true;
      isPlaying = false;
      _timer?.cancel();
      _showGameOver();
    }
  }

  bool _isValidPosition(List<List<int>> piece, int x, int y) {
    for (int r = 0; r < piece.length; r++) {
      for (int c = 0; c < piece[r].length; c++) {
        if (piece[r][c] == 0) continue;
        final nx = x + c;
        final ny = y + r;
        if (nx < 0 || nx >= cols || ny >= rows) return false;
        if (ny >= 0 && board[ny][nx] != 0) return false;
      }
    }
    return true;
  }

  List<List<int>> _rotatePiece(List<List<int>> piece) {
    final rows = piece.length;
    final cols = piece[0].length;
    final rotated = List.generate(cols, (_) => List.filled(rows, 0));
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        rotated[c][rows - 1 - r] = piece[r][c];
      }
    }
    return rotated;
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
      if (_isValidPosition(currentPiece, pieceX, pieceY + 1)) {
        pieceY++;
      } else {
        _lockPiece();
        _clearLines();
        _spawnPiece();
        // Seviye güncelle
        _timer?.cancel();
        if (isPlaying) {
          _timer = Timer.periodic(_tickDuration, (_) => _tick());
        }
      }
    });
  }

  void _lockPiece() {
    final colorIdx = tetrominoColors.indexOf(currentColor) + 1;
    for (int r = 0; r < currentPiece.length; r++) {
      for (int c = 0; c < currentPiece[r].length; c++) {
        if (currentPiece[r][c] != 0) {
          final ny = pieceY + r;
          final nx = pieceX + c;
          if (ny >= 0 && ny < rows && nx >= 0 && nx < cols) {
            board[ny][nx] = colorIdx;
          }
        }
      }
    }
  }

  void _clearLines() {
    int cleared = 0;
    for (int r = rows - 1; r >= 0; r--) {
      if (board[r].every((cell) => cell != 0)) {
        board.removeAt(r);
        board.insert(0, List.filled(cols, 0));
        cleared++;
        r++; // Aynı satırı tekrar kontrol et
      }
    }
    if (cleared > 0) {
      linesCleared += cleared;
      score += [0, 100, 300, 500, 800][cleared.clamp(0, 4)] * level;
      level = (linesCleared ~/ 10) + 1;
    }
  }

  void _moveLeft() {
    if (_isValidPosition(currentPiece, pieceX - 1, pieceY)) {
      setState(() => pieceX--);
    }
  }

  void _moveRight() {
    if (_isValidPosition(currentPiece, pieceX + 1, pieceY)) {
      setState(() => pieceX++);
    }
  }

  void _rotate() {
    final rotated = _rotatePiece(currentPiece);
    if (_isValidPosition(rotated, pieceX, pieceY)) {
      setState(() => currentPiece = rotated);
    }
  }

  void _softDrop() {
    if (_isValidPosition(currentPiece, pieceX, pieceY + 1)) {
      setState(() {
        pieceY++;
        score++;
      });
    }
  }

  void _hardDrop() {
    setState(() {
      while (_isValidPosition(currentPiece, pieceX, pieceY + 1)) {
        pieceY++;
        score += 2;
      }
      _lockPiece();
      _clearLines();
      _spawnPiece();
    });
  }

  void _showGameOver() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('💀 Oyun Bitti!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Skor: $score'),
            Text('Seviye: $level'),
            Text('Temizlenen satır: $linesCleared'),
          ],
        ),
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

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Tahtayı + aktif parçayı birleştirerek çiz
  List<List<int>> _buildDisplayBoard() {
    final display = board.map((row) => List<int>.from(row)).toList();
    final colorIdx = tetrominoColors.indexOf(currentColor) + 1;
    for (int r = 0; r < currentPiece.length; r++) {
      for (int c = 0; c < currentPiece[r].length; c++) {
        if (currentPiece[r][c] != 0) {
          final ny = pieceY + r;
          final nx = pieceX + c;
          if (ny >= 0 && ny < rows && nx >= 0 && nx < cols) {
            display[ny][nx] = colorIdx;
          }
        }
      }
    }
    return display;
  }

  static const List<Color> _cellColors = [
    Colors.transparent, // 0 = boş
    Colors.cyan,
    Colors.yellow,
    Colors.purple,
    Colors.green,
    Colors.red,
    Colors.blue,
    Colors.orange,
  ];

  @override
  Widget build(BuildContext context) {
    final display = _buildDisplayBoard();

    return Scaffold(
      appBar: AppBar(title: const Text('Tetris')),
      body: Row(
        children: [
          // Oyun tahtası
          Expanded(
            flex: 3,
            child: Center(
              child: AspectRatio(
                aspectRatio: cols / rows,
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400, width: 2),
                    color: Colors.grey.shade900,
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                    ),
                    itemCount: rows * cols,
                    itemBuilder: (_, idx) {
                      final r = idx ~/ cols;
                      final c = idx % cols;
                      final cell = display[r][c];
                      return Container(
                        margin: const EdgeInsets.all(0.5),
                        decoration: BoxDecoration(
                          color: cell == 0
                              ? Colors.grey.shade800
                              : _cellColors[cell],
                          borderRadius: BorderRadius.circular(1),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          // Sağ panel: skor + kontroller
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _infoCard('Skor', '$score'),
                  const SizedBox(height: 8),
                  _infoCard('Seviye', '$level'),
                  const SizedBox(height: 8),
                  _infoCard('Satır', '$linesCleared'),
                  const SizedBox(height: 24),
                  if (!isPlaying && !isGameOver)
                    ElevatedButton(
                      onPressed: _startGame,
                      child: const Text('Başla'),
                    ),
                  if (isPlaying) ...[
                    _ctrlBtn(Icons.rotate_right, _rotate),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _ctrlBtn(Icons.keyboard_arrow_left, _moveLeft),
                        const SizedBox(width: 8),
                        _ctrlBtn(Icons.keyboard_arrow_right, _moveRight),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _ctrlBtn(Icons.keyboard_arrow_down, _softDrop),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: _hardDrop,
                      child: const Text('Drop'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          Text(value,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _ctrlBtn(IconData icon, VoidCallback onTap) {
    return IconButton(
      iconSize: 32,
      icon: Icon(icon),
      onPressed: onTap,
    );
  }
}
