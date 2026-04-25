import 'package:flutter/foundation.dart';

class AppErrorEntry {
  final DateTime timestamp;
  final String source;
  final String message;
  final String? error;
  final String? stackTrace;
  final bool fatal;

  const AppErrorEntry({
    required this.timestamp,
    required this.source,
    required this.message,
    this.error,
    this.stackTrace,
    this.fatal = false,
  });
}

class AppErrorReporter {
  static const int _maxEntries = 120;
  static final ValueNotifier<List<AppErrorEntry>> entries =
      ValueNotifier<List<AppErrorEntry>>(<AppErrorEntry>[]);

  static void installGlobalHandlers() {
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      record(
        source: 'flutter_error',
        message: details.exceptionAsString(),
        error: details.exception,
        stackTrace: details.stack,
        fatal: true,
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      record(
        source: 'platform_dispatcher',
        message: error.toString(),
        error: error,
        stackTrace: stack,
        fatal: true,
      );
      return true;
    };
  }

  static void record({
    required String source,
    required String message,
    Object? error,
    StackTrace? stackTrace,
    bool fatal = false,
  }) {
    final current = List<AppErrorEntry>.from(entries.value);
    current.add(
      AppErrorEntry(
        timestamp: DateTime.now(),
        source: source,
        message: message,
        error: error?.toString(),
        stackTrace: stackTrace?.toString(),
        fatal: fatal,
      ),
    );
    if (current.length > _maxEntries) {
      current.removeRange(0, current.length - _maxEntries);
    }
    entries.value = current;
  }

  static void clear() {
    entries.value = <AppErrorEntry>[];
  }

  static String buildTextReport() {
    final b = StringBuffer();
    b.writeln('Sunshine Life Hub Error Report');
    b.writeln('Generated: ${DateTime.now().toIso8601String()}');
    b.writeln('Total entries: ${entries.value.length}');
    b.writeln('');
    for (final e in entries.value) {
      b.writeln('[${e.timestamp.toIso8601String()}] ${e.source}');
      b.writeln('message: ${e.message}');
      if (e.error != null && e.error!.isNotEmpty) {
        b.writeln('error: ${e.error}');
      }
      if (e.stackTrace != null && e.stackTrace!.isNotEmpty) {
        b.writeln('stack:');
        b.writeln(e.stackTrace);
      }
      b.writeln('');
    }
    return b.toString();
  }

  static void captureZoneError(Object error, StackTrace stackTrace) {
    record(
      source: 'zoned_guarded',
      message: error.toString(),
      error: error,
      stackTrace: stackTrace,
      fatal: true,
    );
  }
}
