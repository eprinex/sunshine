import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../interfaces/cloud_interfaces.dart' as cloud;
import '../models/cloud_data_models.dart';
import '../models/folder_structure.dart';
import 'cloud_storage_manager.dart';
import 'authentication_guard.dart';
import 'cache_manager.dart';
import 'data_sync_engine.dart';

/// Otomatik veri geri yükleme servisi
class DataRestorationService {
  final CloudStorageManager _cloudStorage;
  final AuthenticationGuard _authGuard;
  final CacheManager _cacheManager;
  
  final StreamController<RestorationProgress> _progressController = StreamController<RestorationProgress>.broadcast();
  final StreamController<RestorationStatus> _statusController = StreamController<RestorationStatus>.broadcast();

  DataRestorationService(this._cloudStorage, this._authGuard, this._cacheManager);

  /// Progress stream
  Stream<RestorationProgress> get progressStream => _progressController.stream;
  
  /// Status stream
  Stream<RestorationStatus> get statusStream => _statusController.stream;

  /// Kullanıcı verilerini otomatik olarak tespit et ve geri yükle
  Future<RestorationResult> performAutoRestore() async {
    if (!await _authGuard.isAuthenticated()) {
      return RestorationResult(
        success: false,
        error: 'Authentication required for data restoration',
        restoredItems: [],
      );
    }

    _statusController.add(RestorationStatus.detecting);
    
    try {
      // Cloud'da veri var mı kontrol et
      final hasCloudData = await _detectCloudData();
      
      if (!hasCloudData) {
        _statusController.add(RestorationStatus.noDataFound);
        return RestorationResult(
          success: true,
          message: 'No cloud data found - starting fresh',
          restoredItems: [],
        );
      }

      _statusController.add(RestorationStatus.restoring);
      
      // Tüm verileri geri yükle
      final result = await _performCompleteRestore();
      
      _statusController.add(result.success ? RestorationStatus.completed : RestorationStatus.error);
      return result;
      
    } catch (e) {
      _statusController.add(RestorationStatus.error);
      return RestorationResult(
        success: false,
        error: 'Restoration failed: ${e.toString()}',
        restoredItems: [],
      );
    }
  }

  /// Cloud'da veri olup olmadığını tespit et (public method)
  Future<bool> hasCloudData() async {
    return await _detectCloudData();
  }

