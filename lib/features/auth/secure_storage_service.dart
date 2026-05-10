import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:encrypt/encrypt.dart' as encrypt;

/// Secure Storage Service
/// 
/// Handles secure storage of sensitive data like auth tokens
/// Uses flutter_secure_storage for platform-specific secure storage
class SecureStorageService {
  late final FlutterSecureStorage _storage;
  late final encrypt.Key _encryptionKey;
  late final encrypt.IV _iv;
  late final encrypt.Encrypter _encrypter;
  
  SecureStorageService() {
    _storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(
        encryptedSharedPreferences: true,
      ),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock,
      ),
    );
    
    // Initialize encryption
    // In production, use a more secure key derivation
    _encryptionKey = encrypt.Key.fromLength(32);
    _iv = encrypt.IV.fromLength(16);
    _encrypter = encrypt.Encrypter(encrypt.AES(_encryptionKey));
  }
  
  /// Save auth token securely
  Future<void> saveAuthToken(String token) async {
    try {
      final encrypted = _encryptData(token);
      await _storage.write(key: 'auth_token', value: encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to save auth token: $e');
    }
  }
  
  /// Get auth token
  Future<String?> getAuthToken() async {
    try {
      final encrypted = await _storage.read(key: 'auth_token');
      if (encrypted == null) return null;
      return _decryptData(encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to get auth token: $e');
    }
  }
  
  /// Save refresh token
  Future<void> saveRefreshToken(String token) async {
    try {
      final encrypted = _encryptData(token);
      await _storage.write(key: 'refresh_token', value: encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to save refresh token: $e');
    }
  }
  
  /// Get refresh token
  Future<String?> getRefreshToken() async {
    try {
      final encrypted = await _storage.read(key: 'refresh_token');
      if (encrypted == null) return null;
      return _decryptData(encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to get refresh token: $e');
    }
  }
  
  /// Save user ID
  Future<void> saveUserId(String userId) async {
    try {
      await _storage.write(key: 'user_id', value: userId);
    } catch (e) {
      throw SecureStorageException('Failed to save user ID: $e');
    }
  }
  
  /// Get user ID
  Future<String?> getUserId() async {
    try {
      return await _storage.read(key: 'user_id');
    } catch (e) {
      throw SecureStorageException('Failed to get user ID: $e');
    }
  }
  
  /// Save encrypted data
  Future<void> saveEncrypted(String key, String data) async {
    try {
      final encrypted = _encryptData(data);
      await _storage.write(key: key, value: encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to save encrypted data: $e');
    }
  }
  
  /// Get encrypted data
  Future<String?> getEncrypted(String key) async {
    try {
      final encrypted = await _storage.read(key: key);
      if (encrypted == null) return null;
      return _decryptData(encrypted);
    } catch (e) {
      throw SecureStorageException('Failed to get encrypted data: $e');
    }
  }
  
  /// Delete specific key
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (e) {
      throw SecureStorageException('Failed to delete key: $e');
    }
  }
  
  /// Clear all stored data
  Future<void> clearAll() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      throw SecureStorageException('Failed to clear all data: $e');
    }
  }
  
  /// Encrypt data
  String _encryptData(String data) {
    final encrypted = _encrypter.encrypt(data, iv: _iv);
    return encrypted.base64;
  }
  
  /// Decrypt data
  String _decryptData(String encryptedData) {
    final encrypted = encrypt.Encrypted.fromBase64(encryptedData);
    return _encrypter.decrypt(encrypted, iv: _iv);
  }
  
  /// Check if key exists
  Future<bool> containsKey(String key) async {
    try {
      final value = await _storage.read(key: key);
      return value != null;
    } catch (e) {
      return false;
    }
  }
}

/// Secure Storage Exception
class SecureStorageException implements Exception {
  final String message;
  
  SecureStorageException(this.message);
  
  @override
  String toString() => 'SecureStorageException: $message';
}
