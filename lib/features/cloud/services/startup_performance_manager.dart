import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'authentication_guard.dart';
import 'cache_manager.dart';
import 'data_restoration_service.dart';

/// Startup performance optimization manager
class StartupPerformanceManager {
  final AuthenticationGuard _authGuard;
  final CacheManager _cacheManager;
  final DataRestorationService _restorationService;
  
  final StreamController<StartupProgress> _progressController = 
      StreamController<StartupProgress>.broadcast();
  
  bool _isInitialized = false;
  DateTime? _startupStartTime;
  final List<StartupMetric> _metrics = [];

  StartupPerformanceManager(
    this._authGuard,
    this._cacheManager,
    this._restorationService,
  );

  /// Startup progress stream
  Stream<StartupProgress> get progressStream => _progressController.stream;

  /// Check if startup is complete
  bool get isInitialized => _isInitialized;

  /// Get startup metrics
  List<StartupMetric> get metrics => List.unmodifiable(_metrics);

  /// Optimized startup sequence
  Future<StartupResult> performOptimizedStartup() async {
    _startupStartTime = DateTime.now();
    _isInitialized = false;
    _metrics.clear();

    try {
      _updateProgress('Başlatılıyor...', 0.0);
      
      // Phase 1: Critical authentication check (0-20%)
      final authResult = await _performAuthenticationCheck();
      if (!authResult.success) {
        return StartupResult(
          success: false,
          error: authResult.error,
          duration: _getElapsedTime(),
        );
      }
      _updateProgress('Kimlik doğrulama tamamlandı', 0.2);

      // Phase 2: Essential data loading (20-60%)
      final essentialDataResult = await _loadEssentialData();
      if (!essentialDataResult.success) {
        // Continue with degraded functionality
        developer.log('Essential data loading failed: ${essentialDataResult.error}');
      }
      _updateProgress('Temel veriler yüklendi', 0.6);

      // Phase 3: Cache initialization (60-80%)
      await _initializeCache();
      _updateProgress('Önbellek hazırlandı', 0.8);

      // Phase 4: Background services (80-100%)
      _startBackgroundServices();
      _updateProgress('Tamamlandı', 1.0);

      _isInitialized = true;
      final totalDuration = _getElapsedTime();

      // Log performance metrics
      _logPerformanceMetrics(totalDuration);

      return StartupResult(
        success: true,
        duration: totalDuration,
        metrics: _metrics,
      );

    } catch (e) {
      _updateProgress('Başlatma hatası', 0.0);
      return StartupResult(
        success: false,
        error: e.toString(),
        duration: _getElapsedTime(),
      );
    }
  }

  /// Fast authentication check
  Future<AuthCheckResult> _performAuthenticationCheck() async {
    final stopwatch = Stopwatch()..start();
    
    try {
      // Quick token validation without full authentication
      final isAuthenticated = await _authGuard.isAuthenticated();
      
      stopwatch.stop();
      _addMetric('Authentication Check', stopwatch.elapsed);

      if (!isAuthenticated) {
        return AuthCheckResult(
          success: false,
          error: 'Kullanıcı giriş yapmamış',
        );
      }

      return AuthCheckResult(success: true);
    } catch (e) {
      stopwatch.stop();
      _addMetric('Authentication Check (Failed)', stopwatch.elapsed);
      
      return AuthCheckResult(
        success: false,
        error: 'Kimlik doğrulama kontrolü başarısız: ${e.toString()}',
      );
    }
  }

  /// Load only essential data for basic functionality
  Future<DataLoadResult> _loadEssentialData() async {
    final stopwatch = Stopwatch()..start();
    
    try {
      // Load critical data first (user settings, recent projects)
      final futures = <Future>[
        _loadUserSettings(),
        _loadRecentProjects(limit: 5), // Only recent items
        _loadCriticalCache(),
      ];

      // Wait for all critical data with timeout
      await Future.wait(futures).timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          developer.log('Essential data loading timeout');
          return [];
        },
      );

      stopwatch.stop();
      _addMetric('Essential Data Loading', stopwatch.elapsed);

