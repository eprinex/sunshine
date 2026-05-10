import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../interfaces/cloud_interfaces.dart';
import 'data_sync_engine.dart';

/// Çevrimdışı işlemler için kuyruk yöneticisi
class OfflineQueueManager implements ISyncQueue {
  static const String _queueKey = 'offline_sync_queue';
  static const int _maxRetries = 5;
  
  final DataSyncEngine _syncEngine;
  final Connectivity _connectivity = Connectivity();
  
  final StreamController<QueueStatus> _statusController = StreamController<QueueStatus>.broadcast();
  final StreamController<List<QueueItem>> _queueController = StreamController<List<QueueItem>>.broadcast();
  
  final List<QueueItem> _queue = [];
  Timer? _retryTimer;
  bool _isProcessing = false;
  ConnectivityResult _lastConnectivity = ConnectivityResult.none;

  OfflineQueueManager(this._syncEngine) {
    _initialize();
  }

  /// Initialization
  Future<void> _initialize() async {
    // Kaydedilmiş kuyruğu yükle
    await _loadQueue();
    
    // Bağlantı durumunu izle
    _connectivity.onConnectivityChanged.listen(_onConnectivityChanged);
    
    // Mevcut bağlantı durumunu kontrol et
    final connectivityResult = await _connectivity.checkConnectivity();
    _onConnectivityChanged(connectivityResult);
  }

  /// Bağlantı durumu değişikliği
  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final result = results.isNotEmpty ? results.first : ConnectivityResult.none;
    final wasOffline = _lastConnectivity == ConnectivityResult.none;
    final isOnline = result != ConnectivityResult.none;
    
    _lastConnectivity = result;
    
