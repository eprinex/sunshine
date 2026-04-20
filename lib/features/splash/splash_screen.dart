import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/auth/auth_controller.dart';
import 'package:sunshine_life_hub/core/config/app_flags.dart';
import 'package:sunshine_life_hub/core/config/api_config.dart';
import 'package:http/http.dart' as http;

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;
  late final Animation<double> _scale;
  late final Animation<double> _sunGlow;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _fadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6, curve: Curves.easeIn)),
    );

    _scale = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6, curve: Curves.easeOut)),
    );

    _sunGlow = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.3, 1.0, curve: Curves.easeInOut)),
    );

    unawaited(_controller.forward());
    Future.delayed(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;
      final auth = ref.read(authControllerProvider);

      if (AppFlags.authRequired) {
        // Backend health check
        bool backendOk = false;
        try {
          final uri = Uri.parse('${ApiConfig.baseUrl}/health');
          final resp = await http.get(uri).timeout(const Duration(seconds: 3));
          backendOk = resp.statusCode == 200;
        } catch (_) {
          backendOk = false;
        }

        if (!backendOk) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backend ulaşılamıyor. Lütfen ağı ve sunucuyu kontrol edin.')),
          );
          context.go('/auth');
          return;
        }

        if (auth.isAuthenticated) {
          context.go('/');
        } else {
          context.go('/auth');
        }
      } else {
        // Backend/auth disabled: always go to home
        context.go('/');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark 
          ? const Color(0xFF0A0E27) 
          : const Color(0xFFE3F2FD),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Center(
            child: FadeTransition(
              opacity: _fadeIn,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Güneş ikonu
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Colors.amber.shade200,
                            Colors.amber.shade400,
                            Colors.amber.shade600,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.amber.withOpacity(_sunGlow.value * 0.6),
                            blurRadius: 60 * _sunGlow.value,
                            spreadRadius: 20 * _sunGlow.value,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.wb_sunny,
                        size: 60,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Uygulama adı
                    Text(
                      'SUNSHINE',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 3,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : const Color(0xFF1565C0),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'LIFE HUB',
                      style: TextStyle(
                        fontSize: 16,
                        letterSpacing: 2,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : const Color(0xFF42A5F5),
                      ),
                    ),
                    const SizedBox(height: 48),
                    // Yükleniyor göstergesi
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).brightness == Brightness.dark
                              ? Colors.amber.shade300
                              : const Color(0xFF1976D2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
