import 'dart:async';

class DebounceTimer {
  Timer? _timer;
  final Duration _delay;

  DebounceTimer({Duration delay = const Duration(seconds: 5)}) : _delay = delay;

  /// Schedule callback with debounce. If [delay] is provided, it overrides the default delay.
  void schedule(void Function() callback, {Duration? delay}) {
    _timer?.cancel();
    _timer = Timer(delay ?? _delay, callback);
  }

  /// Cancel timer
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Check if timer is active
  bool get isActive => _timer?.isActive ?? false;

  /// Dispose timer
  void dispose() {
    cancel();
  }
}
