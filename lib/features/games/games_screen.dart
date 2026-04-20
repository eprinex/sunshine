import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/games/memory_game.dart';
import 'package:sunshine_life_hub/features/games/number_puzzle_game.dart';
import 'package:sunshine_life_hub/features/games/tetris_game.dart';
import 'package:sunshine_life_hub/features/games/snake_game.dart';
import 'package:sunshine_life_hub/features/games/maze_game.dart';
import 'package:sunshine_life_hub/features/games/candy_crush/screens/candy_game_screen.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = [
      GameItem('🍬 Şeker Kırma', Icons.celebration, 'Match-3 oyunu', const Color(0xFFEC4899)),
      GameItem('Hafıza Oyunu', Icons.psychology, 'Kartları eşleştir', const Color(0xFFDC2626)),
      GameItem('Labirent', Icons.grid_4x4, 'Çıkışı bul', const Color(0xFF059669)),
      GameItem('Tetris', Icons.apps, 'Klasik blok oyunu', const Color(0xFF7C3AED)),
      GameItem('Snake', Icons.timeline, 'Yılan oyunu', const Color(0xFFF59E0B)),
      GameItem('Sayı Bulmacası', Icons.grid_on, '15-puzzle klasiği', const Color(0xFF2563EB)),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Akıl Oyunları'),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.surface.withValues(alpha: 0.3),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 0.9,
          ),
          itemCount: games.length,
          itemBuilder: (context, i) {
            final game = games[i];
            return _AnimatedGameCard(game: game, index: i);
          },
        ),
      ),
    );
  }
}

class _AnimatedGameCard extends StatefulWidget {
  final GameItem game;
  final int index;

  const _AnimatedGameCard({required this.game, required this.index});

  @override
  State<_AnimatedGameCard> createState() => _AnimatedGameCardState();
}

class _AnimatedGameCardState extends State<_AnimatedGameCard> {
  double _scale = 1.0;

  void _openGame() {
    Widget? gameScreen;
    switch (widget.game.title) {
      case '🍬 Şeker Kırma':
        gameScreen = const CandyGameScreen();
        break;
      case 'Hafıza Oyunu':
        gameScreen = const MemoryGame();
        break;
      case 'Labirent':
        gameScreen = const MazeGame();
        break;
      case 'Tetris':
        gameScreen = const TetrisGame();
        break;
      case 'Snake':
        gameScreen = const SnakeGame();
        break;
      case 'Sayı Bulmacası':
        gameScreen = const NumberPuzzleGame();
        break;
    }
    if (gameScreen != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => gameScreen!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1.0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(
          scale: value * _scale,
          child: child,
        );
      },
      child: GestureDetector(
        onTapDown: (_) => setState(() => _scale = 0.97),
        onTapCancel: () => setState(() => _scale = 1.0),
        onTapUp: (_) {
          setState(() => _scale = 1.0);
          _openGame();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                game.color.withValues(alpha: 0.85),
                game.color,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: game.color.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Decorative gloss
              Positioned(
                right: -30,
                top: -30,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              // Content
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1),
                      ),
                      child: Icon(game.icon, size: 48, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      game.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        game.description,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              // Corner badge
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_esports, size: 14, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        'OYUN',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.95), fontSize: 11, letterSpacing: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GameItem {
  final String title;
  final IconData icon;
  final String description;
  final Color color;

  GameItem(this.title, this.icon, this.description, this.color);
}
