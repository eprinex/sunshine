import 'backup_enums.dart';

class ChangedItem {
  final DataType dataType;
  final String itemId;
  final ChangeType changeType;
  final DateTime timestamp;

  const ChangedItem({
    required this.dataType,
    required this.itemId,
    required this.changeType,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'dataType': dataType.name,
        'itemId': itemId,
        'changeType': changeType.name,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ChangedItem.fromJson(Map<String, dynamic> json) => ChangedItem(
        dataType: DataType.values.firstWhere((e) => e.name == json['dataType']),
        itemId: json['itemId'] as String,
        changeType: ChangeType.values.firstWhere((e) => e.name == json['changeType']),
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}
