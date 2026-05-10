import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'authentication_guard.dart';
import 'cloud_storage_manager.dart';
import 'data_restoration_service.dart';
import 'data_sync_engine.dart';

/// Error recovery ve logging manager
class ErrorRecoveryManager {
  final AuthenticationGuard _authGuard;
  final CloudStorageManager _cloudStorage;
  final DataRestorationService _restorationService;
  
  final StreamController<ErrorRecoveryEvent> _eventController = 
      StreamController<ErrorRecoveryEvent>.broadcast();
  
  final List<ErrorLog> _errorLogs = [];
  static const int _maxLogEntries = 100;

  ErrorRecoveryManager(
    this._authGuard,
    this._cloudStorage,
    this._restorationService,
  );

  /// Error recovery events stream
  Stream<ErrorRecoveryEvent> get eventStream => _eventController.stream;

  /// Error logs getter
  List<ErrorLog> get errorLogs => List.unmodifiable(_errorLogs);

  /// Google Drive quota exceeded handling
  Future<RecoveryResult> handleQuotaExceeded() async {
    _logError(
      ErrorType.quotaExceeded,
      'Google Drive depolama alanı doldu',
      'Kullanıcının Google Drive kotası aşıldı',
    );

    _eventController.add(ErrorRecoveryEvent(
      type: ErrorRecoveryEventType.quotaExceeded,
      message: 'Google Drive depolama alanınız doldu. Lütfen alan açın veya Google One\'a yükseltin.',
      severity: ErrorSeverity.critical,
      actionRequired: true,
      suggestedActions: [
        'Google Drive\'dan gereksiz dosyaları silin',
        'Google One\'a yükseltin',
        'Eski yedekleri temizleyin',
      ],
    ));

    return RecoveryResult(
      success: false,
      error: 'Depolama alanı yetersiz',
      requiresUserAction: true,
      suggestedActions: [
        'Google Drive\'dan yer açın',
        'Google One\'a yükseltin',
      ],
    );
  }

  /// Authentication expiry ve automatic token refresh
  Future<RecoveryResult> handleAuthenticationExpiry() async {
    _logError(
      ErrorType.authenticationExpired,
      'Kimlik doğrulama süresi doldu',
      'Google OAuth token\'ı geçersiz hale geldi',
    );

    try {
      // Otomatik token yenileme dene
      final refreshSuccess = await _authGuard.refreshToken();
      
      if (refreshSuccess) {
        _eventController.add(ErrorRecoveryEvent(
          type: ErrorRecoveryEventType.authenticationRecovered,
          message: 'Kimlik doğrulama otomatik olarak yenilendi',
          severity: ErrorSeverity.info,
          actionRequired: false,
        ));

        return RecoveryResult(
          success: true,
          message: 'Kimlik doğrulama başarıyla yenilendi',
        );
      } else {
        // Otomatik yenileme başarısız, kullanıcı müdahalesi gerekli
        _eventController.add(ErrorRecoveryEvent(
          type: ErrorRecoveryEventType.authenticationFailed,
          message: 'Kimlik doğrulama yenilenemedi. Lütfen tekrar giriş yapın.',
          severity: ErrorSeverity.high,
          actionRequired: true,
          suggestedActions: [
            'Uygulamadan çıkış yapın',
            'Tekrar Google ile giriş yapın',
            'İnternet bağlantınızı kontrol edin',
          ],
        ));

        return RecoveryResult(
          success: false,
          error: 'Kimlik doğrulama yenilenemedi',
          requiresUserAction: true,
          suggestedActions: [
            'Tekrar giriş yapın',
            'İnternet bağlantınızı kontrol edin',
          ],
        );
      }
    } catch (e) {
      _logError(
        ErrorType.authenticationExpired,
        'Token yenileme hatası: ${e.toString()}',
        'AuthenticationGuard.refreshToken() failed',
      );

      return RecoveryResult(
        success: false,
        error: 'Kimlik doğrulama hatası: ${e.toString()}',
        requiresUserAction: true,
      );
    }
  }

