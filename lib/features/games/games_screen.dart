import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/games/memory_game.dart';
import 'package:sunshine_life_hub/features/games/number_puzzle_game.dart';
import 'package:sunshine_life_hub/features/games/game_2048.dart';
import 'package:sunshine_life_hub/features/games/sun_arrows/sun_arrows_game.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/widgets/draw_guess_leaderboard_card.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = [
      GameItem(
        'Çiz & Tahmin',
        Icons.brush_rounded,
        'Canlı çok oyunculu çizim',
        const Color(0xFF0EA5E9),
        const Color(0xFF6366F1),
        route: '/games/draw-guess',
        live: true,
      ),
      GameItem(
        'Güneş Okları',
        Icons.wb_sunny_rounded,
        'Ok bulmaca · 60 seviye',
        const Color(0xFFE8A838),
        const Color(0xFFC45C26),
      ),
      GameItem(
        'Sayı Bulmacası',
        Icons.grid_on,
        '15-puzzle klasiği',
        const Color(0xFF2563EB),
        const Color(0xFF1E40AF),
      ),
      GameItem(
        '2048',
        Icons.apps,
        'Karoları birleştir',
        const Color(0xFFF59E0B),
        const Color(0xFFD97706),
      ),
      GameItem(
        'Hafıza Oyunu',
        Icons.psychology,
        'Kartları eşleştir',
        const Color(0xFFDC2626),
        const Color(0xFFB91C1C),
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      },
      child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: const Text('Akıl Oyunları'),
        elevation: 0,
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
        child: ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: games.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) return const DrawGuessLeaderboardCard();
            final game = games[i - 1];
            return _AnimatedGameCard(game: game, index: i - 1);
          },
        ),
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

class _AnimatedGameCardState extends State<_AnimatedGameCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.elasticOut,
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    // Stagger animasyonu
    Future.delayed(Duration(milliseconds: widget.index * 100), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openGame() {
    if (widget.game.route != null) {
      context.push(widget.game.route!);
      return;
    }
    Widget? gameScreen;
    switch (widget.game.title) {
      case 'Güneş Okları':
        gameScreen = const SunArrowsGame();
        break;
      case 'Hafıza Oyunu':
        gameScreen = const MemoryGame();
        break;
      case '2048':
        gameScreen = const Game2048();
        break;
      case 'Sayı Bulmacası':
        gameScreen = const NumberPuzzleGame();
        break;
    }
    if (gameScreen != null) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => gameScreen!,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.95, end: 1.0).animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOut),
                ),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return SlideTransition(
      position: _slideAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _isPressed = true),
            onTapCancel: () => setState(() => _isPressed = false),
            onTapUp: (_) {
              setState(() => _isPressed = false);
              _openGame();
            },
            child: AnimatedScale(
              scale: _isPressed ? 0.97 : 1.0,
              duration: const Duration(milliseconds: 100),
              child: Container(
                height: 140,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      game.color,
                      game.secondaryColor,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: game.color.withValues(alpha: 0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    // Decorative circles
                    Positioned(
                      right: -40,
                      top: -40,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      left: -20,
                      bottom: -20,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                    // Content
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Row(
                        children: [
                          // Icon
                          Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              game.icon,
                              size: 36,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 20),

                          // Text
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  game.title,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  game.description,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white.withValues(alpha: 0.9),
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Arrow
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Badge
                    Positioned(
                      right: 20,
                      top: 20,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.sports_esports,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.game.live ? 'CANLI' : 'OYNA',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.95),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
  final Color secondaryColor;
  final String? route;
  final bool live;

  GameItem(
    this.title,
    this.icon,
    this.description,
    this.color,
    this.secondaryColor, {
    this.route,
    this.live = false,
  });
}
