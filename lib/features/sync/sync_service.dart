import 'dart:async';
import 'package:sunshine_life_hub/features/sync/google_drive_service.dart';
import 'package:sunshine_life_hub/features/sync/local_sync_storage_service.dart';
import 'package:sunshine_life_hub/features/sync/models/sync_status_model.dart';
import 'package:sunshine_life_hub/features/sync/models/sync_queue_item.dart';
import 'dart:math' as math;

/// Sync Service
/// 
/// Coordinates sync operations between local and Google Drive
class SyncService {
  final GoogleDriveService _driveService;
  final LocalSyncStorageService _localSyncStorage;
  final _syncStatusController = StreamController<SyncStatusModel>.broadcast();
  final List<SyncQueueItem> _syncQueue = [];
  bool _isSyncing = false;
  
  SyncService(this._driveService, this._localSyncStorage);
  
  Stream<SyncStatusModel> get syncStatusStream => _syncStatusController.stream;
  
  /// Queue item for sync
  Future<void> queueForSync(String dataType, String dataId, SyncOperation operation) async {
    final item = SyncQueueItem(
      id: '${dataType}_$dataId',
      dataType: dataType,
      dataId: dataId,
      queuedAt: DateTime.now(),
      retryCount: 0,
      operation: operation,
    );
    
    _syncQueue.add(item);
    await _localSyncStorage.markAsUnsynced(dataType, dataId);
    await _localSyncStorage.savePendingChangesCount(_syncQueue.length);
    
    // Trigger sync if not already syncing
    if (!_isSyncing) {
      unawaited(fullSync());
    }
  }
  
  /// Sync up (upload local changes)
  Future<void> syncUp() async {
    _emitStatus(SyncStatusType.syncing, 'Uploading changes...');
    
    try {
      for (final item in List.from(_syncQueue)) {
        await _processSyncItem(item);
      }
      
      _emitStatus(SyncStatusType.success, 'Upload complete');
    } catch (e) {
      _emitStatus(SyncStatusType.error, 'Upload failed: $e');
      rethrow;
    }
  }
  
  /// Sync down (download remote changes)
  Future<void> syncDown() async {
    _emitStatus(SyncStatusType.syncing, 'Downloading changes...');
    
    try {
      // Download files from Drive
      final files = await _driveService.listFiles();
      
      // Process each file
      for (final file in files) {
        final content = await _driveService.downloadFile(file.name);
        if (content != null) {
          // TODO: Merge with local data
          // This will be implemented based on specific data types
        }
      }
      
      await _localSyncStorage.saveLastSyncTime(DateTime.now());
      _emitStatus(SyncStatusType.success, 'Download complete');
    } catch (e) {
      _emitStatus(SyncStatusType.error, 'Download failed: $e');
      rethrow;
    }
  }
  
  /// Full sync (upload + download)
  Future<void> fullSync() async {
    if (_isSyncing) return;
    
    _isSyncing = true;
    try {
      await syncUp();
      await syncDown();
      _isSyncing = false;
    } catch (e) {
      _isSyncing = false;
      rethrow;
    }
  }
  
  /// Process sync queue item
  Future<void> _processSyncItem(SyncQueueItem item) async {
    try {
      // TODO: Implement actual data upload based on dataType
      // This is a placeholder
      
      _syncQueue.remove(item);
      await _localSyncStorage.markAsSynced(item.dataType, item.dataId);
      await _localSyncStorage.savePendingChangesCount(_syncQueue.length);
    } catch (e) {
      // Retry logic
      if (item.retryCount < 3) {
        final delay = Duration(seconds: math.pow(2, item.retryCount).toInt());
        await Future.delayed(delay);
        
        final updatedItem = SyncQueueItem(
          id: item.id,
          dataType: item.dataType,
          dataId: item.dataId,
          queuedAt: item.queuedAt,
          retryCount: item.retryCount + 1,
          operation: item.operation,
        );
        
        final index = _syncQueue.indexOf(item);
        if (index != -1) {
          _syncQueue[index] = updatedItem;
        }
        
        await _processSyncItem(updatedItem);
      } else {
        _emitStatus(SyncStatusType.error, 'Failed to sync ${item.dataType}');
      }
    }
  }
  
  /// Emit sync status
  void _emitStatus(SyncStatusType type, String message) {
    _syncStatusController.add(SyncStatusModel(
      type: type,
      message: message,
      timestamp: DateTime.now(),
    ));
  }
  
  void dispose() {
    _syncStatusController.close();
  }
}

void unawaited(Future<void> future) {
  // Intentionally not awaiting
}
