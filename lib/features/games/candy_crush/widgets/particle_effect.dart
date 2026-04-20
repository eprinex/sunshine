import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/candy_type.dart';

class ParticleEffect extends StatefulWidget {
  final Offset position;
  final Color color;
  final ParticleType type;
  final CandyType? candyType; // Şeker tipine göre özel patlama

  const ParticleEffect({
    super.key,
    required this.position,
    required this.color,
    this.type = ParticleType.explosion,
    this.candyType,
  });

  @override
  State<ParticleEffect> createState() => _ParticleEffectState();
}

enum ParticleType {
  explosion,
  stars,
  confetti,
  sparkle,
}

class _ParticleEffectState extends State<ParticleEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<Particle> particles;
  final _random = math.Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    particles = _generateParticles();
    _controller.forward();
  }

  List<Particle> _generateParticles() {
    // Şeker tipine göre özel patlama efektleri
    if (widget.candyType != null) {
      return _generateCandySpecificParticles(widget.candyType!);
    }

    final count = widget.type == ParticleType.confetti ? 20 : 12;
    return List.generate(count, (i) {
      final angle = (i / count) * 2 * math.pi;
      final speed = 50 + _random.nextDouble() * 100;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color,
        size: 4 + _random.nextDouble() * 6,
        rotation: _random.nextDouble() * math.pi * 2,
        shape: ParticleShape.circle,
      );
    });
  }

  List<Particle> _generateCandySpecificParticles(CandyType candyType) {
    switch (candyType) {
      case CandyType.red: // 🍬 Kırmızı - Spiral patlama
        return _generateSpiralExplosion();
      case CandyType.orange: // 🍊 Portakal - Dilim şeklinde
        return _generateSliceExplosion();
      case CandyType.yellow: // 🍋 Limon - Işın patlaması
        return _generateRayExplosion();
      case CandyType.green: // 🍏 Yeşil - Yaprak efekti
        return _generateLeafExplosion();
      case CandyType.blue: // 🫐 Mavi - Dalga efekti
        return _generateWaveExplosion();
      case CandyType.purple: // 🍇 Mor - Yıldız patlaması
        return _generateStarBurst();
      case CandyType.pink: // 🍓 Pembe - Kalp efekti
        return _generateHeartExplosion();
      case CandyType.brown: // 🍫 Kahverengi - Kare parçalar
        return _generateSquareExplosion();
    }
  }

  List<Particle> _generateSpiralExplosion() {
    return List.generate(16, (i) {
      final angle = (i / 16) * 4 * math.pi; // 2 tur spiral
      final radius = 30 + (i / 16) * 80;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * radius,
        velocityY: math.sin(angle) * radius,
        color: widget.color,
        size: 6 + _random.nextDouble() * 4,
        rotation: angle,
        shape: ParticleShape.circle,
      );
    });
  }

  List<Particle> _generateSliceExplosion() {
    return List.generate(8, (i) {
      final angle = (i / 8) * 2 * math.pi;
      final speed = 80 + _random.nextDouble() * 40;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color,
        size: 12 + _random.nextDouble() * 6,
        rotation: angle,
        shape: ParticleShape.triangle,
      );
    });
  }

  List<Particle> _generateRayExplosion() {
    return List.generate(12, (i) {
      final angle = (i / 12) * 2 * math.pi;
      final speed = 100 + _random.nextDouble() * 50;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color,
        size: 3 + _random.nextDouble() * 2,
        rotation: angle,
        shape: ParticleShape.line,
      );
    });
  }

  List<Particle> _generateLeafExplosion() {
    return List.generate(10, (i) {
      final angle = (i / 10) * 2 * math.pi;
      final speed = 60 + _random.nextDouble() * 60;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed - 30, // Yukarı doğru
        color: widget.color,
        size: 8 + _random.nextDouble() * 6,
        rotation: _random.nextDouble() * math.pi * 2,
        shape: ParticleShape.diamond,
      );
    });
  }

  List<Particle> _generateWaveExplosion() {
    return List.generate(20, (i) {
      final angle = (i / 20) * 2 * math.pi;
      final speed = 40 + (i % 2) * 60; // Dalga efekti
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color.withValues(alpha: 0.7),
        size: 5 + _random.nextDouble() * 4,
        rotation: 0,
        shape: ParticleShape.circle,
      );
    });
  }

  List<Particle> _generateStarBurst() {
    return List.generate(8, (i) {
      final angle = (i / 8) * 2 * math.pi;
      final speed = 70 + _random.nextDouble() * 50;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color,
        size: 10 + _random.nextDouble() * 5,
        rotation: angle,
        shape: ParticleShape.star,
      );
    });
  }

  List<Particle> _generateHeartExplosion() {
    return List.generate(12, (i) {
      final angle = (i / 12) * 2 * math.pi;
      final speed = 50 + _random.nextDouble() * 70;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed - 20,
        color: widget.color,
        size: 8 + _random.nextDouble() * 4,
        rotation: _random.nextDouble() * math.pi * 2,
        shape: ParticleShape.heart,
      );
    });
  }

  List<Particle> _generateSquareExplosion() {
    return List.generate(16, (i) {
      final angle = (i / 16) * 2 * math.pi;
      final speed = 60 + _random.nextDouble() * 60;
      return Particle(
        startX: widget.position.dx,
        startY: widget.position.dy,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed,
        color: widget.color,
        size: 6 + _random.nextDouble() * 6,
        rotation: _random.nextDouble() * math.pi * 2,
        shape: ParticleShape.square,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: ParticlePainter(
            particles: particles,
            progress: _controller.value,
            type: widget.type,
            candyType: widget.candyType,
          ),
          size: Size.infinite,
        );
      },
    );
  }
}

