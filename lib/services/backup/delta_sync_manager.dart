import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/models/backup/changed_item.dart';

class DeltaSyncManager {
  static const String _changedItemsKey = 'backup_changed_items';
  static const String _lastSyncTimeKey = 'backup_last_sync_time';

  final SharedPreferences _prefs;

  DeltaSyncManager(this._prefs);

  /// Mark data as changed
  Future<void> markChanged({
    required DataType dataType,
    required String itemId,
    ChangeType changeType = ChangeType.updated,
  }) async {
    final changedItems = await getChangedItems();

    // Remove existing entry for this item if any
    changedItems.removeWhere((item) => item.dataType == dataType && item.itemId == itemId);

    // Add new changed item
    changedItems.add(ChangedItem(
      dataType: dataType,
      itemId: itemId,
      changeType: changeType,
      timestamp: DateTime.now(),
    ));

    // Save to preferences
    final jsonList = changedItems.map((item) => item.toJson()).toList();
    await _prefs.setString(_changedItemsKey, jsonEncode(jsonList));
  }

  /// Get all changed items
  Future<Set<ChangedItem>> getChangedItems() async {
    final jsonString = _prefs.getString(_changedItemsKey);
    if (jsonString == null) return {};

    try {
      final jsonList = jsonDecode(jsonString) as List<dynamic>;
      return jsonList.map((json) => ChangedItem.fromJson(json as Map<String, dynamic>)).toSet();
    } catch (e) {
      return {};
    }
  }

  /// Clear all changes (after successful backup)
  Future<void> clearChanges() async {
    await _prefs.remove(_changedItemsKey);
  }

  /// Update last sync time
  Future<void> updateLastSyncTime(DateTime time) async {
    await _prefs.setString(_lastSyncTimeKey, time.toIso8601String());
  }

  /// Get last sync time
  Future<DateTime?> getLastSyncTime() async {
    final timeString = _prefs.getString(_lastSyncTimeKey);
    if (timeString == null) return null;

    try {
      return DateTime.parse(timeString);
    } catch (e) {
      return null;
    }
  }
}
