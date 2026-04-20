import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/game_controller.dart';
import '../models/game_state.dart';
import '../models/candy_type.dart';
import '../models/special_item.dart';
import 'animated_candy_widget.dart';
import 'particle_effect.dart';

class EnhancedGameBoard extends ConsumerStatefulWidget {
  final SpecialItem? activeSpecialItem;
  
  const EnhancedGameBoard({
    super.key,
    this.activeSpecialItem,
  });

  @override
  ConsumerState<EnhancedGameBoard> createState() => _EnhancedGameBoardState();
}

class _EnhancedGameBoardState extends ConsumerState<EnhancedGameBoard>
    with TickerProviderStateMixin {
  int? selectedRow;
  int? selectedCol;
  List<ParticleEffectData> particles = [];
  late AnimationController _comboController;
  late Animation<double> _comboAnimation;
  
  // Özel güç modları
  final List<(int, int)> _colorSwapSelections = []; // Renk değiştirici için seçimler
  CandyType? _magneticTargetColor; // Manyetik çekim hedef rengi

  @override
  void initState() {
    super.initState();
    _comboController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _comboAnimation = CurvedAnimation(
      parent: _comboController,
      curve: Curves.elasticOut,
    );
  }

  @override
  void dispose() {
    _comboController.dispose();
    super.dispose();
  }

  void _addParticleEffect(Offset position, Color color, ParticleType type, {CandyType? candyType}) {
    setState(() {
      particles.add(ParticleEffectData(
        position: position,
        color: color,
        type: type,
        timestamp: DateTime.now(),
        candyType: candyType,
      ));
    });

    // Remove after animation
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          particles.removeWhere(
            (p) => p.timestamp.difference(DateTime.now()).inMilliseconds.abs() > 800,
          );
        });
      }
    });
  }

  Color _getCandyColor(CandyType type) {
    switch (type) {
      case CandyType.red:
        return const Color(0xFFE53E3E);
      case CandyType.orange:
        return const Color(0xFFF97316);
      case CandyType.yellow:
        return const Color(0xFFFBBF24);
      case CandyType.green:
        return const Color(0xFF10B981);
      case CandyType.blue:
        return const Color(0xFF3B82F6);
      case CandyType.purple:
        return const Color(0xFF8B5CF6);
      case CandyType.pink:
        return const Color(0xFFEC4899);
      case CandyType.brown:
        return const Color(0xFF92400E);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameControllerProvider);
    final controller = ref.read(gameControllerProvider.notifier);

    // Trigger combo animation
    if (gameState.comboCount > 1) {
      _comboController.forward(from: 0);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth;
        final cellSize = boardSize / gameState.cols;

        return Container(
          width: boardSize,
          height: boardSize,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.indigo.shade900.withValues(alpha: 0.8),
                Colors.purple.shade800.withValues(alpha: 0.6),
                Colors.pink.shade700.withValues(alpha: 0.4),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              children: [
                // Grid background with pattern
                CustomPaint(
                  size: Size(boardSize, boardSize),
                  painter: GridPatternPainter(
                    rows: gameState.rows,
                    cols: gameState.cols,
                  ),
                ),

                // Candies
                ...List.generate(
                  gameState.rows,
                  (row) => List.generate(
                    gameState.cols,
                    (col) {
                      final cell = gameState.grid[row][col];
                      if (cell.candy == null) return const SizedBox.shrink();

                      final isSelected = selectedRow == row && selectedCol == col;
                      final candy = cell.candy!;
                      
                      // Özel güç vurguları
                      bool isHighlighted = false;
                      if (widget.activeSpecialItem?.type == SpecialItemType.magneticPull && 
                          _magneticTargetColor != null && candy.type == _magneticTargetColor) {
                        isHighlighted = true;
                      }
                      if (widget.activeSpecialItem?.type == SpecialItemType.colorSwap && 
                          _colorSwapSelections.contains((row, col))) {
                        isHighlighted = true;
                      }

                      return AnimatedPositioned(
                        key: ValueKey(candy.id),
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeInOut,
                        left: col * cellSize + cellSize * 0.05,
                        top: row * cellSize + cellSize * 0.05,
                        child: GestureDetector(
                          onTap: () => _onCandyTap(row, col, controller, cellSize),
                          child: AnimatedCandyWidget(
                            candy: candy,
                            size: cellSize * 0.9, // Daha büyük şekerler
                            isSelected: isSelected,
                            isMatched: candy.isMatched,
                            isHighlighted: isHighlighted,
                          ),
                        ),
                      );
                    },
                  ),
                ).expand((e) => e),

                // Particle effects
                ...particles.map(
                  (p) => ParticleEffect(
                    key: ValueKey(p.timestamp),
                    position: p.position,
                    color: p.color,
                    type: p.type,
                    candyType: p.candyType,
                  ),
                ),

                // Combo indicator with animation
                if (gameState.comboCount > 1)
                  Positioned(
                    top: 20,
                    left: 0,
                    right: 0,
                    child: ScaleTransition(
                      scale: _comboAnimation,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.orange.shade400,
                                Colors.red.shade500,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orange.withValues(alpha: 0.8),
                                blurRadius: 15,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.whatshot,
                                color: Colors.white,
                                size: 24,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'COMBO x${gameState.comboCount}!',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black26,
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Özel güç durumu göstergesi
                if (widget.activeSpecialItem != null)
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          _getSpecialItemInstruction(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _getSpecialItemInstruction() {
    if (widget.activeSpecialItem == null) return '';
    
    switch (widget.activeSpecialItem!.type) {
      case SpecialItemType.colorSwap:
        return _colorSwapSelections.isEmpty 
            ? '${widget.activeSpecialItem!.emoji} İlk şekeri seç'
            : _colorSwapSelections.length == 1
                ? '${widget.activeSpecialItem!.emoji} İkinci şekeri seç'
                : '${widget.activeSpecialItem!.emoji} Renkler değiştiriliyor...';
      case SpecialItemType.magneticPull:
        return _magneticTargetColor == null
            ? '${widget.activeSpecialItem!.emoji} Çekilecek rengi seç'
            : '${widget.activeSpecialItem!.emoji} ${_getCandyTypeName(_magneticTargetColor!)} çekiliyor...';
      case SpecialItemType.wildCard:
        return '${widget.activeSpecialItem!.emoji} Joker aktif - herhangi iki şekeri değiştir';
      case SpecialItemType.chainReaction:
        return '${widget.activeSpecialItem!.emoji} Zincirleme aktif - eşleşme yap';
      default:
        return '${widget.activeSpecialItem!.emoji} ${widget.activeSpecialItem!.name} aktif';
    }
  }

  String _getCandyTypeName(CandyType type) {
    switch (type) {
      case CandyType.red: return 'Kırmızı';
      case CandyType.orange: return 'Turuncu';
      case CandyType.yellow: return 'Sarı';
      case CandyType.green: return 'Yeşil';
      case CandyType.blue: return 'Mavi';
      case CandyType.purple: return 'Mor';
      case CandyType.pink: return 'Pembe';
      case CandyType.brown: return 'Kahverengi';
    }
  }

  void _onCandyTap(int row, int col, GameController controller, double cellSize) {
    final gameState = ref.read(gameControllerProvider);
    if (gameState.status != GameStatus.idle) return;

    final cell = gameState.grid[row][col];
    if (cell.candy == null) return;

    // Özel güç modları
    if (widget.activeSpecialItem != null) {
      _handleSpecialItemTap(row, col, controller, cellSize);
      return;
    }

    // Normal oyun modu
    if (selectedRow == null || selectedCol == null) {
      // İlk seçim
      setState(() {
        selectedRow = row;
        selectedCol = col;
      });
    } else {
      // İkinci seçim - swap yap
      _addParticleEffect(
        Offset(col * cellSize + cellSize / 2, row * cellSize + cellSize / 2),
        _getCandyColor(cell.candy!.type),
        ParticleType.sparkle,
        candyType: cell.candy!.type,
      );

      controller.swapCandies(selectedRow!, selectedCol!, row, col);
      setState(() {
        selectedRow = null;
        selectedCol = null;
      });
    }
  }

  void _handleSpecialItemTap(int row, int col, GameController controller, double cellSize) {
    final cell = ref.read(gameControllerProvider).grid[row][col];
    if (cell.candy == null) return;

    switch (widget.activeSpecialItem!.type) {
      case SpecialItemType.colorSwap:
        setState(() {
          if (_colorSwapSelections.length < 2) {
            _colorSwapSelections.add((row, col));
            if (_colorSwapSelections.length == 2) {
              // İki şeker seçildi, renkleri değiştir
              controller.executeColorSwap(_colorSwapSelections[0], _colorSwapSelections[1]);
              _colorSwapSelections.clear();
            }
          }
        });
        break;

      case SpecialItemType.magneticPull:
        if (_magneticTargetColor == null) {
          setState(() {
            _magneticTargetColor = cell.candy!.type;
          });
          controller.executeMagneticPull(_magneticTargetColor!);
          Future.delayed(const Duration(milliseconds: 1500), () {
            if (mounted) {
              setState(() {
                _magneticTargetColor = null;
              });
            }
          });
        }
        break;

      case SpecialItemType.wildCard:
        // Joker - herhangi iki şekeri değiştir
        if (selectedRow == null || selectedCol == null) {
          setState(() {
            selectedRow = row;
            selectedCol = col;
          });
        } else {
          controller.swapCandiesWithWildCard(selectedRow!, selectedCol!, row, col);
          setState(() {
            selectedRow = null;
            selectedCol = null;
          });
        }
        break;

      case SpecialItemType.chainReaction:
        // Zincirleme - normal eşleşme yap ama komşuları da patlar
        if (selectedRow == null || selectedCol == null) {
          setState(() {
            selectedRow = row;
            selectedCol = col;
          });
        } else {
          controller.swapCandiesWithChainReaction(selectedRow!, selectedCol!, row, col);
          setState(() {
            selectedRow = null;
            selectedCol = null;
          });
        }
        break;

      default:
        // Diğer özel güçler için normal seçim
        if (selectedRow == null || selectedCol == null) {
          setState(() {
            selectedRow = row;
            selectedCol = col;
          });
        } else {
          controller.swapCandies(selectedRow!, selectedCol!, row, col);
          setState(() {
            selectedRow = null;
            selectedCol = null;
          });
        }
        break;
    }
  }
}

class ParticleEffectData {
  final Offset position;
  final Color color;
  final ParticleType type;
  final DateTime timestamp;
  final CandyType? candyType; // Şeker tipine göre özel patlama

  ParticleEffectData({
    required this.position,
    required this.color,
    required this.type,
    required this.timestamp,
    this.candyType,
  });
}

class GridPatternPainter extends CustomPainter {
  final int rows;
  final int cols;

  GridPatternPainter({required this.rows, required this.cols});

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / cols;
    final cellHeight = size.height / rows;

    final paint1 = Paint()..color = Colors.white.withValues(alpha: 0.3);
    final paint2 = Paint()..color = Colors.white.withValues(alpha: 0.15);

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final isEven = (r + c) % 2 == 0;
        final rect = Rect.fromLTWH(
          c * cellWidth,
          r * cellHeight,
          cellWidth,
          cellHeight,
        );
        canvas.drawRect(rect, isEven ? paint1 : paint2);
      }
    }

    // Grid lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 1;

    for (int i = 0; i <= cols; i++) {
      canvas.drawLine(
        Offset(i * cellWidth, 0),
        Offset(i * cellWidth, size.height),
        linePaint,
      );
    }

    for (int i = 0; i <= rows; i++) {
      canvas.drawLine(
        Offset(0, i * cellHeight),
        Offset(size.width, i * cellHeight),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(GridPatternPainter oldDelegate) => false;
}
