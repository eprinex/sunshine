import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/models/backup/offline_operation.dart';

class OfflineQueueManager {
  static const String _queueKey = 'backup_offline_queue';

  final SharedPreferences _prefs;

  OfflineQueueManager(this._prefs);

  /// Add operation to offline queue
  Future<void> enqueue(OfflineOperation operation) async {
    final queue = await getQueue();
    queue.add(operation);

    final jsonList = queue.map((op) => op.toJson()).toList();
    await _prefs.setString(_queueKey, jsonEncode(jsonList));
  }

  /// Get all queued operations
  Future<List<OfflineOperation>> getQueue() async {
    final jsonString = _prefs.getString(_queueKey);
    if (jsonString == null) return [];

    try {
      final jsonList = jsonDecode(jsonString) as List<dynamic>;
      return jsonList.map((json) => OfflineOperation.fromJson(json as Map<String, dynamic>)).toList();
    } catch (e) {
      return [];
    }
  }

  /// Remove operation from queue
  Future<void> dequeue(String operationId) async {
    final queue = await getQueue();
    queue.removeWhere((op) => op.id == operationId);

    final jsonList = queue.map((op) => op.toJson()).toList();
    await _prefs.setString(_queueKey, jsonEncode(jsonList));
  }

  /// Clear entire queue
  Future<void> clearQueue() async {
    await _prefs.remove(_queueKey);
  }

  /// Check if queue is empty
  Future<bool> isEmpty() async {
    final queue = await getQueue();
    return queue.isEmpty;
  }
}
