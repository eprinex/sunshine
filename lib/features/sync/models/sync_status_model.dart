/// Sync Status Type
enum SyncStatusType { idle, syncing, success, error }

/// Sync Status Model
class SyncStatusModel {
  final SyncStatusType type;
  final String? message;
  final DateTime timestamp;
  final double? progress;

  const SyncStatusModel({
    required this.type,
    this.message,
    required this.timestamp,
    this.progress,
  });
}
