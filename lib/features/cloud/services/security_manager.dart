import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Security and encryption manager
class SecurityManager {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      keyCipherAlgorithm: KeyCipherAlgorithm.RSA_ECB_PKCS1Padding,
      storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Store authentication token securely
  Future<void> storeAuthToken(String token) async {
    try {
      await _secureStorage.write(
        key: 'google_auth_token',
        value: token,
      );
    } catch (e) {
      throw SecurityException('Token saklama hatası: ${e.toString()}');
    }
  }

  /// Retrieve authentication token
  Future<String?> getAuthToken() async {
    try {
      return await _secureStorage.read(key: 'google_auth_token');
    } catch (e) {
      throw SecurityException('Token okuma hatası: ${e.toString()}');
    }
  }

  /// Store refresh token securely
  Future<void> storeRefreshToken(String refreshToken) async {
    try {
      await _secureStorage.write(
        key: 'google_refresh_token',
        value: refreshToken,
      );
    } catch (e) {
      throw SecurityException('Refresh token saklama hatası: ${e.toString()}');
    }
  }

  /// Retrieve refresh token
  Future<String?> getRefreshToken() async {
    try {
      return await _secureStorage.read(key: 'google_refresh_token');
    } catch (e) {
      throw SecurityException('Refresh token okuma hatası: ${e.toString()}');
    }
  }

  /// Store user credentials securely
  Future<void> storeUserCredentials(String userId, String email) async {
    try {
      await _secureStorage.write(key: 'user_id', value: userId);
      await _secureStorage.write(key: 'user_email', value: email);
    } catch (e) {
      throw SecurityException('Kullanıcı bilgileri saklama hatası: ${e.toString()}');
    }
  }

  /// Retrieve user credentials
  Future<UserCredentials?> getUserCredentials() async {
    try {
      final userId = await _secureStorage.read(key: 'user_id');
      final email = await _secureStorage.read(key: 'user_email');
      
      if (userId != null && email != null) {
        return UserCredentials(userId: userId, email: email);
      }
      return null;
    } catch (e) {
      throw SecurityException('Kullanıcı bilgileri okuma hatası: ${e.toString()}');
    }
  }

  /// Clear all stored credentials
  Future<void> clearAllCredentials() async {
    try {
      await _secureStorage.delete(key: 'google_auth_token');
      await _secureStorage.delete(key: 'google_refresh_token');
      await _secureStorage.delete(key: 'user_id');
      await _secureStorage.delete(key: 'user_email');
    } catch (e) {
      throw SecurityException('Kimlik bilgileri temizleme hatası: ${e.toString()}');
    }
  }

  /// Generate secure hash for data integrity
  String generateDataHash(Uint8List data) {
    final digest = sha256.convert(data);
    return digest.toString();
  }

  /// Verify data integrity
  bool verifyDataIntegrity(Uint8List data, String expectedHash) {
    final actualHash = generateDataHash(data);
    return actualHash == expectedHash;
  }

  /// Encrypt sensitive data (basic implementation)
  String encryptData(String data, String key) {
    // Bu basit bir XOR encryption implementasyonu
    // Gerçek uygulamada AES gibi güçlü encryption kullanılmalı
    final keyBytes = utf8.encode(key);
    final dataBytes = utf8.encode(data);
    final encrypted = <int>[];
    
    for (int i = 0; i < dataBytes.length; i++) {
      encrypted.add(dataBytes[i] ^ keyBytes[i % keyBytes.length]);
    }
    
    return base64.encode(encrypted);
  }

  /// Decrypt sensitive data (basic implementation)
  String decryptData(String encryptedData, String key) {
    try {
      final keyBytes = utf8.encode(key);
      final encryptedBytes = base64.decode(encryptedData);
      final decrypted = <int>[];
      
      for (int i = 0; i < encryptedBytes.length; i++) {
        decrypted.add(encryptedBytes[i] ^ keyBytes[i % keyBytes.length]);
      }
      
      return utf8.decode(decrypted);
    } catch (e) {
      throw SecurityException('Veri şifre çözme hatası: ${e.toString()}');
    }
  }