  /// Network error handling with Turkish messages
  Future<RecoveryResult> handleNetworkError(String originalError) async {
    final turkishMessage = _translateNetworkError(originalError);
    
    _logError(
      ErrorType.networkError,
      turkishMessage,
      'Network error: $originalError',
    );

    // Bağlantı durumunu kontrol et
    final isConnected = await _checkNetworkConnectivity();
    
    if (!isConnected) {
      _eventController.add(ErrorRecoveryEvent(
        type: ErrorRecoveryEventType.networkDisconnected,
        message: 'İnternet bağlantısı yok. Çevrimdışı modda çalışıyorsunuz.',
        severity: ErrorSeverity.medium,
        actionRequired: false,
        suggestedActions: [
          'İnternet bağlantınızı kontrol edin',
          'Wi-Fi veya mobil veriyi açın',
          'Bağlantı sağlandığında otomatik senkronizasyon başlayacak',
        ],
      ));

      return RecoveryResult(
        success: false,
        error: 'İnternet bağlantısı yok',
        requiresUserAction: false, // Otomatik retry yapılacak
      );
    }

    // Bağlantı var ama hata alınıyor, retry stratejisi
    _eventController.add(ErrorRecoveryEvent(
      type: ErrorRecoveryEventType.networkError,
      message: turkishMessage,
      severity: ErrorSeverity.medium,
      actionRequired: false,
      suggestedActions: [
        'Bağlantı otomatik olarak yeniden denenecek',
        'İnternet hızınızı kontrol edin',
        'VPN kullanıyorsanız kapatmayı deneyin',
      ],
    ));

    return RecoveryResult(
      success: false,
      error: turkishMessage,
      requiresUserAction: false,
      retryAfter: const Duration(seconds: 30),
    );
  }

  /// Generic error handling
  Future<RecoveryResult> handleGenericError(String error, String? context) async {
    _logError(
      ErrorType.generic,
      error,
      context ?? 'Generic error occurred',
    );

    _eventController.add(ErrorRecoveryEvent(
      type: ErrorRecoveryEventType.genericError,
      message: 'Bir hata oluştu: $error',
      severity: ErrorSeverity.medium,
      actionRequired: false,
      suggestedActions: [
        'İşlem otomatik olarak yeniden denenecek',
        'Sorun devam ederse uygulamayı yeniden başlatın',
      ],
    ));

    return RecoveryResult(
      success: false,
      error: error,
      requiresUserAction: false,
      retryAfter: const Duration(seconds: 10),
    );
  }

  /// Emergency recovery - complete data restoration
  Future<RecoveryResult> performEmergencyRecovery() async {
    _logError(
      ErrorType.emergencyRecovery,
      'Acil durum geri yükleme başlatıldı',
      'User initiated emergency recovery',
    );

    _eventController.add(ErrorRecoveryEvent(
      type: ErrorRecoveryEventType.emergencyRecoveryStarted,
      message: 'Acil durum geri yükleme başlatılıyor...',
      severity: ErrorSeverity.info,
      actionRequired: false,
    ));

    try {
      // Tüm yerel verileri temizle
      await _clearAllLocalData();
      
      // Cloud'dan veri geri yükleme
      final restorationResult = await _restorationService.performAutoRestore();
      
      if (restorationResult.success) {
        _eventController.add(ErrorRecoveryEvent(
          type: ErrorRecoveryEventType.emergencyRecoveryCompleted,
          message: 'Acil durum geri yükleme tamamlandı. ${restorationResult.restoredItems.length} öğe geri yüklendi.',
          severity: ErrorSeverity.info,
          actionRequired: false,
        ));

        return RecoveryResult(
          success: true,
          message: 'Acil durum geri yükleme başarılı',
          restoredItemCount: restorationResult.restoredItems.length,
        );
      } else {
        _eventController.add(ErrorRecoveryEvent(
          type: ErrorRecoveryEventType.emergencyRecoveryFailed,
          message: 'Acil durum geri yükleme başarısız: ${restorationResult.error}',
          severity: ErrorSeverity.critical,
          actionRequired: true,
          suggestedActions: [
            'İnternet bağlantınızı kontrol edin',
            'Google hesabınızla giriş yaptığınızdan emin olun',
            'Daha sonra tekrar deneyin',
          ],
        ));

        return RecoveryResult(
          success: false,
          error: restorationResult.error ?? 'Geri yükleme başarısız',
          requiresUserAction: true,
        );
      }
    } catch (e) {
      _logError(
        ErrorType.emergencyRecovery,
        'Acil durum geri yükleme hatası: ${e.toString()}',
        'Emergency recovery failed with exception',
      );

      _eventController.add(ErrorRecoveryEvent(
        type: ErrorRecoveryEventType.emergencyRecoveryFailed,
        message: 'Acil durum geri yükleme hatası: ${e.toString()}',
        severity: ErrorSeverity.critical,
        actionRequired: true,
      ));

      return RecoveryResult(
        success: false,
        error: 'Acil durum geri yükleme hatası: ${e.toString()}',
        requiresUserAction: true,
      );
    }
  }

