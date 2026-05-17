import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';

/// Service to track connectivity status and process offline queue when online
class ConnectivityService {
  final Connectivity _connectivity;
  final OfflineQueueManager _offlineQueue;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isOnline = true;
  bool _isProcessingQueue = false;

  ConnectivityService({
    required OfflineQueueManager offlineQueue,
    Connectivity? connectivity,
  })  : _offlineQueue = offlineQueue,
        _connectivity = connectivity ?? Connectivity();

  /// Get current connectivity status
  bool get isOnline => _isOnline;

  /// Initialize connectivity monitoring
  Future<void> initialize() async {
    // Check initial connectivity
    final result = await _connectivity.checkConnectivity();
    _isOnline = _isConnected(result);

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) {
        _handleConnectivityChange(results);
      },
    );
  }

  /// Handle connectivity changes
  void _handleConnectivityChange(List<ConnectivityResult> results) {
    final wasOnline = _isOnline;
    _isOnline = _isConnected(results);

    // If we just came online, process offline queue
    if (!wasOnline && _isOnline) {
      _processOfflineQueue();
    }
  }

  /// Check if any of the connectivity results indicates connection
  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((result) =>
        result == ConnectivityResult.mobile ||
        result == ConnectivityResult.wifi ||
        result == ConnectivityResult.ethernet);
  }

  /// Process offline queue when coming online
  Future<void> _processOfflineQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    try {
      final queue = await _offlineQueue.getQueue();
      if (queue.isEmpty) {
        _isProcessingQueue = false;
        return;
      }

      // Get backup service instance
      final backupService = await BackupService.getInstance();

      // Process each operation in the queue
      for (final operation in queue) {
        try {
          // Schedule backup for the operation
          await backupService.scheduleBackup(type: BackupType.delta);

          // Remove from queue after successful processing
          await _offlineQueue.dequeue(operation.id);
        } catch (e) {
          // Log error but continue processing other operations
          // In production, use proper logging
          BackupLogger.error('Offline operation failed: ${operation.id}', e);
        }
      }
    } catch (e) {
      // Log error
      BackupLogger.error('Offline queue processing failed', e);
    } finally {
      _isProcessingQueue = false;
    }
  }

  /// Manually trigger offline queue processing (for testing or manual sync)
  Future<void> processOfflineQueueManually() async {
    if (_isOnline) {
      await _processOfflineQueue();
    }
  }

  /// Dispose resources
  void dispose() {
    _connectivitySubscription?.cancel();
  }
}