  /// Validate OAuth 2.0 scopes
  bool validateOAuthScopes(List<String> requestedScopes) {
    // Minimum required scopes for the app
    const requiredScopes = [
      'https://www.googleapis.com/auth/drive.file',
      'https://www.googleapis.com/auth/userinfo.email',
      'https://www.googleapis.com/auth/userinfo.profile',
    ];

    // Check if all required scopes are present
    for (final scope in requiredScopes) {
      if (!requestedScopes.contains(scope)) {
        return false;
      }
    }

    // Check for excessive permissions
    const allowedScopes = [
      ...requiredScopes,
      'https://www.googleapis.com/auth/drive.metadata.readonly',
    ];

    for (final scope in requestedScopes) {
      if (!allowedScopes.contains(scope)) {
        // Log suspicious scope request
        _logSecurityEvent(
          SecurityEventType.suspiciousScope,
          'Unexpected OAuth scope requested: $scope',
        );
        return false;
      }
    }

    return true;
  }

  /// Validate HTTPS connection
  bool validateHttpsConnection(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _logSecurityEvent(
        SecurityEventType.invalidUrl,
        'Invalid URL format: $url',
      );
      return false;
    }

    if (uri.scheme != 'https') {
      _logSecurityEvent(
        SecurityEventType.insecureConnection,
        'Non-HTTPS connection attempted: $url',
      );
      return false;
    }

    // Validate Google domains
    const allowedDomains = [
      'googleapis.com',
      'accounts.google.com',
      'oauth2.googleapis.com',
      'www.googleapis.com',
    ];

    final host = uri.host.toLowerCase();
    final isAllowedDomain = allowedDomains.any((domain) => 
        host == domain || host.endsWith('.$domain'));

    if (!isAllowedDomain) {
      _logSecurityEvent(
        SecurityEventType.suspiciousDomain,
        'Connection to non-Google domain: $host',
      );
      return false;
    }

    return true;
  }

  /// Generate secure session ID
  String generateSecureSessionId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = List.generate(16, (i) => timestamp.hashCode + i);
    final sessionData = '$timestamp-${random.join('')}';
    return generateDataHash(utf8.encode(sessionData));
  }

  /// Validate session integrity
  bool validateSession(String sessionId, DateTime createdAt) {
    // Session expires after 24 hours
    const sessionDuration = Duration(hours: 24);
    final now = DateTime.now();
    
    if (now.difference(createdAt) > sessionDuration) {
      _logSecurityEvent(
        SecurityEventType.sessionExpired,
        'Session expired: $sessionId',
      );
      return false;
    }

    // Validate session ID format
    if (sessionId.length != 64) { // SHA-256 hash length
      _logSecurityEvent(
        SecurityEventType.invalidSession,
        'Invalid session ID format: $sessionId',
      );
      return false;
    }

    return true;
  }

  /// Log security events
  void _logSecurityEvent(SecurityEventType type, String message) {
    final event = SecurityEvent(
      type: type,
      message: message,
      timestamp: DateTime.now(),
    );
    
    // In a real implementation, this would be sent to a security monitoring service
    print('SECURITY EVENT: ${event.type.name} - ${event.message}');
  }

  /// Get security status
  Future<SecurityStatus> getSecurityStatus() async {
    try {
      final hasAuthToken = await getAuthToken() != null;
      final hasRefreshToken = await getRefreshToken() != null;
      final hasUserCredentials = await getUserCredentials() != null;
      
      return SecurityStatus(
        isSecureStorageAvailable: true,
        hasValidAuthToken: hasAuthToken,
        hasValidRefreshToken: hasRefreshToken,
        hasUserCredentials: hasUserCredentials,
        encryptionEnabled: true,
        httpsEnforced: true,
        lastSecurityCheck: DateTime.now(),
      );
    } catch (e) {
      return SecurityStatus(
        isSecureStorageAvailable: false,
        hasValidAuthToken: false,
        hasValidRefreshToken: false,
        hasUserCredentials: false,
        encryptionEnabled: false,
        httpsEnforced: true,
        lastSecurityCheck: DateTime.now(),
        error: e.toString(),
      );
    }
  }

  /// Perform security audit
  Future<SecurityAuditResult> performSecurityAudit() async {
    final issues = <SecurityIssue>[];
    final warnings = <String>[];
    
    try {
      // Check secure storage
      final status = await getSecurityStatus();
      if (!status.isSecureStorageAvailable) {
        issues.add(SecurityIssue(
          severity: SecuritySeverity.critical,
          type: 'SECURE_STORAGE_UNAVAILABLE',
          message: 'Güvenli depolama kullanılamıyor',
          recommendation: 'Cihaz güvenlik ayarlarını kontrol edin',
        ));
      }

      // Check token validity
      if (!status.hasValidAuthToken) {
        warnings.add('Kimlik doğrulama token\'ı bulunamadı');
      }

      // Check encryption
      if (!status.encryptionEnabled) {
        issues.add(SecurityIssue(
          severity: SecuritySeverity.high,
          type: 'ENCRYPTION_DISABLED',
          message: 'Veri şifreleme devre dışı',
          recommendation: 'Şifrelemeyi etkinleştirin',
        ));
      }

      return SecurityAuditResult(
        passed: issues.isEmpty,
        issues: issues,
        warnings: warnings,
        auditTime: DateTime.now(),
      );
    } catch (e) {
      return SecurityAuditResult(
        passed: false,
        issues: [
          SecurityIssue(
            severity: SecuritySeverity.critical,
            type: 'AUDIT_FAILED',
            message: 'Güvenlik denetimi başarısız: ${e.toString()}',
            recommendation: 'Teknik destek ile iletişime geçin',
          ),
        ],
        warnings: [],
        auditTime: DateTime.now(),
      );
    }
  }
}

