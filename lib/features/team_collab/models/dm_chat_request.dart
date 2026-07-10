import 'package:cloud_firestore/cloud_firestore.dart';

enum DmRequestStatus { pending, accepted, declined }

class DmChatRequest {
  final String id;
  final String teamId;
  final String fromUserId;
  final String toUserId;
  final String fromDisplayName;
  final String toDisplayName;
  final String? fromUsername;
  final String? toUsername;
  final DmRequestStatus status;
  final DateTime createdAt;

  const DmChatRequest({
    required this.id,
    required this.teamId,
    required this.fromUserId,
    required this.toUserId,
    required this.fromDisplayName,
    required this.toDisplayName,
    this.fromUsername,
    this.toUsername,
    required this.status,
    required this.createdAt,
  });

  bool get isPending => status == DmRequestStatus.pending;

  factory DmChatRequest.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DmChatRequest(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      fromUserId: data['fromUserId'] ?? '',
      toUserId: data['toUserId'] ?? '',
      fromDisplayName: data['fromDisplayName'] ?? '',
      toDisplayName: data['toDisplayName'] ?? '',
      fromUsername: data['fromUsername'],
      toUsername: data['toUsername'],
      status: DmRequestStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => DmRequestStatus.pending,
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'teamId': teamId,
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'fromDisplayName': fromDisplayName,
        'toDisplayName': toDisplayName,
        if (fromUsername != null) 'fromUsername': fromUsername,
        if (toUsername != null) 'toUsername': toUsername,
        'status': status.name,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
