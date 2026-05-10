import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../interfaces/cloud_interfaces.dart';

import 'cloud_storage_manager.dart';
import 'authentication_guard.dart';

/// Gerçek zamanlı veri senkronizasyon motoru
class DataSyncEngine {
  final CloudStorageManager _cloudStorage;
  final AuthenticationGuard _authGuard;
  
  final StreamController<SyncStatus> _syncStatusController = StreamController<SyncStatus>.broadcast();
  final StreamController<SyncProgress> _syncProgressController = StreamController<SyncProgress>.broadcast();
  
  Timer? _syncTimer;
  bool _isSyncing = false;
  final List<SyncItem> _pendingItems = [];
  
  DataSyncEngine(this._cloudStorage, this._authGuard) {
    _startPeriodicSync();
  }

  /// Sync status stream
  Stream<SyncStatus> get syncStatusStream => _syncStatusController.stream;
  
  /// Sync progress stream
  Stream<SyncProgress> get syncProgressStream => _syncProgressController.stream;

  /// Periyodik senkronizasyonu başlat
  void _startPeriodicSync() {
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!_isSyncing && _authGuard.currentUser != null) {
        _performSync();
      }
    });
  }

  /// Veri değişikliğini senkronizasyon kuyruğuna ekle
  Future<void> scheduleSync(SyncItem item) async {
    _pendingItems.add(item);
    
    // Critical data için hemen sync başlat
    if (item.priority == SyncPriority.high) {
      await Future.delayed(const Duration(seconds: 2));
      _performSync();
    }
  }

  /// Manuel senkronizasyon başlat
  Future<SyncResult> performManualSync() async {
    return await _performSync();
  }

  /// Ana senkronizasyon işlemi
  Future<SyncResult> _performSync() async {
    if (_isSyncing) {
      return SyncResult(
        success: false,
        error: 'Sync already in progress',
        syncedItems: [],
        conflicts: [],
      );
    }

    _isSyncing = true;
    _syncStatusController.add(SyncStatus.syncing);
    
    try {
      final startTime = DateTime.now();
      final syncedItems = <SyncItem>[];
      final conflicts = <ConflictData>[];
      
      // Pending items'ları prioritye göre sırala
      _pendingItems.sort((a, b) => _comparePriority(a.priority, b.priority));
      
      final totalItems = _pendingItems.length;
      int processedItems = 0;

      for (final item in List.from(_pendingItems)) {
        try {
          // Progress güncelle
          _syncProgressController.add(SyncProgress(
            current: processedItems,
            total: totalItems,
            currentItem: item.type.toString(),
          ));

          final result = await _syncSingleItem(item);
          
          if (result.success) {
            syncedItems.add(item);
            _pendingItems.remove(item);
          } else if (result.conflict != null) {
            conflicts.add(result.conflict!);
          }
          
          processedItems++;
          
          // 30 saniye timeout kontrolü
          if (DateTime.now().difference(startTime).inSeconds > 30) {
            break;
          }
          
        } catch (e) {
          // Hata durumunda item'ı pending'de bırak
          continue;
        }
      }

      final syncResult = SyncResult(
        success: true,
        syncedItems: syncedItems,
        conflicts: conflicts,
        duration: DateTime.now().difference(startTime),
      );

      _syncStatusController.add(SyncStatus.completed);
      return syncResult;
      
    } catch (e) {
      _syncStatusController.add(SyncStatus.error);
      return SyncResult(
        success: false,
        error: e.toString(),
        syncedItems: [],
        conflicts: [],
      );
    } finally {
      _isSyncing = false;
      _syncProgressController.add(SyncProgress(current: 0, total: 0, currentItem: ''));
    }
  }

  /// Tek bir item'ı senkronize et
  Future<SyncItemResult> _syncSingleItem(SyncItem item) async {
    try {
      switch (item.action) {
        case SyncAction.create:
          return await _createItem(item);
        case SyncAction.update:
          return await _updateItem(item);
        case SyncAction.delete:
          return await _deleteItem(item);
      }
    } catch (e) {
      return SyncItemResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  /// Yeni item oluştur
  Future<SyncItemResult> _createItem(SyncItem item) async {
    final path = _getItemPath(item);
    final data = _serializeItemData(item);
    
    final result = await _cloudStorage.uploadFile(
      path,
      data,
      metadata: {
        'type': item.type.toString(),
        'action': 'create',
        'timestamp': item.timestamp.toIso8601String(),
      },
    );

    return SyncItemResult(
      success: result.success,
      error: result.error,
    );
  }

  /// Item'ı güncelle
  Future<SyncItemResult> _updateItem(SyncItem item) async {
    final path = _getItemPath(item);
    
    // Önce mevcut dosyayı kontrol et
    final existingFile = await _cloudStorage.downloadFile(path);
    
    if (existingFile.success && existingFile.data != null) {
      // Conflict detection
      final existingData = _deserializeItemData(existingFile.data!);
      final existingTimestamp = DateTime.parse(existingData['timestamp'] as String);
      
      if (existingTimestamp.isAfter(item.timestamp)) {
        // Conflict detected - cloud version is newer
        return SyncItemResult(
          success: false,
          conflict: ConflictData(
            id: item.id,
            type: item.type,
            localData: item.data,
            cloudData: existingData,
            localTimestamp: item.timestamp,
            cloudTimestamp: existingTimestamp,
          ),
        );
      }
    }

    // No conflict, proceed with update
    final data = _serializeItemData(item);
    final result = await _cloudStorage.uploadFile(
      path,
      data,
      metadata: {
        'type': item.type.toString(),
        'action': 'update',
        'timestamp': item.timestamp.toIso8601String(),
      },
    );

    return SyncItemResult(
      success: result.success,
      error: result.error,
    );
  }

  /// Item'ı sil
  Future<SyncItemResult> _deleteItem(SyncItem item) async {
    final path = _getItemPath(item);
    final success = await _cloudStorage.deleteFile(path);
    
    return SyncItemResult(
      success: success,
      error: success ? null : 'Failed to delete item',
    );
  }

  /// Item için dosya yolu oluştur
  String _getItemPath(SyncItem item) {
    final userId = _authGuard.currentUserId ?? 'unknown';
    final timestamp = item.timestamp.millisecondsSinceEpoch;
    
    switch (item.type) {
      case DataType.project:
        return 'SunshineLifeHub/$userId/projects/${item.id}_$timestamp.json';
      case DataType.image:
        return 'SunshineLifeHub/$userId/images/${item.id}_$timestamp.jpg';
      case DataType.measurement:
        return 'SunshineLifeHub/$userId/measurements/${item.id}_$timestamp.json';
      case DataType.canvas:
        return 'SunshineLifeHub/$userId/canvas/${item.id}_$timestamp.json';
      case DataType.settings:
        return 'SunshineLifeHub/$userId/settings/app_settings_$timestamp.json';
    }
  }

  /// Item verisini serialize et
  Uint8List _serializeItemData(SyncItem item) {
    final jsonData = {
      'id': item.id,
      'type': item.type.toString(),
      'action': item.action.toString(),
      'timestamp': item.timestamp.toIso8601String(),
      'data': item.data,
    };
    
    final jsonString = jsonEncode(jsonData);
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  /// Item verisini deserialize et
  Map<String, dynamic> _deserializeItemData(Uint8List data) {
    final jsonString = utf8.decode(data);
    return jsonDecode(jsonString) as Map<String, dynamic>;
  }

  /// Priority karşılaştırması (high = 0, medium = 1, low = 2)
  int _comparePriority(SyncPriority a, SyncPriority b) {
    const priorityOrder = {
      SyncPriority.high: 0,
      SyncPriority.medium: 1,
      SyncPriority.low: 2,
    };
    
    return priorityOrder[a]!.compareTo(priorityOrder[b]!);
  }

  /// Dispose
  void dispose() {
    _syncTimer?.cancel();
    _syncStatusController.close();
    _syncProgressController.close();
  }
}

/// Sync durumu
enum SyncStatus { idle, syncing, completed, error }

/// Sync progress bilgisi
class SyncProgress {
  final int current;
  final int total;
  final String currentItem;

  const SyncProgress({
    required this.current,
    required this.total,
    required this.currentItem,
  });

  double get percentage => total > 0 ? current / total : 0.0;
}

/// Sync sonucu
class SyncResult {
  final bool success;
  final String? error;
  final List<SyncItem> syncedItems;
  final List<ConflictData> conflicts;
  final Duration? duration;

  const SyncResult({
    required this.success,
    this.error,
    required this.syncedItems,
    required this.conflicts,
    this.duration,
  });
}

/// Tek item sync sonucu
class SyncItemResult {
  final bool success;
  final String? error;
  final ConflictData? conflict;

  const SyncItemResult({
    required this.success,
    this.error,
    this.conflict,
  });
}

/// Data Sync Engine Provider
final dataSyncEngineProvider = Provider<DataSyncEngine>((ref) {
  final cloudStorage = ref.watch(cloudStorageManagerProvider);
  final authGuard = ref.watch(authenticationGuardProvider);
  
  final engine = DataSyncEngine(cloudStorage, authGuard);
  ref.onDispose(() => engine.dispose());
  
  return engine;
});

/// Sync Status Provider
final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final engine = ref.watch(dataSyncEngineProvider);
  return engine.syncStatusStream;
});

/// Sync Progress Provider
final syncProgressProvider = StreamProvider<SyncProgress>((ref) {
  final engine = ref.watch(dataSyncEngineProvider);
  return engine.syncProgressStream;
});