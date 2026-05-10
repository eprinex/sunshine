import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/startup_performance_manager.dart';

/// Optimized splash screen with performance monitoring
class OptimizedSplashScreen extends ConsumerStatefulWidget {
  const OptimizedSplashScreen({super.key});

  @override
  ConsumerState<OptimizedSplashScreen> createState() => _OptimizedSplashScreenState();
}

class _OptimizedSplashScreenState extends ConsumerState<OptimizedSplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  
  bool _startupComplete = false;
  String _currentMessage = 'Başlatılıyor...';
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    ));
    
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ));
    
    _animationController.forward();
    _startOptimizedStartup();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _startOptimizedStartup() async {
    try {
      final startupManager = ref.read(startupPerformanceManagerProvider);
      final result = await startupManager.performOptimizedStartup();
      
      if (result.success) {
        setState(() {
          _startupComplete = true;
          _currentMessage = 'Tamamlandı!';
          _progress = 1.0;
        });
        
        // Wait a bit for user to see completion, then navigate
        await Future.delayed(const Duration(milliseconds: 500));
        
        if (mounted) {
          context.go('/');
        }
      } else {
        setState(() {
          _currentMessage = 'Hata: ${result.error}';
        });
        
        // Show error for a moment, then try to continue
        await Future.delayed(const Duration(seconds: 2));
        
        if (mounted) {
          context.go('/cloud-auth');
        }
      }
    } catch (e) {
      setState(() {
        _currentMessage = 'Başlatma hatası: ${e.toString()}';
      });
      
      await Future.delayed(const Duration(seconds: 2));
      
      if (mounted) {
        context.go('/cloud-auth');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final startupProgressAsync = ref.watch(startupProgressProvider);
    
    // Update progress from stream
    startupProgressAsync.whenData((progress) {
      if (mounted) {
        setState(() {
          _currentMessage = progress.message;
          _progress = progress.progress;
        });
      }
    });

    return Scaffold(
      backgroundColor: isDark 
          ? const Color(0xFF0A0E27) 
          : const Color(0xFFE3F2FD),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 2),
              
              // Animated Logo
              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: Container(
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
                              color: Colors.amber.withValues(alpha: 0.6),
                              blurRadius: 30,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.wb_sunny,
                          size: 60,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 32),
              
              // App Title
              AnimatedBuilder(
                animation: _fadeAnimation,
                builder: (context, child) {
                  return FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      'SUNSHINE LIFE HUB',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: isDark ? Colors.white : const Color(0xFF1565C0),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 16),
              
              // Subtitle
              AnimatedBuilder(
                animation: _fadeAnimation,
                builder: (context, child) {
                  return FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      'Bulut tabanlı veri yönetimi',
                      style: TextStyle(
                        fontSize: 16,
                        color: isDark ? Colors.white70 : const Color(0xFF42A5F5),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  );
                },
              ),
              
              const Spacer(flex: 1),
              
              // Progress Section
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark 
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark 
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.blue.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  children: [
                    // Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _startupComplete ? Colors.green : Colors.blue,
                        ),
                        minHeight: 6,
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Status Message
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!_startupComplete) ...[
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isDark ? Colors.white70 : Colors.blue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ] else ...[
                          Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            _currentMessage,
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark ? Colors.white70 : Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 12),
                    
                    // Progress Percentage
                    Text(
                      '${(_progress * 100).toInt()}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.grey[600],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              
              const Spacer(flex: 1),
              
              // Performance Info (Debug Mode)
              if (const bool.fromEnvironment('dart.vm.product') == false)
                _buildPerformanceInfo(isDark),
              
              const SizedBox(height: 16),
              
              // Footer
              Text(
                'Verileriniz güvenli bir şekilde bulutta saklanır',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white60 : Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPerformanceInfo(bool isDark) {
    final performanceSummary = ref.watch(startupPerformanceSummaryProvider);
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark 
            ? Colors.grey[900]?.withValues(alpha: 0.5)
            : Colors.grey[100]?.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark 
              ? Colors.grey[700]!
              : Colors.grey[300]!,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.speed,
                size: 14,
                color: isDark ? Colors.white60 : Colors.grey[600],
              ),
              const SizedBox(width: 6),
              Text(
                'Performance Debug',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white60 : Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildPerfMetric(
                'Süre',
                '${performanceSummary.totalDuration.inMilliseconds}ms',
                isDark,
              ),
              _buildPerfMetric(
                'İşlemler',
                '${performanceSummary.metricsCount}',
                isDark,
              ),
              _buildPerfMetric(
                'Hedef',
                performanceSummary.targetMet ? '✓' : '✗',
                isDark,
                color: performanceSummary.targetMet ? Colors.green : Colors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPerfMetric(String label, String value, bool isDark, {Color? color}) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: color ?? (isDark ? Colors.white70 : Colors.grey[700]),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: isDark ? Colors.white60 : Colors.grey[600],
          ),
        ),
      ],
    );
  }
}