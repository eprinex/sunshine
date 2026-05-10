import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cache_manager.dart';
import 'data_sync_engine.dart';
import '../interfaces/cloud_interfaces.dart';

/// Cloud-only storage constraint enforcement service
class CloudOnlyStorageService {
  final CacheManager _cacheManager;
  final DataSyncEngine _syncEngine;
  
  Timer? _cleanupTimer;
  bool _isEnforcing = false;

  CloudOnlyStorageService(this._cacheManager, this._syncEngine) {
    _startEnforcement();
  }

  /// Cloud-only storage enforcement'ı başlat
  void _startEnforcement() {
    // Her 30 saniyede bir local storage temizliği yap
    _cleanupTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _enforceCloudOnlyConstraint();
    });
  }

  /// Cloud-only constraint'i zorla
  Future<void> _enforceCloudOnlyConstraint() async {
    if (_isEnforcing) return;
    
    _isEnforcing = true;
    
    try {
      // 1. Persistent local storage'ı temizle
      await _clearPersistentStorage();
      
      // 2. Temporary files'ları temizle
      await _clearTemporaryFiles();
      
      // 3. Cache'i optimize et (memory limit içinde tut)
      await _cacheManager.optimizeSize();
      
    } finally {
      _isEnforcing = false;
    }
  }

  /// Persistent storage'ı temizle
  Future<void> _clearPersistentStorage() async {
    try {
      // SharedPreferences'dan uygulama verilerini temizle (auth hariç)
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      for (final key in keys) {
        // Auth ve system ayarlarını koru
        if (!_isSystemKey(key)) {
          await prefs.remove(key);
        }
      }
      
      // SQLite database dosyalarını temizle
      await _clearDatabaseFiles();
      
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Temporary files'ları temizle
  Future<void> _clearTemporaryFiles() async {
    try {
      final tempDir = await getTemporaryDirectory();
      
      if (await tempDir.exists()) {
        final files = tempDir.listSync();
        
        for (final file in files) {
          try {
            if (file is File) {
              // 1 saatten eski temp dosyaları sil
              final stat = await file.stat();
              final age = DateTime.now().difference(stat.modified);
              
              if (age.inHours > 1) {
                await file.delete();
              }
            }
          } catch (e) {
            // Tek dosya hatası tüm işlemi durdurmasın
            continue;
          }
        }
      }
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Database dosyalarını temizle
  Future<void> _clearDatabaseFiles() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dbFiles = appDir.listSync().where((file) => 
        file.path.endsWith('.db') || 
        file.path.endsWith('.sqlite') ||
        file.path.endsWith('.sqlite3')
      );
      
      for (final dbFile in dbFiles) {
        try {
          if (dbFile is File) {
            await dbFile.delete();
          }
        } catch (e) {
          continue;
        }
      }
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// System key kontrolü
  bool _isSystemKey(String key) {
    const systemKeys = [
      'google_access_token',
      'google_refresh_token', 
      'google_token_expiry',
      'flutter.first_run',
      'flutter.app_version',
      'offline_sync_queue',
    ];
    
    return systemKeys.any((systemKey) => key.contains(systemKey));
  }

  /// Uygulama kapanışında tam temizlik
  Future<void> performAppClosureCleanup() async {
    try {
      // Cache'i tamamen temizle
      await _cacheManager.clear();
      
      // Tüm temporary files'ları temizle
      await _clearAllTemporaryFiles();
      
      // Pending sync items'ları kaydet (offline queue'da)
      // Bu işlem offline_queue_manager tarafından otomatik yapılıyor
      
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Tüm temporary files'ları temizle
  Future<void> _clearAllTemporaryFiles() async {
    try {
      final tempDir = await getTemporaryDirectory();
      
      if (await tempDir.exists()) {
        final files = tempDir.listSync();
        
        for (final file in files) {
          try {
            if (file is File) {
              await file.delete();
            } else if (file is Directory) {
              await file.delete(recursive: true);
            }
          } catch (e) {
            continue;
          }
        }
      }
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Memory-only data access (cache'den)
  Future<T?> getData<T>(String key) async {
    return await _cacheManager.get<T>(key);
  }

  /// Memory-only data storage (cache'e)
  Future<void> setData<T>(String key, T value, {Duration? ttl}) async {
    await _cacheManager.set<T>(key, value, ttl: ttl);
    
    // Aynı zamanda cloud'a sync için schedule et
    if (value != null) {
      final syncItem = SyncItem(
        id: key,
        type: _inferDataType(key),
        action: SyncAction.update,
        timestamp: DateTime.now(),
        data: _serializeForSync(value),
        priority: SyncPriority.medium,
      );
      
      await _syncEngine.scheduleSync(syncItem);
    }
  }

  /// Data type'ı key'den çıkar
  DataType _inferDataType(String key) {
    if (key.startsWith('project_')) return DataType.project;
    if (key.startsWith('image_')) return DataType.image;
    if (key.startsWith('measurement_')) return DataType.measurement;
    if (key.startsWith('canvas_')) return DataType.canvas;
    if (key.startsWith('settings_')) return DataType.settings;
    
    return DataType.project; // default
  }

  /// Sync için serialize et
  Map<String, dynamic> _serializeForSync(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    } else if (value is String) {
      return {'value': value, 'type': 'string'};
    } else {
      return {'value': value.toString(), 'type': 'object'};
    }
  }

  /// Veri silme (memory'den ve cloud'dan)
  Future<void> removeData(String key) async {
    await _cacheManager.remove(key);
    
    // Cloud'dan da sil
    final syncItem = SyncItem(
      id: key,
      type: _inferDataType(key),
      action: SyncAction.delete,
      timestamp: DateTime.now(),
      data: {},
      priority: SyncPriority.high,
    );
    
    await _syncEngine.scheduleSync(syncItem);
  }

  /// Storage constraint durumunu kontrol et
  Future<StorageConstraintStatus> checkConstraintStatus() async {
    try {
      final cacheSize = _cacheManager.currentMemoryUsage;
      final cacheItemCount = _cacheManager.cacheSize;
      
      // Persistent storage kontrolü
      final hasPersistentData = await _checkForPersistentData();
      
      return StorageConstraintStatus(
        isCompliant: !hasPersistentData,
        cacheSize: cacheSize,
        cacheItemCount: cacheItemCount,
        hasPersistentData: hasPersistentData,
        lastCleanup: DateTime.now(),
      );
    } catch (e) {
      return StorageConstraintStatus(
        isCompliant: false,
        cacheSize: 0,
        cacheItemCount: 0,
        hasPersistentData: true,
        lastCleanup: DateTime.now(),
        error: e.toString(),
      );
    }
  }

  /// Persistent data varlığını kontrol et
  Future<bool> _checkForPersistentData() async {
    try {
      // SharedPreferences kontrolü
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      final hasAppData = keys.any((key) => !_isSystemKey(key));
      
      if (hasAppData) return true;
      
      // Database dosyaları kontrolü
      final appDir = await getApplicationDocumentsDirectory();
      final dbFiles = appDir.listSync().where((file) => 
        file.path.endsWith('.db') || 
        file.path.endsWith('.sqlite') ||
        file.path.endsWith('.sqlite3')
      );
      
      return dbFiles.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Manuel constraint enforcement
  Future<void> enforceConstraintManually() async {
    await _enforceCloudOnlyConstraint();
  }

  /// Dispose
  void dispose() {
    _cleanupTimer?.cancel();
  }
}

/// Storage constraint durumu
class StorageConstraintStatus {
  final bool isCompliant;
  final int cacheSize;
  final int cacheItemCount;
  final bool hasPersistentData;
  final DateTime lastCleanup;
  final String? error;

  const StorageConstraintStatus({
    required this.isCompliant,
    required this.cacheSize,
    required this.cacheItemCount,
    required this.hasPersistentData,
    required this.lastCleanup,
    this.error,
  });

  String get cacheSizeFormatted => '${(cacheSize / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// Cloud Only Storage Service Provider
final cloudOnlyStorageServiceProvider = Provider<CloudOnlyStorageService>((ref) {
  final cacheManager = ref.watch(cacheManagerProvider);
  final syncEngine = ref.watch(dataSyncEngineProvider);
  
  final service = CloudOnlyStorageService(cacheManager, syncEngine);
  ref.onDispose(() => service.dispose());
  
  return service;
});

/// Storage Constraint Status Provider
final storageConstraintStatusProvider = FutureProvider<StorageConstraintStatus>((ref) async {
  final service = ref.watch(cloudOnlyStorageServiceProvider);
  return await service.checkConstraintStatus();
});