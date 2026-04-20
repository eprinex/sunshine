import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/candy.dart';
import '../models/candy_type.dart';

class AnimatedCandyWidget extends StatefulWidget {
  final Candy candy;
  final double size;
  final bool isSelected;
  final bool isMatched;
  final bool isHighlighted; // Özel güçler için vurgulama

  const AnimatedCandyWidget({
    super.key,
    required this.candy,
    required this.size,
    this.isSelected = false,
    this.isMatched = false,
    this.isHighlighted = false,
  });

  @override
  State<AnimatedCandyWidget> createState() => _AnimatedCandyWidgetState();
}

class _AnimatedCandyWidgetState extends State<AnimatedCandyWidget>
    with TickerProviderStateMixin {
  late AnimationController _idleController;
  late AnimationController _selectController;
  late AnimationController _matchController;
  late Animation<double> _idleAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  late double _randomIdleOffset; // Her şeker için benzersiz offset
  late double _randomIdleDuration; // Her şeker için benzersiz süre

  @override
  void initState() {
    super.initState();

    // Her şeker için benzersiz rastgele değerler (candy ID'sine göre)
    final random = math.Random(widget.candy.id);
    _randomIdleOffset = random.nextDouble() * 2 * math.pi; // 0 ile 2π arası
    _randomIdleDuration = 1500 + random.nextInt(1000).toDouble(); // 1500-2500ms arası

    // Idle animation (her şeker için benzersiz hareket)
    _idleController = AnimationController(
      duration: Duration(milliseconds: _randomIdleDuration.toInt()),
      vsync: this,
    )..repeat(reverse: true);

    _idleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _idleController, curve: Curves.easeInOut),
    );

    // Select animation
    _selectController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _selectController, curve: Curves.easeOut),
    );

    // Match animation
    _matchController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _rotationAnimation = Tween<double>(begin: 0.0, end: math.pi * 2).animate(
      CurvedAnimation(parent: _matchController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(AnimatedCandyWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isSelected && !oldWidget.isSelected) {
      _selectController.forward();
    } else if (!widget.isSelected && oldWidget.isSelected) {
      _selectController.reverse();
    }

    if (widget.isMatched && !oldWidget.isMatched) {
      _matchController.forward();
    }
  }

  @override
  void dispose() {
    _idleController.dispose();
    _selectController.dispose();
    _matchController.dispose();
    super.dispose();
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

  String _getCandyEmoji(CandyType type) {
    switch (type) {
      case CandyType.red:
        return '🍬';
      case CandyType.orange:
        return '🍊';
      case CandyType.yellow:
        return '🍋';
      case CandyType.green:
        return '🍏';
      case CandyType.blue:
        return '🫐';
      case CandyType.purple:
        return '🍇';
      case CandyType.pink:
        return '🍓';
      case CandyType.brown:
        return '🍫';
    }
  }

  IconData? _getSpecialIcon(SpecialCandyType type) {
    switch (type) {
      case SpecialCandyType.bomb:
        return Icons.flash_on;
      case SpecialCandyType.horizontalLine:
        return Icons.horizontal_rule;
      case SpecialCandyType.verticalLine:
        return Icons.more_vert;
      case SpecialCandyType.colorBomb:
        return Icons.auto_awesome;
      case SpecialCandyType.none:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _idleController,
        _selectController,
        _matchController,
      ]),
      builder: (context, child) {
        // Her şeker için benzersiz idle hareketi
        final idleOffset = math.sin((_idleAnimation.value * math.pi) + _randomIdleOffset) * 3;
        final scale = _scaleAnimation.value;
        final rotation = _rotationAnimation.value;
        final matchScale = widget.isMatched
            ? 1.0 + math.sin(_matchController.value * math.pi) * 0.5
            : 1.0;
        final opacity = widget.isMatched
            ? (1 - _matchController.value).clamp(0.0, 1.0)
            : 1.0;

        return Transform.translate(
          offset: Offset(0, idleOffset),
          child: Transform.scale(
            scale: scale * matchScale,
            child: Transform.rotate(
              angle: rotation,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _getCandyColor(widget.candy.type).withValues(alpha: 0.9),
                        _getCandyColor(widget.candy.type),
                        _getCandyColor(widget.candy.type).withValues(alpha: 0.7),
                      ],
                      stops: const [0.0, 0.6, 1.0],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _getCandyColor(widget.candy.type)
                            .withValues(alpha: widget.isSelected || widget.isHighlighted ? 0.8 : 0.4),
                        blurRadius: widget.isSelected || widget.isHighlighted ? 25 : 12,
                        spreadRadius: widget.isSelected || widget.isHighlighted ? 4 : 1,
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: widget.isHighlighted 
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.6),
                      width: widget.isHighlighted ? 4 : 3,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Gloss effect
                      Positioned(
                        top: widget.size * 0.15,
                        left: widget.size * 0.2,
                        child: Container(
                          width: widget.size * 0.3,
                          height: widget.size * 0.2,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                      ),
                      // Emoji
                      Center(
                        child: Text(
                          _getCandyEmoji(widget.candy.type),
                          style: TextStyle(
                            fontSize: widget.size * 0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Special candy icon
                      if (widget.candy.specialType != SpecialCandyType.none)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              _getSpecialIcon(widget.candy.specialType),
                              size: widget.size * 0.25,
                              color: Colors.amber.shade700,
                            ),
                          ),
                        ),
                      // Selection ring
                      if (widget.isSelected)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 4,
                              ),
                            ),
                          ),
                        ),
                      // Highlight ring for special powers
                      if (widget.isHighlighted)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.yellow,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