  /// Clear all local data
  Future<void> _clearAllLocalData() async {
    // Bu method gerçek implementasyonda tüm yerel verileri temizler
    // Şimdilik mock implementation
    await Future.delayed(const Duration(milliseconds: 500));
  }

  /// Check network connectivity
  Future<bool> _checkNetworkConnectivity() async {
    try {
      // Basit bir Google ping testi
      final result = await _cloudStorage.testConnection();
      return result;
    } catch (e) {
      return false;
    }
  }

  /// Translate network errors to Turkish
  String _translateNetworkError(String error) {
    final lowerError = error.toLowerCase();
    
    if (lowerError.contains('timeout')) {
      return 'Bağlantı zaman aşımına uğradı';
    } else if (lowerError.contains('no internet') || lowerError.contains('network')) {
      return 'İnternet bağlantısı yok';
    } else if (lowerError.contains('dns')) {
      return 'DNS çözümleme hatası';
    } else if (lowerError.contains('ssl') || lowerError.contains('certificate')) {
      return 'Güvenlik sertifikası hatası';
    } else if (lowerError.contains('403') || lowerError.contains('forbidden')) {
      return 'Erişim reddedildi';
    } else if (lowerError.contains('404') || lowerError.contains('not found')) {
      return 'Kaynak bulunamadı';
    } else if (lowerError.contains('500') || lowerError.contains('server')) {
      return 'Sunucu hatası';
    } else {
      return 'Ağ bağlantı hatası';
    }
  }

  /// Log error with details
  void _logError(ErrorType type, String message, String details) {
    final errorLog = ErrorLog(
      timestamp: DateTime.now(),
      type: type,
      message: message,
      details: details,
      userId: _authGuard.currentUserId,
    );

    _errorLogs.add(errorLog);
    
    // Keep only last N entries
    if (_errorLogs.length > _maxLogEntries) {
      _errorLogs.removeAt(0);
    }

    // Log to developer console for debugging
    developer.log(
      message,
      name: 'ErrorRecoveryManager',
      error: details,
      time: errorLog.timestamp,
    );
  }

  /// Get error statistics
  ErrorStatistics getErrorStatistics() {
    final now = DateTime.now();
    final last24Hours = now.subtract(const Duration(hours: 24));
    final lastWeek = now.subtract(const Duration(days: 7));

    final recent24h = _errorLogs.where((log) => log.timestamp.isAfter(last24Hours)).length;
    final recentWeek = _errorLogs.where((log) => log.timestamp.isAfter(lastWeek)).length;

    final typeCount = <ErrorType, int>{};
    for (final log in _errorLogs) {
      typeCount[log.type] = (typeCount[log.type] ?? 0) + 1;
    }

    return ErrorStatistics(
      totalErrors: _errorLogs.length,
      errorsLast24Hours: recent24h,
      errorsLastWeek: recentWeek,
      errorsByType: typeCount,
      mostCommonError: typeCount.entries.isEmpty 
          ? null 
          : typeCount.entries.reduce((a, b) => a.value > b.value ? a : b).key,
    );
  }

