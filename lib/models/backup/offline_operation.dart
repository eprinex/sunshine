import 'backup_enums.dart';

class OfflineOperation {
  final String id;
  final OperationType type;
  final DataType dataType;
  final Map<String, dynamic> data;
  final DateTime timestamp;

  const OfflineOperation({
    required this.id,
    required this.type,
    required this.dataType,
    required this.data,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'dataType': dataType.name,
        'data': data,
        'timestamp': timestamp.toIso8601String(),
      };

  factory OfflineOperation.fromJson(Map<String, dynamic> json) => OfflineOperation(
        id: json['id'] as String,
        type: OperationType.values.firstWhere((e) => e.name == json['type']),
        dataType: DataType.values.firstWhere((e) => e.name == json['dataType']),
        data: json['data'] as Map<String, dynamic>,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}
