import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart';

/// Team Collaboration Preferences Service
/// Takım işbirliği ile ilgili kullanıcı tercihlerini yönetir
class TeamPreferencesService {
  static const String _keyPrefix = 'team_collaboration_';
  
  // Notification preferences
  static const String _keyNotificationsEnabled = '${_keyPrefix}notifications_enabled';
  static const String _keyInAppNotifications = '${_keyPrefix}in_app_notifications';
  static const String _keySoundNotifications = '${_keyPrefix}sound_notifications';
  static const String _keyVibrationNotifications = '${_keyPrefix}vibration_notifications';
  
  // Quiet hours
  static const String _keyQuietHoursStart = '${_keyPrefix}quiet_hours_start';
  static const String _keyQuietHoursEnd = '${_keyPrefix}quiet_hours_end';
  
  // Notification types
  static const String _keyNotificationTypes = '${_keyPrefix}notification_types';
  
  // UI preferences
  static const String _keyAutoJoinCalls = '${_keyPrefix}auto_join_calls';
  static const String _keyShowUserActivity = '${_keyPrefix}show_user_activity';
  static const String _keyEnableRealTimeSync = '${_keyPrefix}enable_realtime_sync';
  static const String _keyCanvasQuality = '${_keyPrefix}canvas_quality';
  
  // Performance preferences
  static const String _keyMaxSyncLatency = '${_keyPrefix}max_sync_latency';
  static const String _keyBandwidthOptimization = '${_keyPrefix}bandwidth_optimization';
  
  static SharedPreferences? _prefs;
  
  /// SharedPreferences instance'ını alır
  static Future<SharedPreferences> get _preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // ─── NOTIFICATION PREFERENCES ──────────────────────────────────────────────

