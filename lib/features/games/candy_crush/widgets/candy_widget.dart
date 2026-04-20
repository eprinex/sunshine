import 'package:flutter/material.dart';
import '../models/candy.dart';
import '../models/candy_type.dart';

class CandyWidget extends StatelessWidget {
  final Candy candy;
  final double size;
  final VoidCallback? onTap;

  const CandyWidget({
    super.key,
    required this.candy,
    required this.size,
    this.onTap,
  });

  Color _getCandyColor(CandyType type) {
    switch (type) {
      case CandyType.red:
        return Colors.red.shade400;
      case CandyType.orange:
        return Colors.orange.shade400;
      case CandyType.yellow:
        return Colors.yellow.shade600;
      case CandyType.green:
        return Colors.green.shade400;
      case CandyType.blue:
        return Colors.blue.shade400;
      case CandyType.purple:
        return Colors.purple.shade400;
      case CandyType.pink:
        return Colors.pink.shade400;
      case CandyType.brown:
        return Colors.brown.shade400;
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

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _getCandyColor(candy.type),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.5),
            width: 2,
          ),
        ),
        child: Center(
          child: Text(
            _getCandyEmoji(candy.type),
            style: TextStyle(fontSize: size * 0.5),
          ),
        ),
      ),
    );
  }
}