    // Çevrimdışından çevrimiçiye geçiş
    if (wasOffline && isOnline && _queue.isNotEmpty) {
      _processQueue();
    }
  }

  @override
  Future<void> enqueue(SyncItem item) async {
    final queueItem = QueueItem(
      id: item.id,
      action: _mapSyncActionToQueueAction(item.action),
      dataType: item.type,
      data: item.data,
      timestamp: item.timestamp,
      retryCount: 0,
      priority: _mapSyncPriorityToQueuePriority(item.priority),
    );

    _queue.add(queueItem);
    await _saveQueue();
    _queueController.add(List.from(_queue));
    
    // Bağlantı varsa hemen işle
    if (_lastConnectivity != ConnectivityResult.none) {
      _processQueue();
    }
  }

  @override
  Future<SyncItem?> dequeue() async {
    if (_queue.isEmpty) return null;
    
    // Priority'ye göre sırala
    _queue.sort((a, b) => _comparePriority(a.priority, b.priority));
    
    final queueItem = _queue.removeAt(0);
    await _saveQueue();
    _queueController.add(List.from(_queue));
    
    return _mapQueueItemToSyncItem(queueItem);
  }

  @override
  Future<List<SyncItem>> getAllItems() async {
    return _queue.map(_mapQueueItemToSyncItem).toList();
  }

  @override
  Future<void> clear() async {
    _queue.clear();
    await _saveQueue();
    _queueController.add([]);
  }

  @override
  Future<int> size() async {
    return _queue.length;
  }

  /// Kuyruğu işle
  Future<void> _processQueue() async {
    if (_isProcessing || _queue.isEmpty) return;
    
    _isProcessing = true;
    _statusController.add(QueueStatus.processing);
    
    try {
      final itemsToProcess = List.from(_queue);
      
      for (final queueItem in itemsToProcess) {
        if (_lastConnectivity == ConnectivityResult.none) {
          // Bağlantı kesildi, işlemi durdur
          break;
        }
        
        try {
          final syncItem = _mapQueueItemToSyncItem(queueItem);
          await _syncEngine.scheduleSync(syncItem);
          
          // Başarılı, kuyruktan çıkar
          _queue.remove(queueItem);
          
        } catch (e) {
          // Hata durumunda retry logic
          await _handleRetry(queueItem, e);
        }
      }
      
      await _saveQueue();
      _queueController.add(List.from(_queue));
      
    } finally {
      _isProcessing = false;
      _statusController.add(_queue.isEmpty ? QueueStatus.idle : QueueStatus.error);
    }
  }

  /// Retry mekanizması
  Future<void> _handleRetry(QueueItem item, dynamic error) async {
    final updatedItem = QueueItem(
      id: item.id,
      action: item.action,
      dataType: item.dataType,
      data: item.data,
      timestamp: item.timestamp,
      retryCount: item.retryCount + 1,
      priority: item.priority,
    );

    // Max retry'a ulaştıysa kaldır
    if (updatedItem.retryCount >= _maxRetries) {
      _queue.remove(item);
      return;
    }

    // Item'ı güncelle
    final index = _queue.indexOf(item);
    if (index != -1) {
      _queue[index] = updatedItem;
    }

    // Exponential backoff ile retry planla
    final delay = _calculateRetryDelay(updatedItem.retryCount);
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (_lastConnectivity != ConnectivityResult.none) {
        _processQueue();
      }
    });
  }

  /// Retry delay hesapla (exponential backoff)
  Duration _calculateRetryDelay(int retryCount) {
    final baseDelay = 2; // 2 saniye
    final maxDelay = 300; // 5 dakika
    
    final delay = min(baseDelay * pow(2, retryCount), maxDelay);
    return Duration(seconds: delay.toInt());
  }

  /// Kuyruğu kaydet
  Future<void> _saveQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = _queue.map((item) => {
        'id': item.id,
        'action': item.action.toString(),
        'dataType': item.dataType.toString(),
        'data': item.data,
        'timestamp': item.timestamp.toIso8601String(),
        'retryCount': item.retryCount,
        'priority': item.priority.toString(),
      }).toList();
      
      await prefs.setString(_queueKey, jsonEncode(queueJson));
    } catch (e) {
      // Kaydetme hatası - log et ama devam et
    }
  }

  /// Kuyruğu yükle
  Future<void> _loadQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJsonString = prefs.getString(_queueKey);
      
      if (queueJsonString != null) {
        final queueJson = jsonDecode(queueJsonString) as List;
        
        _queue.clear();
        for (final itemJson in queueJson) {
          final item = QueueItem(
            id: itemJson['id'] as String,
            action: _parseQueueAction(itemJson['action'] as String),
            dataType: _parseDataType(itemJson['dataType'] as String),
            data: Map<String, dynamic>.from(itemJson['data'] as Map),
            timestamp: DateTime.parse(itemJson['timestamp'] as String),
            retryCount: itemJson['retryCount'] as int,
            priority: _parseQueuePriority(itemJson['priority'] as String),
          );
          _queue.add(item);
        }
        
        _queueController.add(List.from(_queue));
      }
    } catch (e) {
      // Yükleme hatası - boş kuyruk ile devam et
      _queue.clear();
    }
  }

  /// Mapping functions
  QueueAction _mapSyncActionToQueueAction(SyncAction action) {
    switch (action) {
      case SyncAction.create:
        return QueueAction.upload;
      case SyncAction.update:
        return QueueAction.update;
      case SyncAction.delete:
        return QueueAction.delete;
    }
  }

  QueuePriority _mapSyncPriorityToQueuePriority(SyncPriority priority) {
    switch (priority) {
      case SyncPriority.high:
        return QueuePriority.high;
      case SyncPriority.medium:
        return QueuePriority.medium;
      case SyncPriority.low:
        return QueuePriority.low;
    }
  }

  SyncItem _mapQueueItemToSyncItem(QueueItem queueItem) {
    return SyncItem(
      id: queueItem.id,
      type: queueItem.dataType,
      action: _mapQueueActionToSyncAction(queueItem.action),
      timestamp: queueItem.timestamp,
      data: queueItem.data,
      priority: _mapQueuePriorityToSyncPriority(queueItem.priority),
    );
  }

  SyncAction _mapQueueActionToSyncAction(QueueAction action) {
    switch (action) {
      case QueueAction.upload:
        return SyncAction.create;
      case QueueAction.update:
        return SyncAction.update;
      case QueueAction.delete:
        return SyncAction.delete;
      case QueueAction.download:
        return SyncAction.update; // Download as update
    }
  }

  SyncPriority _mapQueuePriorityToSyncPriority(QueuePriority priority) {
    switch (priority) {
      case QueuePriority.high:
        return SyncPriority.high;
      case QueuePriority.medium:
        return SyncPriority.medium;
      case QueuePriority.low:
        return SyncPriority.low;
    }
  }

  /// Parse functions
  QueueAction _parseQueueAction(String action) {
    return QueueAction.values.firstWhere(
      (e) => e.toString() == action,
      orElse: () => QueueAction.upload,
    );
  }

  DataType _parseDataType(String dataType) {
    return DataType.values.firstWhere(
      (e) => e.toString() == dataType,
      orElse: () => DataType.project,
    );
  }

  QueuePriority _parseQueuePriority(String priority) {
    return QueuePriority.values.firstWhere(
      (e) => e.toString() == priority,
      orElse: () => QueuePriority.medium,
    );
  }

  /// Priority karşılaştırması
  int _comparePriority(QueuePriority a, QueuePriority b) {
    const priorityOrder = {
      QueuePriority.high: 0,
      QueuePriority.medium: 1,
      QueuePriority.low: 2,
    };
    
    return priorityOrder[a]!.compareTo(priorityOrder[b]!);
  }

  /// Streams
  Stream<QueueStatus> get statusStream => _statusController.stream;
  Stream<List<QueueItem>> get queueStream => _queueController.stream;

  /// Dispose
  void dispose() {
    _retryTimer?.cancel();
    _statusController.close();
    _queueController.close();
  }
}

/// Offline Queue Manager Provider
final offlineQueueManagerProvider = Provider<OfflineQueueManager>((ref) {
  final syncEngine = ref.watch(dataSyncEngineProvider);
  
  final manager = OfflineQueueManager(syncEngine);
  ref.onDispose(() => manager.dispose());
  
  return manager;
});

/// Queue Status Provider
final queueStatusProvider = StreamProvider<QueueStatus>((ref) {
  final manager = ref.watch(offlineQueueManagerProvider);
  return manager.statusStream;
});

/// Queue Items Provider
final queueItemsProvider = StreamProvider<List<QueueItem>>((ref) {
  final manager = ref.watch(offlineQueueManagerProvider);
  return manager.queueStream;
});