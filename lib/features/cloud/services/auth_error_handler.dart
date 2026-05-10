import 'dart:async';

/// Authentication hata tipleri
enum AuthErrorType {
  networkError,
  userCancelled,
  invalidCredentials,
  tokenExpired,
  quotaExceeded,
  permissionDenied,
  unknown,
}

/// Authentication hatası
class AuthError implements Exception {
  final AuthErrorType type;
  final String message;
  final String? details;

  const AuthError({
    required this.type,
    required this.message,
    this.details,
  });

  @override
  String toString() => 'AuthError: $message${details != null ? ' ($details)' : ''}';
}

/// Authentication hata sonucu
class AuthErrorResult {
  final AuthErrorType type;
  final String technicalMessage;
  final String userMessage;

  const AuthErrorResult({
    required this.type,
    required this.technicalMessage,
    required this.userMessage,
  });

  factory AuthErrorResult.fromException(Exception exception) {
    if (exception is AuthError) {
      return AuthErrorResult(
        type: exception.type,
        technicalMessage: exception.message,
        userMessage: AuthErrorHandler.getUserFriendlyMessage(exception),
      );
    }

    // Genel exception handling
    final message = exception.toString();
    AuthErrorType type = AuthErrorType.unknown;
    
    if (message.contains('network') || message.contains('connection')) {
      type = AuthErrorType.networkError;
    } else if (message.contains('cancelled') || message.contains('user')) {
      type = AuthErrorType.userCancelled;
    } else if (message.contains('credential') || message.contains('invalid')) {
      type = AuthErrorType.invalidCredentials;
    } else if (message.contains('token') || message.contains('expired')) {
      type = AuthErrorType.tokenExpired;
    } else if (message.contains('quota') || message.contains('limit')) {
      type = AuthErrorType.quotaExceeded;
    } else if (message.contains('permission') || message.contains('denied')) {
      type = AuthErrorType.permissionDenied;
    }

    return AuthErrorResult(
      type: type,
      technicalMessage: message,
      userMessage: AuthErrorHandler._getDefaultUserMessage(type),
    );
  }
}

/// Authentication hata yöneticisi
class AuthErrorHandler {
  static const int _maxRetries = 3;
  static const Duration _baseDelay = Duration(seconds: 1);

  /// Retry mekanizması ile işlem yap
  static Future<T> withRetry<T>(Future<T> Function() operation) async {
    int attempts = 0;
    
    while (attempts < _maxRetries) {
      try {
        return await operation();
      } catch (e) {
        attempts++;
        
        if (attempts >= _maxRetries) {
          // Son deneme de başarısız, hatayı fırlat
          if (e is AuthError) {
            rethrow;
          } else {
            throw AuthError(
              type: AuthErrorType.unknown,
              message: 'Operation failed after $_maxRetries attempts',
              details: e.toString(),
            );
          }
        }

        // Retry yapılabilir hata mı kontrol et
        if (!_isRetryableError(e)) {
          rethrow;
        }

        // Exponential backoff ile bekle
        final delay = Duration(
          milliseconds: _baseDelay.inMilliseconds * (1 << (attempts - 1)),
        );
        await Future.delayed(delay);
      }
    }

    throw AuthError(
      type: AuthErrorType.unknown,
      message: 'Unexpected error in retry logic',
    );
  }

  /// Hatanın retry yapılabilir olup olmadığını kontrol et
  static bool _isRetryableError(dynamic error) {
    if (error is AuthError) {
      switch (error.type) {
        case AuthErrorType.networkError:
        case AuthErrorType.tokenExpired:
        case AuthErrorType.unknown:
          return true;
        case AuthErrorType.userCancelled:
        case AuthErrorType.invalidCredentials:
        case AuthErrorType.quotaExceeded:
        case AuthErrorType.permissionDenied:
          return false;
      }
    }

    // Genel exception'lar için network hatalarını retry yap
    final message = error.toString().toLowerCase();
    return message.contains('network') || 
           message.contains('connection') || 
           message.contains('timeout');
  }

  /// Kullanıcı dostu hata mesajı al
  static String getUserFriendlyMessage(AuthError error) {
    switch (error.type) {
      case AuthErrorType.networkError:
        return 'İnternet bağlantınızı kontrol edin ve tekrar deneyin';
      case AuthErrorType.userCancelled:
        return 'Giriş işlemi iptal edildi';
      case AuthErrorType.invalidCredentials:
        return 'Geçersiz kimlik bilgileri. Lütfen tekrar deneyin';
      case AuthErrorType.tokenExpired:
        return 'Oturum süresi doldu. Lütfen tekrar giriş yapın';
      case AuthErrorType.quotaExceeded:
        return 'Google Drive kotanız doldu. Lütfen depolama alanı açın';
      case AuthErrorType.permissionDenied:
        return 'Google Drive erişim izni reddedildi';
      case AuthErrorType.unknown:
        return 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin';
    }
  }

  /// Default kullanıcı mesajı al
  static String _getDefaultUserMessage(AuthErrorType type) {
    switch (type) {
      case AuthErrorType.networkError:
        return 'İnternet bağlantısı hatası';
      case AuthErrorType.userCancelled:
        return 'İşlem iptal edildi';
      case AuthErrorType.invalidCredentials:
        return 'Geçersiz kimlik bilgileri';
      case AuthErrorType.tokenExpired:
        return 'Oturum süresi doldu';
      case AuthErrorType.quotaExceeded:
        return 'Depolama kotası doldu';
      case AuthErrorType.permissionDenied:
        return 'Erişim izni reddedildi';
      case AuthErrorType.unknown:
        return 'Bilinmeyen hata';
    }
  }

  /// Hata tipini string'den parse et
  static AuthErrorType parseErrorType(String errorMessage) {
    final message = errorMessage.toLowerCase();
    
    if (message.contains('network') || message.contains('connection')) {
      return AuthErrorType.networkError;
    } else if (message.contains('cancel') || message.contains('user')) {
      return AuthErrorType.userCancelled;
    } else if (message.contains('credential') || message.contains('invalid')) {
      return AuthErrorType.invalidCredentials;
    } else if (message.contains('token') || message.contains('expired')) {
      return AuthErrorType.tokenExpired;
    } else if (message.contains('quota') || message.contains('limit')) {
      return AuthErrorType.quotaExceeded;
    } else if (message.contains('permission') || message.contains('denied')) {
      return AuthErrorType.permissionDenied;
    }
    
    return AuthErrorType.unknown;
  }

  /// Hata logla (debug için)
  static void logError(AuthError error, {StackTrace? stackTrace}) {
    print('AuthError [${error.type}]: ${error.message}');
    if (error.details != null) {
      print('Details: ${error.details}');
    }
    if (stackTrace != null) {
      print('StackTrace: $stackTrace');
    }
  }
}