import 'dart:async';

class DebounceTimer {
  Timer? _timer;
  final Duration _delay;
  DateTime? _burstStartedAt;
  void Function()? _pending;

  static const Duration maxWait = Duration(seconds: 60);

  DebounceTimer({Duration delay = const Duration(seconds: 5)}) : _delay = delay;

  /// Sessizlik süresi [delay]. Aynı seri [maxWait] dolunca bekleyen tur hemen çalışır.
  void schedule(void Function() callback, {Duration? delay}) {
    final wait = delay ?? _delay;
    final now = DateTime.now();
    if (!isActive) {
      _burstStartedAt = now;
    }
    _burstStartedAt ??= now;
    _pending = callback;

    final elapsed = now.difference(_burstStartedAt!);
    if (elapsed >= maxWait) {
      _fireNow();
      return;
    }

    var effective = wait;
    final remaining = maxWait - elapsed;
    if (remaining < effective) effective = remaining;

    _timer?.cancel();
    _timer = Timer(effective, _fireNow);
  }

  /// Bekleyen tur varsa hemen çalıştırır.
  void flush() {
    if (!isActive || _pending == null) return;
    _fireNow();
  }

  void _fireNow() {
    final callback = _pending;
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _burstStartedAt = null;
    callback?.call();
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _burstStartedAt = null;
  }

  bool get isActive => _timer?.isActive ?? false;

  void dispose() {
    cancel();
  }
}
