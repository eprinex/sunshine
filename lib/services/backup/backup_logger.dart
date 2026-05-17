import 'package:flutter/foundation.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';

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
    AppErrorReporter.record(
      source: 'backup_error',
      message: message,
      error: error,
      stackTrace: stackTrace,
      fatal: true,
    );
    // In production, send to Firebase Crashlytics
    // FirebaseCrashlytics.instance.recordError(error, stackTrace, reason: message);
  }

  /// Log warning messages. [report] false = sadece debug (ör. eksik fotoğraf).
  static void warning(String message, {bool report = true}) {
    if (kDebugMode) {
      print('[BACKUP WARNING] $message');
    }
    if (report) {
      AppErrorReporter.record(
        source: 'backup_warning',
        message: message,
        fatal: false,
      );
    }
  }
}