enum ParticleShape {
  circle,
  square,
  triangle,
  star,
  diamond,
  heart,
  line,
}

class Particle {
  final double startX;
  final double startY;
  final double velocityX;
  final double velocityY;
  final Color color;
  final double size;
  final double rotation;
  final ParticleShape shape;

  Particle({
    required this.startX,
    required this.startY,
    required this.velocityX,
    required this.velocityY,
    required this.color,
    required this.size,
    required this.rotation,
    this.shape = ParticleShape.circle,
  });
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  final double progress;
  final ParticleType type;
  final CandyType? candyType;

  ParticlePainter({
    required this.particles,
    required this.progress,
    required this.type,
    this.candyType,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in particles) {
      final t = progress;
      final gravity = 200.0;

      final x = particle.startX + particle.velocityX * t;
      final y = particle.startY + particle.velocityY * t + 0.5 * gravity * t * t;

      final opacity = (1 - progress).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = particle.color.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(particle.rotation + progress * math.pi * 2);

      // Şeker tipine göre özel şekiller
      if (candyType != null) {
        _drawParticleShape(canvas, particle, paint);
      } else {
        switch (type) {
          case ParticleType.explosion:
            canvas.drawCircle(Offset.zero, particle.size, paint);
            break;
          case ParticleType.stars:
            _drawStar(canvas, particle.size, paint);
            break;
          case ParticleType.confetti:
            canvas.drawRect(
              Rect.fromCenter(
                center: Offset.zero,
                width: particle.size,
                height: particle.size * 2,
              ),
              paint,
            );
            break;
          case ParticleType.sparkle:
            _drawSparkle(canvas, particle.size, paint);
            break;
        }
      }

      canvas.restore();
    }
  }

  void _drawParticleShape(Canvas canvas, Particle particle, Paint paint) {
    switch (particle.shape) {
      case ParticleShape.circle:
        canvas.drawCircle(Offset.zero, particle.size, paint);
        break;
      case ParticleShape.square:
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: particle.size,
            height: particle.size,
          ),
          paint,
        );
        break;
      case ParticleShape.triangle:
        _drawTriangle(canvas, particle.size, paint);
        break;
      case ParticleShape.star:
        _drawStar(canvas, particle.size, paint);
        break;
      case ParticleShape.diamond:
        _drawDiamond(canvas, particle.size, paint);
        break;
      case ParticleShape.heart:
        _drawHeart(canvas, particle.size, paint);
        break;
      case ParticleShape.line:
        canvas.drawLine(
          Offset(-particle.size, 0),
          Offset(particle.size, 0),
          paint..strokeWidth = 3,
        );
        break;
    }
  }

  void _drawTriangle(Canvas canvas, double size, Paint paint) {
    final path = Path();
    path.moveTo(0, -size);
    path.lineTo(size, size);
    path.lineTo(-size, size);
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawDiamond(Canvas canvas, double size, Paint paint) {
    final path = Path();
    path.moveTo(0, -size);
    path.lineTo(size, 0);
    path.lineTo(0, size);
    path.lineTo(-size, 0);
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawHeart(Canvas canvas, double size, Paint paint) {
    final path = Path();
    path.moveTo(0, size * 0.3);
    path.cubicTo(-size, -size * 0.5, -size * 1.5, size * 0.3, 0, size);
    path.cubicTo(size * 1.5, size * 0.3, size, -size * 0.5, 0, size * 0.3);
    canvas.drawPath(path, paint);
  }

  void _drawStar(Canvas canvas, double size, Paint paint) {
    final path = Path();
    for (int i = 0; i < 5; i++) {
      final angle = (i * 2 * math.pi / 5) - math.pi / 2;
      final x = math.cos(angle) * size;
      final y = math.sin(angle) * size;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      final innerAngle = angle + math.pi / 5;
      final innerX = math.cos(innerAngle) * size * 0.4;
      final innerY = math.sin(innerAngle) * size * 0.4;
      path.lineTo(innerX, innerY);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawSparkle(Canvas canvas, double size, Paint paint) {
    canvas.drawLine(Offset(-size, 0), Offset(size, 0), paint..strokeWidth = 2);
    canvas.drawLine(Offset(0, -size), Offset(0, size), paint);
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) => true;
}
