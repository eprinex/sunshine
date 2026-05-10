import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Local Sync Storage Service
/// 
/// Tracks sync status for local data
class LocalSyncStorageService {
  static const String _syncStatusPrefix = 'sync_status_';
  static const String _lastSyncTimeKey = 'last_sync_time';
  static const String _pendingChangesKey = 'pending_changes';
  
  /// Mark item as synced
  Future<void> markAsSynced(String dataType, String dataId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_syncStatusPrefix${dataType}_$dataId';
    await prefs.setString(key, json.encode({
      'synced': true,
      'timestamp': DateTime.now().toIso8601String(),
    }));
  }
  
  /// Mark item as unsynced
  Future<void> markAsUnsynced(String dataType, String dataId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_syncStatusPrefix${dataType}_$dataId';
    await prefs.setString(key, json.encode({
      'synced': false,
      'timestamp': DateTime.now().toIso8601String(),
    }));
  }
  
  /// Check if item is synced
  Future<bool> isSynced(String dataType, String dataId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_syncStatusPrefix${dataType}_$dataId';
    final value = prefs.getString(key);
    if (value == null) return false;
    
    final data = json.decode(value) as Map<String, dynamic>;
    return data['synced'] as bool? ?? false;
  }
  
  /// Get all unsynced items
  Future<List<String>> getUnsyncedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    final unsyncedKeys = <String>[];
    
    for (final key in keys) {
      if (key.startsWith(_syncStatusPrefix)) {
        final value = prefs.getString(key);
        if (value != null) {
          final data = json.decode(value) as Map<String, dynamic>;
          if (!(data['synced'] as bool? ?? false)) {
            unsyncedKeys.add(key.replaceFirst(_syncStatusPrefix, ''));
          }
        }
      }
    }
    
    return unsyncedKeys;
  }
  
  /// Save last sync time
  Future<void> saveLastSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncTimeKey, time.toIso8601String());
  }
  
  /// Get last sync time
  Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_lastSyncTimeKey);
    if (value == null) return null;
    return DateTime.parse(value);
  }
  
  /// Save pending changes count
  Future<void> savePendingChangesCount(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pendingChangesKey, count);
  }
  
  /// Get pending changes count
  Future<int> getPendingChangesCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_pendingChangesKey) ?? 0;
  }
  
  /// Clear all sync status
  Future<void> clearAllSyncStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    for (final key in keys) {
      if (key.startsWith(_syncStatusPrefix)) {
        await prefs.remove(key);
      }
    }
  }
}
