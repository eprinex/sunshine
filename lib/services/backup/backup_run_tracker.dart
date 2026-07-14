import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sunshine_life_hub/services/notifications/push_notification_service.dart';

/// Manuel / uzun yedekleme oturumu — arka planda sürerken bildirim + uyarı.
class BackupRunTracker {
  BackupRunTracker._();
  static final instance = BackupRunTracker._();

  static const _progressNotifId = 71001;
  static const _doneNotifId = 71002;

  bool _running = false;
  String? _phase;

  bool get isRunning => _running;
  String? get phase => _phase;

  final _controller = StreamController<bool>.broadcast();
  Stream<bool> get runningStream => _controller.stream;

  Future<void> begin({String label = 'Yedekleniyor…'}) async {
    _running = true;
    _phase = label;
    _controller.add(true);
    try {
      await PushNotificationService.showLocal(
        id: _progressNotifId,
        title: 'Yedekleme arka planda',
        body:
            'İşlem sürüyor. Uygulamayı tamamen kapatırsanız yedekleme durabilir.',
        payload: jsonEncode({'type': 'backup_progress', 'route': '/backup'}),
        dedupeKey: 'backup_progress_active',
        ongoing: true,
        bypassDedupe: true,
      );
    } catch (e) {
      debugPrint('Backup progress notification failed: $e');
    }
  }

  Future<void> updatePhase(String label) async {
    if (!_running) return;
    _phase = label;
    try {
      await PushNotificationService.showLocal(
        id: _progressNotifId,
        title: 'Yedekleme arka planda',
        body: label,
        payload: jsonEncode({'type': 'backup_progress', 'route': '/backup'}),
        dedupeKey: 'backup_progress_$label',
        ongoing: true,
        bypassDedupe: true,
      );
    } catch (_) {}
  }

  Future<void> completeSuccess({
    required int projectCount,
    required int photoCount,
  }) async {
    _running = false;
    _phase = null;
    _controller.add(false);
    try {
      await PushNotificationService.cancelLocal(_progressNotifId);
      await PushNotificationService.showLocal(
        id: _doneNotifId,
        title: 'Yedekleme tamamlandı',
        body:
            '$projectCount proje, $photoCount fotoğraf yedeklendi. Verileriniz güvende.',
        payload: jsonEncode({'type': 'backup_complete', 'route': '/backup'}),
        dedupeKey:
            'backup_complete_${DateTime.now().millisecondsSinceEpoch ~/ 60000}',
        bypassDedupe: true,
      );
    } catch (e) {
      debugPrint('Backup success notification failed: $e');
    }
  }

  Future<void> completeFailure(String message) async {
    _running = false;
    _phase = null;
    _controller.add(false);
    try {
      await PushNotificationService.cancelLocal(_progressNotifId);
      await PushNotificationService.showLocal(
        id: _doneNotifId,
        title: 'Yedekleme başarısız',
        body: message.length > 120 ? '${message.substring(0, 120)}…' : message,
        payload: jsonEncode({'type': 'backup_complete', 'route': '/backup'}),
        dedupeKey:
            'backup_fail_${DateTime.now().millisecondsSinceEpoch ~/ 60000}',
        bypassDedupe: true,
      );
    } catch (_) {}
  }

  Future<void> completeCancelledQuietly() async {
    _running = false;
    _phase = null;
    _controller.add(false);
    try {
      await PushNotificationService.cancelLocal(_progressNotifId);
    } catch (_) {}
  }
}