      return DataLoadResult(success: true);
    } catch (e) {
      stopwatch.stop();
      _addMetric('Essential Data Loading (Failed)', stopwatch.elapsed);
      
      return DataLoadResult(
        success: false,
        error: 'Temel veri yükleme hatası: ${e.toString()}',
      );
    }
  }

  /// Load user settings
  Future<void> _loadUserSettings() async {
    // Load minimal user settings required for basic functionality
    await Future.delayed(const Duration(milliseconds: 100)); // Mock
  }

  /// Load recent projects with limit
  Future<void> _loadRecentProjects({int limit = 5}) async {
    // Load only the most recent projects for quick access
    await Future.delayed(const Duration(milliseconds: 200)); // Mock
  }

  /// Load critical cache data
  Future<void> _loadCriticalCache() async {
    try {
      await _cacheManager.preloadCriticalData();
    } catch (e) {
      developer.log('Critical cache loading failed: $e');
    }
  }

  /// Initialize cache system
  Future<void> _initializeCache() async {
    final stopwatch = Stopwatch()..start();
    
    try {
      await _cacheManager.initialize();
      
      stopwatch.stop();
      _addMetric('Cache Initialization', stopwatch.elapsed);
    } catch (e) {
      stopwatch.stop();
      _addMetric('Cache Initialization (Failed)', stopwatch.elapsed);
      developer.log('Cache initialization failed: $e');
    }
  }

  /// Start background services (non-blocking)
  void _startBackgroundServices() {
    final stopwatch = Stopwatch()..start();
    
    // Start services in background without blocking UI
    Future.microtask(() async {
      try {
        // Start sync engine
        await _startSyncEngine();
        
        // Start data restoration check
        await _checkDataRestoration();
        
        // Start periodic tasks
        _startPeriodicTasks();
        
        stopwatch.stop();
        _addMetric('Background Services', stopwatch.elapsed);
      } catch (e) {
        stopwatch.stop();
        _addMetric('Background Services (Failed)', stopwatch.elapsed);
        developer.log('Background services startup failed: $e');
      }
    });
  }

  /// Start sync engine in background
  Future<void> _startSyncEngine() async {
    // Initialize sync engine without blocking
    await Future.delayed(const Duration(milliseconds: 50)); // Mock
  }

  /// Check if data restoration is needed
  Future<void> _checkDataRestoration() async {
    try {
      final needsRestoration = await _restorationService.checkRestorationNeeded();
      if (needsRestoration) {
        // Schedule restoration for later
        _scheduleDataRestoration();
      }
    } catch (e) {
      developer.log('Data restoration check failed: $e');
    }
  }

  /// Schedule data restoration for later
  void _scheduleDataRestoration() {
    // Schedule restoration after UI is ready
    Timer(const Duration(seconds: 2), () async {
      try {
        await _restorationService.performBackgroundRestoration();
      } catch (e) {
        developer.log('Background restoration failed: $e');
      }
    });
  }

  /// Start periodic background tasks
  void _startPeriodicTasks() {
    // Start periodic sync, cleanup, etc.
    Timer.periodic(const Duration(minutes: 5), (timer) {
      _performPeriodicMaintenance();
    });
  }

  /// Perform periodic maintenance tasks
  Future<void> _performPeriodicMaintenance() async {
    try {
      // Cache cleanup
      await _cacheManager.performMaintenance();
      
      // Memory optimization
      _optimizeMemoryUsage();
    } catch (e) {
      developer.log('Periodic maintenance failed: $e');
    }
  }

  /// Optimize memory usage
  void _optimizeMemoryUsage() {
    // Clear unnecessary cached data
    _cacheManager.clearExpiredEntries();
  }

  /// Deferred loading for non-critical data
  Future<void> performDeferredLoading() async {
    if (!_isInitialized) {
      developer.log('Cannot perform deferred loading: startup not complete');
      return;
    }

    final stopwatch = Stopwatch()..start();
    
    try {
      // Load non-critical data in background
      await Future.wait([
        _loadAllProjects(),
        _loadHistoricalData(),
        _preloadImages(),
      ]);

      stopwatch.stop();
      _addMetric('Deferred Loading', stopwatch.elapsed);
    } catch (e) {
      stopwatch.stop();
      _addMetric('Deferred Loading (Failed)', stopwatch.elapsed);
      developer.log('Deferred loading failed: $e');
    }
  }

  /// Load all projects (deferred)
  Future<void> _loadAllProjects() async {
    await Future.delayed(const Duration(milliseconds: 500)); // Mock
  }

  /// Load historical data (deferred)
  Future<void> _loadHistoricalData() async {
    await Future.delayed(const Duration(milliseconds: 300)); // Mock
  }

  /// Preload images (deferred)
  Future<void> _preloadImages() async {
    await Future.delayed(const Duration(milliseconds: 200)); // Mock
  }

  /// Update startup progress
  void _updateProgress(String message, double progress) {
    _progressController.add(StartupProgress(
      message: message,
      progress: progress,
      timestamp: DateTime.now(),
    ));
  }

  /// Add performance metric
  void _addMetric(String name, Duration duration) {
    _metrics.add(StartupMetric(
      name: name,
      duration: duration,
      timestamp: DateTime.now(),
    ));
  }

  /// Get elapsed time since startup began
  Duration _getElapsedTime() {
    if (_startupStartTime == null) return Duration.zero;
    return DateTime.now().difference(_startupStartTime!);
  }

  /// Log performance metrics
  void _logPerformanceMetrics(Duration totalDuration) {
    developer.log('=== STARTUP PERFORMANCE METRICS ===');
    developer.log('Total startup time: ${totalDuration.inMilliseconds}ms');
    
    for (final metric in _metrics) {
      developer.log('${metric.name}: ${metric.duration.inMilliseconds}ms');
    }
    
    // Check if startup meets performance targets
    if (totalDuration.inSeconds <= 5) {
      developer.log('✅ Startup performance target met (≤5s)');
    } else {
      developer.log('⚠️ Startup performance target missed (${totalDuration.inSeconds}s > 5s)');
    }
  }

  /// Get startup performance summary
  StartupPerformanceSummary getPerformanceSummary() {
    final totalDuration = _metrics.fold<Duration>(
      Duration.zero,
      (sum, metric) => sum + metric.duration,
    );

    final slowestMetric = _metrics.isEmpty 
        ? null 
        : _metrics.reduce((a, b) => a.duration > b.duration ? a : b);

    return StartupPerformanceSummary(
      totalDuration: totalDuration,
      metricsCount: _metrics.length,
      slowestOperation: slowestMetric?.name,
      slowestDuration: slowestMetric?.duration,
      targetMet: totalDuration.inSeconds <= 5,
    );
  }

  /// Dispose
  void dispose() {
    _progressController.close();
  }
}