  /// Clear error logs
  void clearErrorLogs() {
    _errorLogs.clear();
    _eventController.add(ErrorRecoveryEvent(
      type: ErrorRecoveryEventType.logsCleared,
      message: 'Hata günlükleri temizlendi',
      severity: ErrorSeverity.info,
      actionRequired: false,
    ));
  }

  /// Dispose
  void dispose() {
    _eventController.close();
  }
}

/// Error types
enum ErrorType {
  quotaExceeded,
  authenticationExpired,
  networkError,
  generic,
  emergencyRecovery,
}

/// Error severity levels
enum ErrorSeverity {
  info,
  medium,
  high,
  critical,
}

/// Error recovery event types
enum ErrorRecoveryEventType {
  quotaExceeded,
  authenticationRecovered,
  authenticationFailed,
  networkDisconnected,
  networkError,
  genericError,
  emergencyRecoveryStarted,
  emergencyRecoveryCompleted,
  emergencyRecoveryFailed,
  logsCleared,
}

/// Error recovery event
class ErrorRecoveryEvent {
  final ErrorRecoveryEventType type;
  final String message;
  final ErrorSeverity severity;
  final bool actionRequired;
  final List<String>? suggestedActions;
  final DateTime timestamp;

  ErrorRecoveryEvent({
    required this.type,
    required this.message,
    required this.severity,
    required this.actionRequired,
    this.suggestedActions,
  }) : timestamp = DateTime.now();
}

/// Recovery result
class RecoveryResult {
  final bool success;
  final String? message;
  final String? error;
  final bool requiresUserAction;
  final Duration? retryAfter;
  final List<String>? suggestedActions;
  final int? restoredItemCount;

  const RecoveryResult({
    required this.success,
    this.message,
    this.error,
    this.requiresUserAction = false,
    this.retryAfter,
    this.suggestedActions,
    this.restoredItemCount,
  });
}

/// Error log entry
class ErrorLog {
  final DateTime timestamp;
  final ErrorType type;
  final String message;
  final String details;
  final String? userId;

  const ErrorLog({
    required this.timestamp,
    required this.type,
    required this.message,
    required this.details,
    this.userId,
  });
}

/// Error statistics
class ErrorStatistics {
  final int totalErrors;
  final int errorsLast24Hours;
  final int errorsLastWeek;
  final Map<ErrorType, int> errorsByType;
  final ErrorType? mostCommonError;

  const ErrorStatistics({
    required this.totalErrors,
    required this.errorsLast24Hours,
    required this.errorsLastWeek,
    required this.errorsByType,
    this.mostCommonError,
  });
}

/// Error Recovery Manager Provider
final errorRecoveryManagerProvider = Provider<ErrorRecoveryManager>((ref) {
  final authGuard = ref.watch(authenticationGuardProvider);
  final cloudStorage = ref.watch(cloudStorageManagerProvider);
  final restorationService = ref.watch(dataRestorationServiceProvider);
  
  final manager = ErrorRecoveryManager(authGuard, cloudStorage, restorationService);
  ref.onDispose(() => manager.dispose());
  
  return manager;
});

/// Error Recovery Events Provider
final errorRecoveryEventsProvider = StreamProvider<ErrorRecoveryEvent>((ref) {
  final manager = ref.watch(errorRecoveryManagerProvider);
  return manager.eventStream;
});

/// Error Statistics Provider
final errorStatisticsProvider = Provider<ErrorStatistics>((ref) {
  final manager = ref.watch(errorRecoveryManagerProvider);
  return manager.getErrorStatistics();
});