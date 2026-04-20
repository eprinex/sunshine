import 'dart:math' as math;
import 'package:flutter/material.dart';

class NumberPuzzleGame extends StatefulWidget {
  const NumberPuzzleGame({super.key});
  @override
  State<NumberPuzzleGame> createState() => _NumberPuzzleGameState();
}

class _NumberPuzzleGameState extends State<NumberPuzzleGame> {
  List<List<int>> board = [];
  int emptyRow = 3;
  int emptyCol = 3;
  int moves = 0;
  bool gameWon = false;
  int gridSize = 4;

  @override
  void initState() {
    super.initState();
    _initializeBoard();
    _shuffleBoard();
  }

  void _initializeBoard() {
    board = List.generate(gridSize, (i) => 
        List.generate(gridSize, (j) => i * gridSize + j + 1));
    board[gridSize - 1][gridSize - 1] = 0; // Boş hücre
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
        _moveTile(move[0], move[1], false); // Hamle sayısını artırma
      }
    }
    
    setState(() {
      moves = 0;
      gameWon = false;
    });
  }

  List<List<int>> _getPossibleMoves() {
    List<List<int>> moves = [];
    
    // Boş hücrenin etrafındaki hücreleri kontrol et
    List<List<int>> directions = [
      [-1, 0], [1, 0], [0, -1], [0, 1] // Yukarı, aşağı, sol, sağ
    ];
    
    for (var dir in directions) {
      int newRow = emptyRow + dir[0];
      int newCol = emptyCol + dir[1];
      
      if (newRow >= 0 && newRow < gridSize && newCol >= 0 && newCol < gridSize) {
        moves.add([newRow, newCol]);
      }
    }
    
    return moves;
  }

  void _moveTile(int row, int col, bool countMove) {
    // Sadece boş hücrenin yanındaki hücreler hareket edebilir
    if ((row == emptyRow && (col == emptyCol - 1 || col == emptyCol + 1)) ||
        (col == emptyCol && (row == emptyRow - 1 || row == emptyRow + 1))) {
      
      setState(() {
        // Hücreleri değiştir
        board[emptyRow][emptyCol] = board[row][col];
        board[row][col] = 0;
        
        // Boş hücrenin pozisyonunu güncelle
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
          expectedValue = 0; // Son hücre boş olmalı
        }
        
        if (board[i][j] != expectedValue) {
          won = false;
          break;
        }
      }
      if (!won) break;
    }
    
    if (won) {
      gameWon = true;
      _showWinDialog();
    }
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('🎉 Tebrikler!'),
        content: Text('Bulmacayı $moves hamlede çözdünüz!'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _newGame();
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
    );
  }

  void _newGame() {
    _initializeBoard();
    _shuffleBoard();
  }

  Color _getTileColor(int value) {
    if (value == 0) return Colors.grey.shade200;
    
    // Değere göre renk gradyanı
    double hue = (value / (gridSize * gridSize)) * 360;
    return HSVColor.fromAHSV(1.0, hue, 0.6, 0.9).toColor();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sayı Bulmacası'),
        actions: [
          PopupMenuButton<int>(
            onSelected: (value) {
              setState(() {
                gridSize = value;
              });
              _initializeBoard();
              _shuffleBoard();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 3, child: Text('3x3 (Kolay)')),
              const PopupMenuItem(value: 4, child: Text('4x4 (Orta)')),
              const PopupMenuItem(value: 5, child: Text('5x5 (Zor)')),
            ],
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${gridSize}x$gridSize'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Durum bilgisi
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('Hamle: $moves', style: const TextStyle(fontSize: 18)),
                if (gameWon)
                  const Text('🎉 Tebrikler!', 
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ElevatedButton(
                  onPressed: _newGame,
                  child: const Text('Yeni Oyun'),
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
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(8),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: gridSize,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemCount: gridSize * gridSize,
                    itemBuilder: (context, index) {
                      int row = index ~/ gridSize;
                      int col = index % gridSize;
                      int value = board[row][col];
                      
                      return GestureDetector(
                        onTap: () => _moveTile(row, col, true),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: _getTileColor(value),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: value != 0 ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ] : null,
                          ),
                          child: Center(
                            child: value != 0
                                ? Text(
                                    value.toString(),
                                    style: TextStyle(
                                      fontSize: gridSize == 3 ? 32 : gridSize == 4 ? 24 : 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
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
          
          // Yönergeler
          Container(
            padding: const EdgeInsets.all(16),
            child: const Text(
              'Sayıları sırayla dizin. Boş alana komşu olan karoları hareket ettirebilirsiniz.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}