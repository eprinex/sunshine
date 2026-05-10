import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../interfaces/cloud_interfaces.dart';

/// Uygulamadaki tüm verileri toplayan servis
class AppDataCollector {
  /// Tüm uygulama verilerini topla ve sync item'ları oluştur
  Future<List<SyncItem>> collectAllData() async {
    final items = <SyncItem>[];
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      
      // Verileri kategorilere ayır
      final projectData = <String, dynamic>{};
      final imageData = <String, dynamic>{};
      final measurementData = <String, dynamic>{};
      final canvasData = <String, dynamic>{};
      final settingsData = <String, dynamic>{};
      
      for (final key in allKeys) {
        // Sistem anahtarlarını atla
        if (_isSystemKey(key)) continue;
        
        final value = _getPreferenceValue(prefs, key);
        if (value == null) continue;
        
        // Anahtara göre kategorize et
        if (key.contains('task') || key.contains('folder') || key.contains('project')) {
          projectData[key] = value;
        } else if (key.contains('image') || key.contains('photo') || key.contains('picture')) {
          imageData[key] = value;
        } else if (key.contains('measurement') || key.contains('annotation')) {
          measurementData[key] = value;
        } else if (key.contains('canvas') || key.contains('drawing')) {
          canvasData[key] = value;
        } else {
          settingsData[key] = value;
        }
      }
      
      // Her kategori için sync item oluştur
      if (projectData.isNotEmpty) {
        items.add(SyncItem(
          id: 'projects_${DateTime.now().millisecondsSinceEpoch}',
          type: DataType.project,
          action: SyncAction.create,
          data: projectData,
          timestamp: DateTime.now(),
          priority: SyncPriority.high,
        ));
      }
      
      if (imageData.isNotEmpty) {
        items.add(SyncItem(
          id: 'images_${DateTime.now().millisecondsSinceEpoch}',
          type: DataType.image,
          action: SyncAction.create,
          data: imageData,
          timestamp: DateTime.now(),
          priority: SyncPriority.high,
        ));
      }
      
      if (measurementData.isNotEmpty) {
        items.add(SyncItem(
          id: 'measurements_${DateTime.now().millisecondsSinceEpoch}',
          type: DataType.measurement,
          action: SyncAction.create,
          data: measurementData,
          timestamp: DateTime.now(),
          priority: SyncPriority.high,
        ));
      }
      
      if (canvasData.isNotEmpty) {
        items.add(SyncItem(
          id: 'canvas_${DateTime.now().millisecondsSinceEpoch}',
          type: DataType.canvas,
          action: SyncAction.create,
          data: canvasData,
          timestamp: DateTime.now(),
          priority: SyncPriority.medium,
        ));
      }
      
      if (settingsData.isNotEmpty) {
        items.add(SyncItem(
          id: 'settings_${DateTime.now().millisecondsSinceEpoch}',
          type: DataType.settings,
          action: SyncAction.create,
          data: settingsData,
          timestamp: DateTime.now(),
          priority: SyncPriority.medium,
        ));
      }
      
      return items;
    } catch (e) {
      return [];
    }
  }
  
  /// Preference değerini al
  dynamic _getPreferenceValue(SharedPreferences prefs, String key) {
    try {
      // String değer dene
      final stringValue = prefs.getString(key);
      if (stringValue != null) return stringValue;
      
      // Int değer dene
      final intValue = prefs.getInt(key);
      if (intValue != null) return intValue;
      
      // Bool değer dene
      final boolValue = prefs.getBool(key);
      if (boolValue != null) return boolValue;
      
      // Double değer dene
      final doubleValue = prefs.getDouble(key);
      if (doubleValue != null) return doubleValue;
      
      // StringList değer dene
      final listValue = prefs.getStringList(key);
      if (listValue != null) return listValue;
      
      return null;
    } catch (e) {
      return null;
    }
  }
  
  /// Sistem anahtarı mı kontrol et
  bool _isSystemKey(String key) {
    const systemKeys = [
      'flutter.',
      'app_first_run_completed',
      'last_authenticated_user_id',
      'app_installation_id',
      'google_access_token',
      'google_refresh_token',
      'google_token_expiry',
      'last_sync_time',
      'sync_status_',
      'queue_',
    ];
    
    return systemKeys.any((prefix) => key.startsWith(prefix));
  }
  
  /// Toplanan veri sayısını al
  Future<Map<String, int>> getDataCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      
      int projectCount = 0;
      int imageCount = 0;
      int measurementCount = 0;
      int canvasCount = 0;
      int settingsCount = 0;
      
      for (final key in allKeys) {
        if (_isSystemKey(key)) continue;
        
        if (key.contains('task') || key.contains('folder') || key.contains('project')) {
          projectCount++;
        } else if (key.contains('image') || key.contains('photo') || key.contains('picture')) {
          imageCount++;
        } else if (key.contains('measurement') || key.contains('annotation')) {
          measurementCount++;
        } else if (key.contains('canvas') || key.contains('drawing')) {
          canvasCount++;
        } else {
          settingsCount++;
        }
      }
      
      return {
        'projects': projectCount,
        'images': imageCount,
        'measurements': measurementCount,
        'canvas': canvasCount,
        'settings': settingsCount,
      };
    } catch (e) {
      return {};
    }
  }
}
