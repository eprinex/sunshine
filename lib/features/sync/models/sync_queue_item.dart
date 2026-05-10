/// Sync Operation Type
enum SyncOperation { create, update, delete }

/// Sync Queue Item
class SyncQueueItem {
  final String id;
  final String dataType;
  final String dataId;
  final DateTime queuedAt;
  final int retryCount;
  final SyncOperation operation;

  const SyncQueueItem({
    required this.id,
    required this.dataType,
    required this.dataId,
    required this.queuedAt,
    required this.retryCount,
    required this.operation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'dataType': dataType,
        'dataId': dataId,
        'queuedAt': queuedAt.toIso8601String(),
        'retryCount': retryCount,
        'operation': operation.name,
      };

  factory SyncQueueItem.fromJson(Map<String, dynamic> json) => SyncQueueItem(
        id: json['id'] as String,
        dataType: json['dataType'] as String,
        dataId: json['dataId'] as String,
        queuedAt: DateTime.parse(json['queuedAt'] as String),
        retryCount: json['retryCount'] as int,
        operation: SyncOperation.values.firstWhere(
          (e) => e.name == json['operation'],
        ),
      );
}