  /// Cloud'da veri olup olmadığını tespit et
  Future<bool> _detectCloudData() async {
    try {
      final userId = _authGuard.currentUserId;
      if (userId == null) return false;

      // Ana klasörleri kontrol et
      final folders = [
        '${FolderStructure.rootFolder}/$userId/projects',
        '${FolderStructure.rootFolder}/$userId/images',
        '${FolderStructure.rootFolder}/$userId/measurements',
        '${FolderStructure.rootFolder}/$userId/canvas',
        '${FolderStructure.rootFolder}/$userId/settings',
      ];

      for (final folder in folders) {
        final files = await _cloudStorage.listFiles(folder);
        if (files.isNotEmpty) {
          return true;
        }
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  /// Tam veri geri yükleme işlemi
  Future<RestorationResult> _performCompleteRestore() async {
    final userId = _authGuard.currentUserId!;
    final restoredItems = <RestoredItem>[];
    final errors = <String>[];
    
    try {
      // 1. Proje verilerini geri yükle
      _updateProgress('Projeler geri yükleniyor...', 0, 5);
      final projects = await _restoreProjects(userId);
      restoredItems.addAll(projects.items);
      if (projects.error != null) errors.add(projects.error!);

      // 2. Resimleri geri yükle
      _updateProgress('Resimler geri yükleniyor...', 1, 5);
      final images = await _restoreImages(userId);
      restoredItems.addAll(images.items);
      if (images.error != null) errors.add(images.error!);

      // 3. Ölçümleri geri yükle
      _updateProgress('Ölçümler geri yükleniyor...', 2, 5);
      final measurements = await _restoreMeasurements(userId);
      restoredItems.addAll(measurements.items);
      if (measurements.error != null) errors.add(measurements.error!);

      // 4. Canvas verilerini geri yükle
      _updateProgress('Canvas verileri geri yükleniyor...', 3, 5);
      final canvas = await _restoreCanvas(userId);
      restoredItems.addAll(canvas.items);
      if (canvas.error != null) errors.add(canvas.error!);

      // 5. Ayarları geri yükle
      _updateProgress('Ayarlar geri yükleniyor...', 4, 5);
      final settings = await _restoreSettings(userId);
      restoredItems.addAll(settings.items);
      if (settings.error != null) errors.add(settings.error!);

      _updateProgress('Geri yükleme tamamlandı', 5, 5);

      return RestorationResult(
        success: true,
        message: 'Data restoration completed successfully',
        restoredItems: restoredItems,
        errors: errors.isNotEmpty ? errors : null,
      );

    } catch (e) {
      return RestorationResult(
        success: false,
        error: 'Complete restoration failed: ${e.toString()}',
        restoredItems: restoredItems,
      );
    }
  }

  /// Proje verilerini geri yükle
  Future<RestoreItemsResult> _restoreProjects(String userId) async {
    try {
      final folder = '${FolderStructure.rootFolder}/$userId/projects';
      final files = await _cloudStorage.listFiles(folder);
      final restoredItems = <RestoredItem>[];

      for (final file in files) {
        try {
          final result = await _cloudStorage.downloadFile(file.path);
          if (result.success && result.data != null) {
            final jsonData = jsonDecode(utf8.decode(result.data!));
            final data = jsonData['data'] as Map<String, dynamic>;
            
            // SharedPreferences'a geri yaz
            final prefs = await SharedPreferences.getInstance();
            for (final entry in data.entries) {
              if (entry.value is String) {
                await prefs.setString(entry.key, entry.value as String);
              } else if (entry.value is int) {
                await prefs.setInt(entry.key, entry.value as int);
              } else if (entry.value is bool) {
                await prefs.setBool(entry.key, entry.value as bool);
              } else if (entry.value is double) {
                await prefs.setDouble(entry.key, entry.value as double);
              } else if (entry.value is List) {
                await prefs.setStringList(entry.key, (entry.value as List).cast<String>());
              }
            }
            
            // Memory cache'e de ekle
            await _cacheManager.set('project_${file.id}', data);
            
            restoredItems.add(RestoredItem(
              id: file.id,
              type: cloud.DataType.project,
              name: 'Projects',
              size: result.data!.length,
            ));
          }
        } catch (e) {
          continue;
        }
      }

      return RestoreItemsResult(items: restoredItems);
    } catch (e) {
      return RestoreItemsResult(
        items: [],
        error: 'Project restoration failed: ${e.toString()}',
      );
    }
  }

  /// Resimleri geri yükle
  Future<RestoreItemsResult> _restoreImages(String userId) async {
    try {
      final folder = '${FolderStructure.rootFolder}/$userId/images';
      final files = await _cloudStorage.listFiles(folder);
      final restoredItems = <RestoredItem>[];

      for (final file in files) {
        try {
          final result = await _cloudStorage.downloadFile(file.path);
          if (result.success && result.data != null) {
            final jsonData = jsonDecode(utf8.decode(result.data!));
            final data = jsonData['data'] as Map<String, dynamic>;
            
            // SharedPreferences'a geri yaz
            final prefs = await SharedPreferences.getInstance();
            for (final entry in data.entries) {
              if (entry.value is String) {
                await prefs.setString(entry.key, entry.value as String);
              } else if (entry.value is int) {
                await prefs.setInt(entry.key, entry.value as int);
              } else if (entry.value is bool) {
                await prefs.setBool(entry.key, entry.value as bool);
              } else if (entry.value is double) {
                await prefs.setDouble(entry.key, entry.value as double);
              } else if (entry.value is List) {
                await prefs.setStringList(entry.key, (entry.value as List).cast<String>());
              }
            }
            
            // Memory cache'e de ekle
            await _cacheManager.set('image_${file.id}', data);
            
            restoredItems.add(RestoredItem(
              id: file.id,
              type: cloud.DataType.image,
              name: 'Images',
              size: result.data!.length,
            ));
          }
        } catch (e) {
          continue;
        }
      }

      return RestoreItemsResult(items: restoredItems);
    } catch (e) {
      return RestoreItemsResult(
        items: [],
        error: 'Image restoration failed: ${e.toString()}',
      );
    }
  }

  /// Ölçümleri geri yükle
  Future<RestoreItemsResult> _restoreMeasurements(String userId) async {
    try {
      final folder = '${FolderStructure.rootFolder}/$userId/measurements';
      final files = await _cloudStorage.listFiles(folder);
      final restoredItems = <RestoredItem>[];

      for (final file in files) {
        try {
          final result = await _cloudStorage.downloadFile(file.path);
          if (result.success && result.data != null) {
            final jsonData = jsonDecode(utf8.decode(result.data!));
            final data = jsonData['data'] as Map<String, dynamic>;
            
            // SharedPreferences'a geri yaz
            final prefs = await SharedPreferences.getInstance();
            for (final entry in data.entries) {
              if (entry.value is String) {
                await prefs.setString(entry.key, entry.value as String);
              } else if (entry.value is int) {
                await prefs.setInt(entry.key, entry.value as int);
              } else if (entry.value is bool) {
                await prefs.setBool(entry.key, entry.value as bool);
              } else if (entry.value is double) {
                await prefs.setDouble(entry.key, entry.value as double);
              } else if (entry.value is List) {
                await prefs.setStringList(entry.key, (entry.value as List).cast<String>());
              }
            }
            
            // Memory cache'e de ekle
            await _cacheManager.set('measurement_${file.id}', data);
            
            restoredItems.add(RestoredItem(
              id: file.id,
              type: cloud.DataType.measurement,
              name: 'Measurements',
              size: result.data!.length,
            ));
          }
        } catch (e) {
          continue;
        }
      }

      return RestoreItemsResult(items: restoredItems);
    } catch (e) {
      return RestoreItemsResult(
        items: [],
        error: 'Measurement restoration failed: ${e.toString()}',
      );
    }
  }

  /// Canvas verilerini geri yükle
  Future<RestoreItemsResult> _restoreCanvas(String userId) async {
    try {
      final folder = '${FolderStructure.rootFolder}/$userId/canvas';
      final files = await _cloudStorage.listFiles(folder);
      final restoredItems = <RestoredItem>[];

      for (final file in files) {
        try {
          final result = await _cloudStorage.downloadFile(file.path);
          if (result.success && result.data != null) {
            final jsonData = jsonDecode(utf8.decode(result.data!));
            final data = jsonData['data'] as Map<String, dynamic>;
            
            // SharedPreferences'a geri yaz
            final prefs = await SharedPreferences.getInstance();
            for (final entry in data.entries) {
              if (entry.value is String) {
                await prefs.setString(entry.key, entry.value as String);
              } else if (entry.value is int) {
                await prefs.setInt(entry.key, entry.value as int);
              } else if (entry.value is bool) {
                await prefs.setBool(entry.key, entry.value as bool);
              } else if (entry.value is double) {
                await prefs.setDouble(entry.key, entry.value as double);
              } else if (entry.value is List) {
                await prefs.setStringList(entry.key, (entry.value as List).cast<String>());
              }
            }
            
            // Memory cache'e de ekle
            await _cacheManager.set('canvas_${file.id}', data);
            
            restoredItems.add(RestoredItem(
              id: file.id,
              type: cloud.DataType.canvas,
              name: 'Canvas',
              size: result.data!.length,
            ));
          }
        } catch (e) {
          continue;
        }
      }

      return RestoreItemsResult(items: restoredItems);
    } catch (e) {
      return RestoreItemsResult(
        items: [],
        error: 'Canvas restoration failed: ${e.toString()}',
      );
    }
  }

  /// Ayarları geri yükle
  Future<RestoreItemsResult> _restoreSettings(String userId) async {
    try {
      final folder = '${FolderStructure.rootFolder}/$userId/settings';
      final files = await _cloudStorage.listFiles(folder);
      final restoredItems = <RestoredItem>[];

      for (final file in files) {
        try {
          final result = await _cloudStorage.downloadFile(file.path);
          if (result.success && result.data != null) {
            final jsonData = jsonDecode(utf8.decode(result.data!));
            final data = jsonData['data'] as Map<String, dynamic>;
            
            // SharedPreferences'a geri yaz
            final prefs = await SharedPreferences.getInstance();
            for (final entry in data.entries) {
              if (entry.value is String) {
                await prefs.setString(entry.key, entry.value as String);
              } else if (entry.value is int) {
                await prefs.setInt(entry.key, entry.value as int);
              } else if (entry.value is bool) {
                await prefs.setBool(entry.key, entry.value as bool);
              } else if (entry.value is double) {
                await prefs.setDouble(entry.key, entry.value as double);
              } else if (entry.value is List) {
                await prefs.setStringList(entry.key, (entry.value as List).cast<String>());
              }
            }
            
            // Memory cache'e de ekle
            await _cacheManager.set('settings_${file.id}', data);
            
            restoredItems.add(RestoredItem(
              id: file.id,
              type: cloud.DataType.settings,
              name: 'Settings',
              size: result.data!.length,
            ));
          }
        } catch (e) {
          continue;
        }
      }

      return RestoreItemsResult(items: restoredItems);
    } catch (e) {
      return RestoreItemsResult(
        items: [],
        error: 'Settings restoration failed: ${e.toString()}',
      );
    }
  }

  /// Progress güncelle
  void _updateProgress(String message, int current, int total) {
    _progressController.add(RestorationProgress(
      message: message,
      current: current,
      total: total,
    ));
  }

  /// Belirli bir veri tipini geri yükle
  Future<RestorationResult> restoreDataType(cloud.DataType dataType) async {
    final userId = _authGuard.currentUserId;
    if (userId == null) {
      return RestorationResult(
        success: false,
        error: 'Authentication required',
        restoredItems: [],
      );
    }

    try {
      RestoreItemsResult result;
      
      switch (dataType) {
        case cloud.DataType.project:
          result = await _restoreProjects(userId);
          break;
        case cloud.DataType.image:
          result = await _restoreImages(userId);
          break;
        case cloud.DataType.measurement:
          result = await _restoreMeasurements(userId);
          break;
        case cloud.DataType.canvas:
          result = await _restoreCanvas(userId);
          break;
        case cloud.DataType.settings:
          result = await _restoreSettings(userId);
          break;
      }

      return RestorationResult(
        success: result.error == null,
        error: result.error,
        restoredItems: result.items,
      );
    } catch (e) {
      return RestorationResult(
        success: false,
        error: 'Data type restoration failed: ${e.toString()}',
        restoredItems: [],
      );
    }
  }

  /// Check if restoration is needed
  Future<bool> checkRestorationNeeded() async {
    return await hasCloudData();
  }

  /// Perform background restoration
  Future<void> performBackgroundRestoration() async {
    try {
      await performAutoRestore();
    } catch (e) {
      // Background restoration hatası - sessizce devam et
    }
  }

  /// Cache'i temizle (cloud-only storage için)
  Future<void> clearLocalCache() async {
    await _cacheManager.clear();
  }

  /// Dispose
  void dispose() {
    _progressController.close();
    _statusController.close();
  }
}

/// Geri yükleme durumu
enum RestorationStatus { detecting, restoring, completed, error, noDataFound }

/// Geri yükleme progress'i
class RestorationProgress {
  final String message;
  final int current;
  final int total;

  const RestorationProgress({
    required this.message,
    required this.current,
    required this.total,
  });

  double get percentage => total > 0 ? current / total : 0.0;
}

/// Geri yükleme sonucu
class RestorationResult {
  final bool success;
  final String? error;
  final String? message;
  final List<RestoredItem> restoredItems;
  final List<String>? errors;

  const RestorationResult({
    required this.success,
    this.error,
    this.message,
    required this.restoredItems,
    this.errors,
  });
}

/// Geri yüklenen öğe
class RestoredItem {
  final String id;
  final cloud.DataType type;
  final String name;
  final int size;

  const RestoredItem({
    required this.id,
    required this.type,
    required this.name,
    required this.size,
  });
}

/// Öğe geri yükleme sonucu
class RestoreItemsResult {
  final List<RestoredItem> items;
  final String? error;

  const RestoreItemsResult({
    required this.items,
    this.error,
  });
}

/// Data Restoration Service Provider
final dataRestorationServiceProvider = Provider<DataRestorationService>((ref) {
  final cloudStorage = ref.watch(cloudStorageManagerProvider);
  final authGuard = ref.watch(authenticationGuardProvider);
  final cacheManager = ref.watch(cacheManagerProvider);
  
  final service = DataRestorationService(cloudStorage, authGuard, cacheManager);
  ref.onDispose(() => service.dispose());
  
  return service;
});

/// Restoration Status Provider
final restorationStatusProvider = StreamProvider<RestorationStatus>((ref) {
  final service = ref.watch(dataRestorationServiceProvider);
  return service.statusStream;
});

/// Restoration Progress Provider
final restorationProgressProvider = StreamProvider<RestorationProgress>((ref) {
  final service = ref.watch(dataRestorationServiceProvider);
  return service.progressStream;
});