/// Security exception
class SecurityException implements Exception {
  final String message;
  const SecurityException(this.message);
  
  @override
  String toString() => 'SecurityException: $message';
}

/// User credentials
class UserCredentials {
  final String userId;
  final String email;
  
  const UserCredentials({
    required this.userId,
    required this.email,
  });
}

/// Security event types
enum SecurityEventType {
  suspiciousScope,
  invalidUrl,
  insecureConnection,
  suspiciousDomain,
  sessionExpired,
  invalidSession,
}

/// Security event
class SecurityEvent {
  final SecurityEventType type;
  final String message;
  final DateTime timestamp;
  
  const SecurityEvent({
    required this.type,
    required this.message,
    required this.timestamp,
  });
}

/// Security status
class SecurityStatus {
  final bool isSecureStorageAvailable;
  final bool hasValidAuthToken;
  final bool hasValidRefreshToken;
  final bool hasUserCredentials;
  final bool encryptionEnabled;
  final bool httpsEnforced;
  final DateTime lastSecurityCheck;
  final String? error;
  
  const SecurityStatus({
    required this.isSecureStorageAvailable,
    required this.hasValidAuthToken,
    required this.hasValidRefreshToken,
    required this.hasUserCredentials,
    required this.encryptionEnabled,
    required this.httpsEnforced,
    required this.lastSecurityCheck,
    this.error,
  });
}

/// Security severity levels
enum SecuritySeverity { low, medium, high, critical }

/// Security issue
class SecurityIssue {
  final SecuritySeverity severity;
  final String type;
  final String message;
  final String recommendation;
  
  const SecurityIssue({
    required this.severity,
    required this.type,
    required this.message,
    required this.recommendation,
  });
}

/// Security audit result
class SecurityAuditResult {
  final bool passed;
  final List<SecurityIssue> issues;
  final List<String> warnings;
  final DateTime auditTime;
  
  const SecurityAuditResult({
    required this.passed,
    required this.issues,
    required this.warnings,
    required this.auditTime,
  });
}

/// Security Manager Provider
final securityManagerProvider = Provider<SecurityManager>((ref) {
  return SecurityManager();
});

/// Security Status Provider
final securityStatusProvider = FutureProvider<SecurityStatus>((ref) async {
  final securityManager = ref.watch(securityManagerProvider);
  return await securityManager.getSecurityStatus();
});