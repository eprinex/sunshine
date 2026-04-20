import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:async';

/// Akıllı güneş karakteri - kendi kendine yönetilen, ara ara görünen, şakacı asistan
class SunBuddy extends StatefulWidget {
  const SunBuddy({super.key});

  @override
  State<SunBuddy> createState() => _SunBuddyState();
}

/// Global Sun Buddy controller - ekranda tek instance için
class SunBuddyController {
  static final SunBuddyController _instance = SunBuddyController._internal();
  factory SunBuddyController() => _instance;
  SunBuddyController._internal();

  final List<String> messages = [
    '☀️ Günaydın! Güzel bir gün olacak!',
    '😊 Harika gidiyorsun!',
    '💡 İpucu: Kalibrasyon yapmayı unutma!',
    '📏 Ölçümlerinde hassas ol, ben senin yanındayım!',
    '🎮 Ara vermek ister misin? Oyunlar seni bekliyor!',
    '📻 Müzik dinlerken çalışmak daha keyifli!',
    '✨ Bu uygulama seninle daha parlak!',
    '🌟 Projelerin harika görünüyor!',
    '💪 Sen yaparsın, ben sana inanıyorum!',
    '🎯 Bugünkü hedeflerine ulaştın mı?',
    '☕ Kahve molası zamanı geldi mi?',
    '🚀 Hızlısın! Ama doğruluk da önemli!',
    '📱 Tüm özelliklerimi keşfettin mi?',
    '🎨 Renkleri değiştirmeyi denedin mi?',
    '🌙 Koyu temayı aktif edersen gözlerin dinlenir!',
    '🤓 Bilgi: Zoom yaparak daha hassas ölçüm alabilirsin!',
    '💼 İş Araçları tam bir üretkenlik merkezi!',
    '🎪 Bazen eğlenmek de gerek, değil mi?',
    '🌈 Hayat renkli, uygulaman da!',
    '⚡ Hızlı ipucu: Undo için yukarıdaki düğmeyi kullan!',
  ];

  String getRandomMessage() {
    return messages[math.Random().nextInt(messages.length)];
  }
}

class _SunBuddyState extends State<SunBuddy> with TickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final AnimationController _visibilityController;
  late final Animation<double> _bounce;
  late final Animation<double> _slideIn;
  late final Animation<double> _fadeIn;
  late final Animation<double> _smile;
  Timer? _appearTimer;
  bool _isVisible = false;
  String _currentMessage = '';
  final _controller = SunBuddyController();

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _bounce = Tween<double>(begin: -4, end: 4).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );

    _visibilityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _slideIn = Tween<double>(begin: -150, end: 0).animate(
      CurvedAnimation(parent: _visibilityController, curve: Curves.elasticOut),
    );
    _fadeIn = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _visibilityController, curve: Curves.easeIn),
    );
    _smile = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _visibilityController, curve: Curves.elasticOut),
    );

    _scheduleNextAppearance();
  }

  void _scheduleNextAppearance() {
    final delaySeconds = 15 + math.Random().nextInt(30); // 15-45 saniye arası
    _appearTimer?.cancel();
    _appearTimer = Timer(Duration(seconds: delaySeconds), _appear);
  }

  void _appear() {
    if (!mounted) return;
    setState(() {
      _isVisible = true;
      _currentMessage = _controller.getRandomMessage();
    });
    _visibilityController.forward(from: 0);

    // 5-8 saniye sonra kaybol
    Future.delayed(Duration(seconds: 5 + math.Random().nextInt(4)), () {
      if (mounted) _disappear();
    });
  }

  void _disappear() {
    _visibilityController.reverse().then((_) {
      if (mounted) {
        setState(() => _isVisible = false);
        _scheduleNextAppearance();
      }
    });
  }

  @override
  void dispose() {
    _appearTimer?.cancel();
    _bounceController.dispose();
    _visibilityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: Listenable.merge([_visibilityController, _bounceController]),
      builder: (context, child) {
        return Positioned(
          left: 16 + _slideIn.value,
          top: 0,
          bottom: 0,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Opacity(
              opacity: _fadeIn.value,
              child: GestureDetector(
                onTap: () {
                  _showSnackMessage(context);
                  _disappear();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Mesaj balonu
                  Container(
                    constraints: const BoxConstraints(maxWidth: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Text(
                      _currentMessage,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Güneş karakteri
                  Transform.scale(
                    scale: _smile.value,
                    child: Transform.translate(
                      offset: Offset(0, _bounce.value),
                      child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xFFFFF7AD), Color(0xFFF59E0B)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                            blurRadius: 16,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Işınlar
                          ...List.generate(8, (i) {
                            final angle = (i * math.pi / 4);
                            return Positioned(
                              left: 32 + math.cos(angle) * 22 - 1,
                              top: 32 + math.sin(angle) * 22 - 6,
                              child: Transform.rotate(
                                angle: angle + math.pi / 2,
                                child: Container(
                                  width: 2,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFA500),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            );
                          }),
                          // Yüz
                          const Center(
                            child: Text(
                              '😊',
                              style: TextStyle(fontSize: 32),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSnackMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Text('☀️', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Expanded(child: Text(_currentMessage)),
          ],
        ),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Teşekkürler',
          onPressed: () {},
        ),
      ),
    );
  }
}
