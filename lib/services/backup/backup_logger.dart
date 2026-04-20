import 'package:flutter/foundation.dart';

/// Logger for backup and restore operations
class BackupLogger {
  /// Log informational messages
  static void info(String message) {
    if (kDebugMode) {
      print('[BACKUP INFO] $message');
    }
    // In production, send to Firebase Crashlytics or other logging service
  }

  /// Log error messages with optional error object and stack trace
  static void error(String message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      print('[BACKUP ERROR] $message');
      if (error != null) print('Error: $error');
      if (stackTrace != null) print('StackTrace: $stackTrace');
    }
    // In production, send to Firebase Crashlytics
    // FirebaseCrashlytics.instance.recordError(error, stackTrace, reason: message);
  }

  /// Log warning messages
  static void warning(String message) {
    if (kDebugMode) {
      print('[BACKUP WARNING] $message');
    }
    // In production, send to Firebase Crashlytics or other logging service
  }
}
