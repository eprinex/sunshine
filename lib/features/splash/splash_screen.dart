import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/features/auth/services/account_access_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:sunshine_life_hub/services/backup/restore_signal.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _mainController;
  late final AnimationController _rotateController;
  late final AnimationController _pulseController;

  late final Animation<double> _fadeIn;
  late final Animation<double> _scale;
  late final Animation<double> _glowOpacity;
  late final Animation<double> _textSlide;
  late final Animation<double> _textFade;

  @override
  void initState() {
    super.initState();

    // Ana animasyon — 2.4 saniye
    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // Güneş ışınları sürekli döner
    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    )..repeat();

    // Parıltı nabız gibi atar
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _fadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _scale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.0, 0.55, curve: Curves.elasticOut),
      ),
    );

    _glowOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.3, 0.9, curve: Curves.easeInOut),
      ),
    );

    _textSlide = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.45, 0.85, curve: Curves.easeOut),
      ),
    );

    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.45, 0.85, curve: Curves.easeOut),
      ),
    );

    unawaited(_mainController.forward());

    Future.delayed(const Duration(milliseconds: 2800), () async {
      if (!mounted) return;

      if (!AppBootstrap.firebaseReady) {
        context.go('/cloud-auth');
        return;
      }

      // Check if onboarding is completed
      final prefs = await SharedPreferences.getInstance();
      final onboardingCompleted =
          prefs.getBool('onboarding_completed') ?? false;

      if (!onboardingCompleted) {
        if (!mounted) return;
        context.go('/onboarding');
        return;
      }

      if (!mounted) return;
      final loggedIn = FirebaseAuth.instance.currentUser != null;

      if (!loggedIn) {
        context.go('/cloud-auth');
        return;
      }

      final active = await AccountAccessService.ensureActive();
      if (!mounted) return;
      if (!active) {
        context.go('/cloud-auth');
        return;
      }

      // Logged in: check backup
      final hasRestoredBefore =
          prefs.getBool('backup_restore_checked') ?? false;

      if (!hasRestoredBefore) {
        try {
          final restoreService = RestoreService.getInstance();
          final hasBackup = await restoreService.hasCloudBackup().timeout(
            const Duration(seconds: 15),
            onTimeout: () => false,
          );

          if (hasBackup && mounted) {
            final metadata = await restoreService.getBackupMetadata();
            if (metadata != null) {
              final shouldRestore = await FirstTimeBackupFoundDialog.show(
                context,
                metadata,
              );

              if (shouldRestore == true) {
                await restoreService.restoreAll(onProgress: (_) {});
                RestoreSignal.notifyDataRestored();
              }
            }
          }
        } catch (_) {}
        await prefs.setBool('backup_restore_checked', true);
      }

      if (mounted) context.go('/');
    });
  }

  @override
  void dispose() {
    _mainController.dispose();
    _rotateController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF1A0A00),
                    const Color(0xFF2D1200),
                    const Color(0xFF1A0A00),
                  ]
                : [
                    const Color(0xFFFFF8E1),
                    const Color(0xFFFFECB3),
                    const Color(0xFFFFF3E0),
                  ],
          ),
        ),
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _mainController,
            _rotateController,
            _pulseController,
          ]),
          builder: (context, _) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Güneş animasyonu
                  FadeTransition(
                    opacity: _fadeIn,
                    child: ScaleTransition(
                      scale: _scale,
                      child: SizedBox(
                        width: 180,
                        height: 180,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Dış parıltı halkası — Opacity yerine CustomPaint ile çiziliyor
                            CustomPaint(
                              size: const Size(170, 170),
                              painter: _GlowPainter(
                                glowOpacity: _glowOpacity.value,
                                pulseValue: _pulseController.value,
                              ),
                            ),

                            // Dönen ışınlar
                            Transform.rotate(
                              angle: _rotateController.value * 2 * math.pi,
                              child: CustomPaint(
                                size: const Size(160, 160),
                                painter: _SunRaysPainter(
                                  opacity: _glowOpacity.value,
                                  isDark: isDark,
                                ),
                              ),
                            ),

                            // Güneş çekirdeği
                            Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.amber.shade100,
                                    Colors.amber.shade400,
                                    Colors.orange.shade600,
                                  ],
                                  stops: const [0.0, 0.6, 1.0],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.amber.withValues(alpha: 0.6),
                                    blurRadius: 20,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.wb_sunny_rounded,
                                size: 48,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Uygulama adı — FadeTransition kullan, Opacity değil
                  FadeTransition(
                    opacity: _textFade,
                    child: Transform.translate(
                      offset: Offset(0, _textSlide.value),
                      child: Column(
                        children: [
                          Text(
                            'SUNSHINE',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 6,
                              color: isDark
                                  ? Colors.amber.shade300
                                  : const Color(0xFFE65100),
                              shadows: [
                                Shadow(
                                  color: Colors.amber.withValues(alpha: 0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'LIFE HUB',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 8,
                              color: isDark
                                  ? Colors.amber.shade100.withValues(alpha: 0.7)
                                  : const Color(
                                      0xFFBF360C,
                                    ).withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 64),

                  // Yükleniyor göstergesi — FadeTransition kullan
                  FadeTransition(
                    opacity: _textFade,
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isDark
                              ? Colors.amber.shade300
                              : Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Parıltı halkasını Opacity widget olmadan çizen CustomPainter
class _GlowPainter extends CustomPainter {
  final double glowOpacity;
  final double pulseValue;

  _GlowPainter({required this.glowOpacity, required this.pulseValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final alpha = (glowOpacity * (0.4 + pulseValue * 0.3)).clamp(0.0, 1.0);
    final blurRadius = 50 + pulseValue * 30;

    final paint = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: alpha * 0.5)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius / 3);

    canvas.drawCircle(center, radius * 0.85, paint);
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.glowOpacity != glowOpacity || old.pulseValue != pulseValue;
}

/// Güneş ışınlarını çizen CustomPainter
class _SunRaysPainter extends CustomPainter {
  final double opacity;
  final bool isDark;

  _SunRaysPainter({required this.opacity, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rayCount = 12;
    final innerRadius = size.width * 0.32;
    final outerRadius = size.width * 0.48;

    final paint = Paint()
      ..color = (isDark ? Colors.amber.shade300 : Colors.amber.shade600)
          .withValues(alpha: opacity * 0.7)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final shortPaint = Paint()
      ..color = (isDark ? Colors.orange.shade200 : Colors.orange.shade400)
          .withValues(alpha: opacity * 0.4)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < rayCount; i++) {
      final angle = (i * 2 * math.pi) / rayCount;
      final isLong = i % 2 == 0;

      final inner = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      final outer = Offset(
        center.dx + outerRadius * math.cos(angle),
        center.dy + outerRadius * math.sin(angle),
      );

      canvas.drawLine(inner, outer, isLong ? paint : shortPaint);
    }
  }

  @override
  bool shouldRepaint(_SunRaysPainter old) =>
      old.opacity != opacity || old.isDark != isDark;
}
