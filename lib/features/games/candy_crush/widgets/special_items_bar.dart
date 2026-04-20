import 'package:flutter/material.dart';
import '../models/special_item.dart';
import '../models/candy_type.dart';

class SpecialItemsBar extends StatelessWidget {
  final List<SpecialItem> items;
  final SpecialItem? activeItem;
  final Function(SpecialItem) onItemTap;

  const SpecialItemsBar({
    super.key,
    required this.items,
    this.activeItem,
    required this.onItemTap,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.purple.shade200.withValues(alpha: 0.3),
            Colors.purple.shade300.withValues(alpha: 0.5),
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome,
                  color: Colors.amber.shade300,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Özel Güçler',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final isActive = activeItem?.id == item.id;
                
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _SpecialItemCard(
                    item: item,
                    isActive: isActive,
                    onTap: () => onItemTap(item),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecialItemCard extends StatefulWidget {
  final SpecialItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _SpecialItemCard({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<_SpecialItemCard> createState() => _SpecialItemCardState();
}

class _SpecialItemCardState extends State<_SpecialItemCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _getItemColor(SpecialItemType type) {
    switch (type) {
      case SpecialItemType.none:
        return Colors.grey;
      case SpecialItemType.timeFreezer:
        return Colors.cyan;
      case SpecialItemType.rainbowCascade:
        return Colors.purple;
      case SpecialItemType.magneticPull:
        return Colors.red;
      case SpecialItemType.multiplier:
        return Colors.amber;
      case SpecialItemType.wildCard:
        return Colors.green;
      case SpecialItemType.gravityReverse:
        return Colors.blue;
      case SpecialItemType.colorSwap:
        return Colors.pink;
      case SpecialItemType.chainReaction:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getItemColor(widget.item.type);

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.scale(
            scale: widget.isActive ? _scaleAnimation.value : 1.0,
            child: Container(
              width: 70,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.8),
                    color,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.isActive
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.3),
                  width: widget.isActive ? 3 : 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.isActive
                        ? color.withValues(alpha: 0.6)
                        : Colors.black.withValues(alpha: 0.2),
                    blurRadius: widget.isActive ? 15 : 8,
                    spreadRadius: widget.isActive ? 2 : 0,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.item.emoji,
                    style: const TextStyle(fontSize: 32),
                  ),
                  if (widget.item.remainingUses > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${widget.item.remainingUses}',
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