/// Startup progress
class StartupProgress {
  final String message;
  final double progress;
  final DateTime timestamp;

  const StartupProgress({
    required this.message,
    required this.progress,
    required this.timestamp,
  });
}

/// Startup metric
class StartupMetric {
  final String name;
  final Duration duration;
  final DateTime timestamp;

  const StartupMetric({
    required this.name,
    required this.duration,
    required this.timestamp,
  });
}

/// Startup result
class StartupResult {
  final bool success;
  final String? error;
  final Duration duration;
  final List<StartupMetric>? metrics;

  const StartupResult({
    required this.success,
    this.error,
    required this.duration,
    this.metrics,
  });
}

/// Auth check result
class AuthCheckResult {
  final bool success;
  final String? error;

  const AuthCheckResult({
    required this.success,
    this.error,
  });
}

/// Data load result
class DataLoadResult {
  final bool success;
  final String? error;

  const DataLoadResult({
    required this.success,
    this.error,
  });
}

/// Startup performance summary
class StartupPerformanceSummary {
  final Duration totalDuration;
  final int metricsCount;
  final String? slowestOperation;
  final Duration? slowestDuration;
  final bool targetMet;

  const StartupPerformanceSummary({
    required this.totalDuration,
    required this.metricsCount,
    this.slowestOperation,
    this.slowestDuration,
    required this.targetMet,
  });
}

/// Startup Performance Manager Provider
final startupPerformanceManagerProvider = Provider<StartupPerformanceManager>((ref) {
  final authGuard = ref.watch(authenticationGuardProvider);
  final cacheManager = ref.watch(cacheManagerProvider);
  final restorationService = ref.watch(dataRestorationServiceProvider);
  
  final manager = StartupPerformanceManager(authGuard, cacheManager, restorationService);
  ref.onDispose(() => manager.dispose());
  
  return manager;
});

/// Startup Progress Provider
final startupProgressProvider = StreamProvider<StartupProgress>((ref) {
  final manager = ref.watch(startupPerformanceManagerProvider);
  return manager.progressStream;
});

/// Startup Performance Summary Provider
final startupPerformanceSummaryProvider = Provider<StartupPerformanceSummary>((ref) {
  final manager = ref.watch(startupPerformanceManagerProvider);
  return manager.getPerformanceSummary();
});