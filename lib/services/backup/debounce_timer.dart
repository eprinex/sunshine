import 'dart:async';

class DebounceTimer {
  Timer? _timer;
  final Duration _delay;

  DebounceTimer({Duration delay = const Duration(seconds: 5)}) : _delay = delay;

  /// Schedule callback with debounce
  void schedule(void Function() callback) {
    _timer?.cancel();
    _timer = Timer(_delay, callback);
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
