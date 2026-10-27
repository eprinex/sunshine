import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';

/// Bağlantı değişince şahsi yedek kuyruğunu dener.
class ConnectivityService {
  final Connectivity _connectivity;
  final OfflineQueueManager _offlineQueue;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isOnline = true;
  bool _isWifi = false;
  bool _isProcessingQueue = false;

  ConnectivityService({
    required OfflineQueueManager offlineQueue,
    Connectivity? connectivity,
  })  : _offlineQueue = offlineQueue,
        _connectivity = connectivity ?? Connectivity();

  bool get isOnline => _isOnline;

  Future<void> initialize() async {
    final result = await _connectivity.checkConnectivity();
    _isOnline = _isConnected(result);
    _isWifi = _isWifiResult(result);

    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) {
        _handleConnectivityChange(results);
      },
    );

    if (_isOnline && AppBootstrap.firebaseReady) {
      unawaited(_processOfflineQueue());
    }
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    final wasOnline = _isOnline;
    final wasWifi = _isWifi;
    _isOnline = _isConnected(results);
    _isWifi = _isWifiResult(results);

    final cameOnline = !wasOnline && _isOnline;
    final gainedWifi = !wasWifi && _isWifi;
    if ((cameOnline || gainedWifi) && AppBootstrap.firebaseReady) {
      unawaited(_processOfflineQueue());
    }
  }

  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((result) =>
        result == ConnectivityResult.mobile ||
        result == ConnectivityResult.wifi ||
        result == ConnectivityResult.ethernet);
  }

  bool _isWifiResult(List<ConnectivityResult> results) {
    return results.any((result) =>
        result == ConnectivityResult.wifi ||
        result == ConnectivityResult.ethernet);
  }

  Future<void> _processOfflineQueue() async {
    if (_isProcessingQueue || !AppBootstrap.firebaseReady) return;
    _isProcessingQueue = true;

    try {
      final backupService = await BackupService.getInstance();
      final result = await backupService.flushNow();
      if (result.success) {
        await _offlineQueue.clearQueue();
      }
    } catch (e) {
      BackupLogger.error('Offline queue processing failed', e);
    } finally {
      _isProcessingQueue = false;
    }
  }

  Future<void> processOfflineQueueManually() async {
    if (_isOnline) {
      await _processOfflineQueue();
    }
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }
}
