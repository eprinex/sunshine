import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class MemoryGame extends StatefulWidget {
  const MemoryGame({super.key});
  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _CardAnimationController {
  final AnimationController controller;
  final Animation<double> flipAnimation;
  final Animation<double> matchAnimation;

  _CardAnimationController({
    required this.controller,
    required this.flipAnimation,
    required this.matchAnimation,
  });
}

class MemoryCard {
  final int id;
  final String symbol;
  bool isFlipped;
  bool isMatched;

  MemoryCard({
    required this.id,
    required this.symbol,
    this.isFlipped = false,
    this.isMatched = false,
  });
}

class _MemoryGameState extends State<MemoryGame> with TickerProviderStateMixin {
  List<MemoryCard> cards = [];
  List<MemoryCard> flippedCards = [];
  int moves = 0;
  int matches = 0;
  bool canFlip = true;
  Timer? _timer;
  int seconds = 0;
  String difficulty = 'Kolay';
  final Map<int, AnimationController> _flipControllers = {};
  final Map<int, AnimationController> _matchControllers = {};
  
  final Map<String, int> difficultySettings = {
    'Kolay': 8,    // 4x4 grid, 8 pairs
    'Orta': 18,    // 6x6 grid, 18 pairs
    'Zor': 32,     // 8x8 grid, 32 pairs
  };

  final List<String> symbols = [
    '🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼',
    '🐨', '🐯', '🦁', '🐮', '🐷', '🐸', '🐵', '🐔',
    '🐧', '🐦', '🐤', '🦆', '🦅', '🦉', '🦇', '🐺',
    '🐗', '🐴', '🦄', '🐝', '🐛', '🦋', '🐌', '🐞',
    '🐜', '🦟', '🦗', '🕷️', '🦂', '🐢', '🐍', '🦎',
    '🦖', '🦕', '🐙', '🦑', '🦐', '🦞', '🦀', '🐡',
  ];

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  void _initAnimations() {
    // Dispose old controllers
    for (var controller in _flipControllers.values) {
      controller.dispose();
    }
    for (var controller in _matchControllers.values) {
      controller.dispose();
    }
    _flipControllers.clear();
    _matchControllers.clear();

    // Create new controllers for each card
    for (var card in cards) {
      _flipControllers[card.id] = AnimationController(
        duration: const Duration(milliseconds: 400),
        vsync: this,
      );
      _matchControllers[card.id] = AnimationController(
        duration: const Duration(milliseconds: 600),
        vsync: this,
      );
    }
  }

  void _startNewGame() {
    _timer?.cancel();
    
    int pairCount = difficultySettings[difficulty]!;
    List<String> gameSymbols = symbols.take(pairCount).toList();
    
    cards.clear();
    int id = 0;
    
    // Her sembolden 2 tane oluştur
    for (String symbol in gameSymbols) {
      cards.add(MemoryCard(id: id++, symbol: symbol));
      cards.add(MemoryCard(id: id++, symbol: symbol));
    }
    
    // Kartları karıştır
    cards.shuffle();
    
    setState(() {
      flippedCards.clear();
      moves = 0;
      matches = 0;
      seconds = 0;
      canFlip = true;
    });

    _initAnimations();
    
    // Zamanlayıcıyı başlat
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        seconds++;
      });
    });
  }

  void _flipCard(MemoryCard card) {
    if (!canFlip || card.isFlipped || card.isMatched) return;
    
    setState(() {
      card.isFlipped = true;
      flippedCards.add(card);
    });

    _flipControllers[card.id]?.forward();
    
    if (flippedCards.length == 2) {
      moves++;
      canFlip = false;
      
      // 2 kart açıldı, eşleşme kontrolü yap
      Timer(const Duration(milliseconds: 1000), () {
        _checkMatch();
      });
    }
  }

  void _checkMatch() {
    if (flippedCards.length != 2) return;
    
    MemoryCard card1 = flippedCards[0];
    MemoryCard card2 = flippedCards[1];
    
    setState(() {
      if (card1.symbol == card2.symbol) {
        // Eşleşme var - animasyon oynat
        card1.isMatched = true;
        card2.isMatched = true;
        matches++;

        _matchControllers[card1.id]?.forward();
        _matchControllers[card2.id]?.forward();
        
        // Oyun bitti mi?
        if (matches == cards.length ~/ 2) {
          _timer?.cancel();
          Future.delayed(const Duration(milliseconds: 800), () {
            _showWinDialog();
          });
        }
      } else {
        // Eşleşme yok, kartları geri çevir
        _flipControllers[card1.id]?.reverse();
        _flipControllers[card2.id]?.reverse();
        
        Future.delayed(const Duration(milliseconds: 400), () {
          setState(() {
            card1.isFlipped = false;
            card2.isFlipped = false;
          });
        });
      }
      
      flippedCards.clear();
      canFlip = true;
    });
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('🎉 Tebrikler!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Oyunu tamamladınız!'),
            const SizedBox(height: 8),
            Text('Süre: ${_formatTime(seconds)}'),
            Text('Hamle: $moves'),
            Text('Zorluk: $difficulty'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _startNewGame();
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

  String _formatTime(int totalSeconds) {
    int minutes = totalSeconds ~/ 60;
    int seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  int get gridSize {
    int pairCount = difficultySettings[difficulty]!;
    if (pairCount <= 8) return 4;
    if (pairCount <= 18) return 6;
    return 8;
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var controller in _flipControllers.values) {
      controller.dispose();
    }
    for (var controller in _matchControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hafıza Oyunu'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                difficulty = value;
              });
              _startNewGame();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'Kolay', child: Text('Kolay (4x4)')),
              const PopupMenuItem(value: 'Orta', child: Text('Orta (6x6)')),
              const PopupMenuItem(value: 'Zor', child: Text('Zor (8x8)')),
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
          // Durum bilgisi
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('Süre: ${_formatTime(seconds)}'),
                Text('Hamle: $moves'),
                Text('Eşleşme: $matches/${cards.length ~/ 2}'),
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
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: gridSize,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemCount: cards.length,
                    itemBuilder: (context, index) {
                      MemoryCard card = cards[index];
                      final flipController = _flipControllers[card.id]!;
                      final matchController = _matchControllers[card.id]!;
                      
                      return GestureDetector(
                        onTap: () => _flipCard(card),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([flipController, matchController]),
                          builder: (context, child) {
                            final flipValue = flipController.value;
                            final matchValue = matchController.value;
                            final angle = flipValue * math.pi;
                            final scale = card.isMatched 
                                ? 1.0 + (math.sin(matchValue * math.pi) * 0.3)
                                : 1.0;

                            return Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..scale(scale)
                                ..rotateY(angle),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: angle > math.pi / 2
                                      ? Colors.white
                                      : Colors.blue.shade400,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: card.isMatched 
                                        ? Colors.green 
                                        : Colors.grey.shade300,
                                    width: card.isMatched ? 3 : 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 8,
                                      offset: Offset(0, 4 * scale),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: angle > math.pi / 2
                                      ? Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.rotationY(math.pi),
                                          child: Text(
                                            card.symbol,
                                            style: TextStyle(
                                              fontSize: gridSize == 4 ? 32 : gridSize == 6 ? 24 : 18,
                                            ),
                                          ),
                                        )
                                      : Icon(
                                          Icons.help_outline,
                                          color: Colors.white,
                                          size: gridSize == 4 ? 32 : gridSize == 6 ? 24 : 18,
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          
          // Kontroller
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: _startNewGame,
                  child: const Text('Yeni Oyun'),
                ),
                ElevatedButton(
                  onPressed: () {
                    _timer?.cancel();
                    Navigator.pop(context);
                  },
                  child: const Text('Çıkış'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}