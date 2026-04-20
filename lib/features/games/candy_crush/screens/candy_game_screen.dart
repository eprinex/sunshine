import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/game_controller.dart';
import '../models/game_state.dart';
import '../models/candy_type.dart';
import '../models/special_item.dart';
import '../widgets/enhanced_game_board.dart';

class CandyGameScreen extends ConsumerStatefulWidget {
  const CandyGameScreen({super.key});

  @override
  ConsumerState<CandyGameScreen> createState() => _CandyGameScreenState();
}

class _CandyGameScreenState extends ConsumerState<CandyGameScreen>
    with TickerProviderStateMixin {
  bool _dialogShown = false;

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameControllerProvider);
    final controller = ref.read(gameControllerProvider.notifier);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_dialogShown) {
        if (gameState.status == GameStatus.won) {
          _dialogShown = true;
          _showWinDialog(context, gameState, controller);
        } else if (gameState.status == GameStatus.lost) {
          _dialogShown = true;
          _showLoseDialog(context, gameState, controller);
        }
      }
    });

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A0080), Color(0xFF8B0057), Color(0xFFFF6B35)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // --- ÜST BAR (kompakt) ---
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildStatChip(Icons.flag_rounded, '${gameState.targetScore}', Colors.orange),
                          _buildScoreChip(gameState.score),
                          _buildStatChip(Icons.touch_app, '${gameState.movesLeft}', Colors.lightBlue),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
                      onPressed: () {
                        _dialogShown = false;
                        controller.resetGame();
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    ),
                  ],
                ),
              ),

              // --- İLERLEME ÇUBUĞU ---
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _buildProgressBar(gameState),
              ),

              const SizedBox(height: 4),

              // --- OYUN TAHTASI (maksimum alan) ---
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: EnhancedGameBoard(
                      activeSpecialItem: gameState.activeSpecialItem,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 4),

              // --- ÖZEL GÜÇLER ÇUBUĞU ---
              _buildSpecialItemsBar(gameState, controller),

              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreChip(int score) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFD700), Color(0xFFFF8C00)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withValues(alpha: 0.5),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star, color: Colors.white, size: 16),
          const SizedBox(width: 4),
          Text(
            '$score',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(GameState gameState) {
    final progress = (gameState.score / gameState.targetScore).clamp(0.0, 1.0);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              Container(
                height: 10,
                color: Colors.white.withValues(alpha: 0.2),
              ),
              AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 400),
                widthFactor: progress,
                child: Container(
                  height: 10,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF00E676), Color(0xFF00BCD4), Color(0xFF9C27B0)],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [1, 2, 3].map((level) {
            final threshold = level == 1 ? 0.7 : level == 2 ? 1.0 : 1.5;
            final isActive = progress >= threshold;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                isActive ? Icons.star_rounded : Icons.star_outline_rounded,
                color: isActive ? Colors.amber : Colors.white38,
                size: 22,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSpecialItemsBar(GameState gameState, GameController controller) {
    if (gameState.specialItems.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          const Text(
            '⚡',
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: gameState.specialItems.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final item = gameState.specialItems[i];
                final isActive = gameState.activeSpecialItem?.id == item.id;
                return _SpecialItemButton(
                  item: item,
                  isActive: isActive,
                  onTap: () {
                    controller.activateSpecialItem(item);
                  },
                );
              },
            ),
          ),
          if (gameState.activeSpecialItem != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.touch_app, color: Colors.white70, size: 16),
                  Text(
                    gameState.activeSpecialItem!.type == SpecialItemType.colorSwap
                        ? '2 şeker\nseç'
                        : gameState.activeSpecialItem!.type == SpecialItemType.magneticPull
                            ? 'Renk\nseç'
                            : 'Aktif!',
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showWinDialog(BuildContext context, GameState gameState, GameController controller) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF1A0030),
        title: Column(
          children: [
            const Text('🎉', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 8),
            const Text(
              'Tebrikler!',
              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) => Icon(
                i < gameState.stars ? Icons.star_rounded : Icons.star_outline_rounded,
                color: Colors.amber,
                size: 40,
              )),
            ),
          ],
        ),
        content: Text(
          'Skor: ${gameState.score}\nKalan Hamle: ${gameState.movesLeft}',
          style: const TextStyle(color: Colors.white70, fontSize: 16),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _dialogShown = false;
              controller.resetGame();
            },
            child: const Text('Tekrar Oyna', style: TextStyle(color: Colors.amber)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            child: const Text('Çıkış'),
          ),
        ],
      ),
    );
  }

  void _showLoseDialog(BuildContext context, GameState gameState, GameController controller) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF1A0030),
        title: const Column(
          children: [
            Text('😢', style: TextStyle(fontSize: 60)),
            Text(
              'Hamle Bitti!',
              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Skor: ${gameState.score} / ${gameState.targetScore}',
          style: const TextStyle(color: Colors.white70),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _dialogShown = false;
              controller.resetGame();
            },
            child: const Text('Tekrar Dene', style: TextStyle(color: Colors.amber)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Çıkış', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }
}

class _SpecialItemButton extends StatefulWidget {
  final SpecialItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _SpecialItemButton({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<_SpecialItemButton> createState() => _SpecialItemButtonState();
}

class _SpecialItemButtonState extends State<_SpecialItemButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color get _itemColor {
    switch (widget.item.type) {
      case SpecialItemType.timeFreezer: return Colors.cyan;
      case SpecialItemType.rainbowCascade: return Colors.purple;
      case SpecialItemType.magneticPull: return Colors.red;
      case SpecialItemType.multiplier: return Colors.amber;
      case SpecialItemType.wildCard: return Colors.green;
      case SpecialItemType.gravityReverse: return Colors.blue;
      case SpecialItemType.colorSwap: return Colors.pink;
      case SpecialItemType.chainReaction: return Colors.orange;
      case SpecialItemType.none: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final scale = widget.isActive ? 1.0 + _pulse.value * 0.1 : 1.0;
        return Transform.scale(
          scale: scale,
          child: GestureDetector(
            onTap: widget.onTap,
            child: Container(
              width: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _itemColor.withValues(alpha: 0.8),
                    _itemColor,
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.isActive ? Colors.white : Colors.white30,
                  width: widget.isActive ? 2.5 : 1,
                ),
                boxShadow: widget.isActive
                    ? [BoxShadow(color: _itemColor.withValues(alpha: 0.7), blurRadius: 12, spreadRadius: 2)]
                    : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(widget.item.emoji, style: const TextStyle(fontSize: 24)),
                  if (widget.item.remainingUses > 0)
                    Text(
                      'x${widget.item.remainingUses}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
