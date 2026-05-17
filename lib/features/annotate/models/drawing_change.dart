enum ChangeType {
  add,
  update,
  delete,
  freeze,
  unfreeze,
}

class DrawingChange {
  final String id;
  final String drawingId;
  final String userId;
  final ChangeType type;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final String? parentChangeId;

  const DrawingChange({
    required this.id,
    required this.drawingId,
    required this.userId,
    required this.type,
    required this.data,
    required this.timestamp,
    this.parentChangeId,
  });

  factory DrawingChange.fromMap(Map<String, dynamic> map) {
    return DrawingChange(
      id: map['id'] ?? '',
      drawingId: map['drawingId'] ?? '',
      userId: map['userId'] ?? '',
      type: ChangeType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => ChangeType.update,
      ),
      data: map['data'] ?? {},
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      parentChangeId: map['parentChangeId'],
    );
  }

  factory DrawingChange.fromJson(Map<String, dynamic> json) {
    return DrawingChange.fromMap(json);
  }

  factory DrawingChange.fromRealtimeDb(String id, Map<dynamic, dynamic> data) {
    return DrawingChange(
      id: id,
      drawingId: data['drawingId']?.toString() ?? '',
      userId: data['userId']?.toString() ?? '',
      type: ChangeType.values.firstWhere(
        (e) => e.name == data['type']?.toString(),
        orElse: () => ChangeType.update,
      ),
      data: data['data'] != null
          ? Map<String, dynamic>.from(data['data'])
          : {},
      timestamp: data['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['timestamp'])
          : DateTime.now(),
      parentChangeId: data['parentChangeId']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'drawingId': drawingId,
      'userId': userId,
      'type': type.name,
      'data': data,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'parentChangeId': parentChangeId,
    };
  }

  Map<String, dynamic> toRealtimeDb() {
    return {
      'drawingId': drawingId,
      'userId': userId,
      'type': type.name,
      'data': data,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'parentChangeId': parentChangeId,
    };
  }
}
