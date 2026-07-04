import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SunAssistantWidget extends StatefulWidget {
  final VoidCallback? onTap;

  const SunAssistantWidget({super.key, this.onTap});

  @override
  State<SunAssistantWidget> createState() => _SunAssistantWidgetState();
}

class _SunAssistantWidgetState extends State<SunAssistantWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _rotationAnimation = Tween<double>(begin: 0, end: 2 * 3.14159).animate(
      CurvedAnimation(parent: _controller, curve: Curves.linear),
    );

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (widget.onTap != null) {
          widget.onTap!();
        } else {
          // Navigate to new chat screen
          context.push('/sun-chat');
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          // A combination of scale (pulsing) and rotation for a "Sun" effect
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Color(0xFFFFD54F), // Light amber
                    Color(0xFFFF8F00), // Amber
                    Color(0xFFE65100), // Orange
                  ],
                  stops: [0.1, 0.6, 1.0],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF8F00).withValues(alpha: 0.6),
                    blurRadius: 20 * _scaleAnimation.value,
                    spreadRadius: 2 * _scaleAnimation.value,
                  ),
                ],
              ),
              child: Transform.rotate(
                angle: _rotationAnimation.value,
                child: const Icon(
                  Icons.wb_sunny_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