  /// Notification'ların açık olup olmadığını döndürür
  static Future<bool> getNotificationsEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyNotificationsEnabled) ?? true;
  }

  /// Notification'ları açar/kapatır
  static Future<void> setNotificationsEnabled(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyNotificationsEnabled, enabled);
  }

  /// In-app notification'ların açık olup olmadığını döndürür
  static Future<bool> getInAppNotificationsEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyInAppNotifications) ?? true;
  }

  /// In-app notification'ları açar/kapatır
  static Future<void> setInAppNotificationsEnabled(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyInAppNotifications, enabled);
  }

  /// Ses notification'larının açık olup olmadığını döndürür
  static Future<bool> getSoundNotificationsEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_keySoundNotifications) ?? true;
  }

  /// Ses notification'larını açar/kapatır
  static Future<void> setSoundNotificationsEnabled(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keySoundNotifications, enabled);
  }

  /// Titreşim notification'larının açık olup olmadığını döndürür
  static Future<bool> getVibrationNotificationsEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyVibrationNotifications) ?? true;
  }

  /// Titreşim notification'larını açar/kapatır
  static Future<void> setVibrationNotificationsEnabled(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyVibrationNotifications, enabled);
  }

  /// Quiet hours başlangıç saatini döndürür
  static Future<String?> getQuietHoursStart() async {
    final prefs = await _preferences;
    return prefs.getString(_keyQuietHoursStart);
  }

  /// Quiet hours başlangıç saatini ayarlar
  static Future<void> setQuietHoursStart(String? time) async {
    final prefs = await _preferences;
    if (time != null) {
      await prefs.setString(_keyQuietHoursStart, time);
    } else {
      await prefs.remove(_keyQuietHoursStart);
    }
  }

  /// Quiet hours bitiş saatini döndürür
  static Future<String?> getQuietHoursEnd() async {
    final prefs = await _preferences;
    return prefs.getString(_keyQuietHoursEnd);
  }

  /// Quiet hours bitiş saatini ayarlar
  static Future<void> setQuietHoursEnd(String? time) async {
    final prefs = await _preferences;
    if (time != null) {
      await prefs.setString(_keyQuietHoursEnd, time);
    } else {
      await prefs.remove(_keyQuietHoursEnd);
    }
  }

  /// Enabled notification types'ları döndürür
  static Future<Set<NotificationType>> getEnabledNotificationTypes() async {
    final prefs = await _preferences;
    final typeNames = prefs.getStringList(_keyNotificationTypes);
    
    if (typeNames == null) {
      // Varsayılan olarak tüm tipler açık
      return NotificationType.values.toSet();
    }
    
    return typeNames
        .map((name) => NotificationType.values
            .where((type) => type.name == name)
            .firstOrNull)
        .where((type) => type != null)
        .cast<NotificationType>()
        .toSet();
  }

  /// Enabled notification types'ları ayarlar
  static Future<void> setEnabledNotificationTypes(Set<NotificationType> types) async {
    final prefs = await _preferences;
    final typeNames = types.map((type) => type.name).toList();
    await prefs.setStringList(_keyNotificationTypes, typeNames);
  }

  /// Belirli bir notification type'ın açık olup olmadığını kontrol eder
  static Future<bool> isNotificationTypeEnabled(NotificationType type) async {
    final enabledTypes = await getEnabledNotificationTypes();
    return enabledTypes.contains(type);
  }

  /// Belirli bir notification type'ı açar/kapatır
  static Future<void> setNotificationTypeEnabled(NotificationType type, bool enabled) async {
    final enabledTypes = await getEnabledNotificationTypes();
    
    if (enabled) {
      enabledTypes.add(type);
    } else {
      enabledTypes.remove(type);
    }
    
    await setEnabledNotificationTypes(enabledTypes);
  }

  // ─── UI PREFERENCES ────────────────────────────────────────────────────────

  /// Otomatik arama katılımının açık olup olmadığını döndürür
  static Future<bool> getAutoJoinCalls() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyAutoJoinCalls) ?? false;
  }

  /// Otomatik arama katılımını açar/kapatır
  static Future<void> setAutoJoinCalls(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyAutoJoinCalls, enabled);
  }

  /// Kullanıcı aktivitesi gösteriminin açık olup olmadığını döndürür
  static Future<bool> getShowUserActivity() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyShowUserActivity) ?? true;
  }

  /// Kullanıcı aktivitesi gösterimini açar/kapatır
  static Future<void> setShowUserActivity(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyShowUserActivity, enabled);
  }

  /// Gerçek zamanlı senkronizasyonun açık olup olmadığını döndürür
  static Future<bool> getEnableRealTimeSync() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyEnableRealTimeSync) ?? true;
  }

  /// Gerçek zamanlı senkronizasyonu açar/kapatır
  static Future<void> setEnableRealTimeSync(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyEnableRealTimeSync, enabled);
  }

  /// Canvas kalite seviyesini döndürür (0: Düşük, 1: Orta, 2: Yüksek)
  static Future<int> getCanvasQuality() async {
    final prefs = await _preferences;
    return prefs.getInt(_keyCanvasQuality) ?? 1; // Varsayılan: Orta
  }

  /// Canvas kalite seviyesini ayarlar
  static Future<void> setCanvasQuality(int quality) async {
    final prefs = await _preferences;
    await prefs.setInt(_keyCanvasQuality, quality.clamp(0, 2));
  }

  // ─── PERFORMANCE PREFERENCES ───────────────────────────────────────────────

  /// Maksimum sync latency'sini döndürür (ms)
  static Future<int> getMaxSyncLatency() async {
    final prefs = await _preferences;
    return prefs.getInt(_keyMaxSyncLatency) ?? 100; // Varsayılan: 100ms
  }

  /// Maksimum sync latency'sini ayarlar
  static Future<void> setMaxSyncLatency(int latencyMs) async {
    final prefs = await _preferences;
    await prefs.setInt(_keyMaxSyncLatency, latencyMs.clamp(50, 1000));
  }

  /// Bandwidth optimizasyonunun açık olup olmadığını döndürür
  static Future<bool> getBandwidthOptimization() async {
    final prefs = await _preferences;
    return prefs.getBool(_keyBandwidthOptimization) ?? true;
  }

  /// Bandwidth optimizasyonunu açar/kapatır
  static Future<void> setBandwidthOptimization(bool enabled) async {
    final prefs = await _preferences;
    await prefs.setBool(_keyBandwidthOptimization, enabled);
  }

  // ─── BULK OPERATIONS ───────────────────────────────────────────────────────

  /// Tüm team collaboration preferences'ları döndürür
  static Future<Map<String, dynamic>> getAllPreferences() async {
    return {
      'notificationsEnabled': await getNotificationsEnabled(),
      'inAppNotifications': await getInAppNotificationsEnabled(),
      'soundNotifications': await getSoundNotificationsEnabled(),
      'vibrationNotifications': await getVibrationNotificationsEnabled(),
      'quietHoursStart': await getQuietHoursStart(),
      'quietHoursEnd': await getQuietHoursEnd(),
      'enabledNotificationTypes': (await getEnabledNotificationTypes())
          .map((type) => type.name)
          .toList(),
      'autoJoinCalls': await getAutoJoinCalls(),
      'showUserActivity': await getShowUserActivity(),
      'enableRealTimeSync': await getEnableRealTimeSync(),
      'canvasQuality': await getCanvasQuality(),
      'maxSyncLatency': await getMaxSyncLatency(),
      'bandwidthOptimization': await getBandwidthOptimization(),
    };
  }

  /// Tüm team collaboration preferences'ları sıfırlar
  static Future<void> resetAllPreferences() async {
    final prefs = await _preferences;
    
    final keysToRemove = [
      _keyNotificationsEnabled,
      _keyInAppNotifications,
      _keySoundNotifications,
      _keyVibrationNotifications,
      _keyQuietHoursStart,
      _keyQuietHoursEnd,
      _keyNotificationTypes,
      _keyAutoJoinCalls,
      _keyShowUserActivity,
      _keyEnableRealTimeSync,
      _keyCanvasQuality,
      _keyMaxSyncLatency,
      _keyBandwidthOptimization,
    ];
    
    for (final key in keysToRemove) {
      await prefs.remove(key);
    }
  }

  /// Preferences'ları export eder (backup için)
  static Future<Map<String, dynamic>> exportPreferences() async {
    final preferences = await getAllPreferences();
    return {
      'version': '1.0.0',
      'timestamp': DateTime.now().toIso8601String(),
      'preferences': preferences,
    };
  }

  /// Preferences'ları import eder (restore için)
  static Future<bool> importPreferences(Map<String, dynamic> data) async {
    try {
      final preferences = data['preferences'] as Map<String, dynamic>?;
      if (preferences == null) return false;

      // Notification preferences
      if (preferences.containsKey('notificationsEnabled')) {
        await setNotificationsEnabled(preferences['notificationsEnabled'] as bool);
      }
      
      if (preferences.containsKey('inAppNotifications')) {
        await setInAppNotificationsEnabled(preferences['inAppNotifications'] as bool);
      }
      
      if (preferences.containsKey('soundNotifications')) {
        await setSoundNotificationsEnabled(preferences['soundNotifications'] as bool);
      }
      
      if (preferences.containsKey('vibrationNotifications')) {
        await setVibrationNotificationsEnabled(preferences['vibrationNotifications'] as bool);
      }

      // Quiet hours
      if (preferences.containsKey('quietHoursStart')) {
        await setQuietHoursStart(preferences['quietHoursStart'] as String?);
      }
      
      if (preferences.containsKey('quietHoursEnd')) {
        await setQuietHoursEnd(preferences['quietHoursEnd'] as String?);
      }

      // Notification types
      if (preferences.containsKey('enabledNotificationTypes')) {
        final typeNames = preferences['enabledNotificationTypes'] as List<dynamic>;
        final types = typeNames
            .cast<String>()
            .map((name) => NotificationType.values
                .where((type) => type.name == name)
                .firstOrNull)
            .where((type) => type != null)
            .cast<NotificationType>()
            .toSet();
        await setEnabledNotificationTypes(types);
      }

      // UI preferences
      if (preferences.containsKey('autoJoinCalls')) {
        await setAutoJoinCalls(preferences['autoJoinCalls'] as bool);
      }
      
      if (preferences.containsKey('showUserActivity')) {
        await setShowUserActivity(preferences['showUserActivity'] as bool);
      }
      
      if (preferences.containsKey('enableRealTimeSync')) {
        await setEnableRealTimeSync(preferences['enableRealTimeSync'] as bool);
      }
      
      if (preferences.containsKey('canvasQuality')) {
        await setCanvasQuality(preferences['canvasQuality'] as int);
      }

      // Performance preferences
      if (preferences.containsKey('maxSyncLatency')) {
        await setMaxSyncLatency(preferences['maxSyncLatency'] as int);
      }
      
      if (preferences.containsKey('bandwidthOptimization')) {
        await setBandwidthOptimization(preferences['bandwidthOptimization'] as bool);
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Canvas kalite seviyesini string'e çevirir
  static String getCanvasQualityLabel(int quality) {
    switch (quality) {
      case 0:
        return 'Düşük';
      case 1:
        return 'Orta';
      case 2:
        return 'Yüksek';
      default:
        return 'Bilinmeyen';
    }
  }

  /// Sync latency'sini string'e çevirir
  static String getSyncLatencyLabel(int latencyMs) {
    if (latencyMs <= 50) {
      return 'Çok Hızlı (${latencyMs}ms)';
    } else if (latencyMs <= 100) {
      return 'Hızlı (${latencyMs}ms)';
    } else if (latencyMs <= 200) {
      return 'Normal (${latencyMs}ms)';
    } else {
      return 'Yavaş (${latencyMs}ms)';
    }
  }

  /// Debug bilgilerini getirir
  static Future<Map<String, dynamic>> getDebugInfo() async {
    final prefs = await _preferences;
    final allKeys = prefs.getKeys().where((key) => key.startsWith(_keyPrefix));
    
    return {
      'totalKeys': allKeys.length,
      'keys': allKeys.toList(),
      'preferences': await getAllPreferences(),
    };
  }
}