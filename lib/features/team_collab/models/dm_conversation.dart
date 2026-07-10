import 'package:cloud_firestore/cloud_firestore.dart';

class DmConversation {
  final String id;
  final String teamId;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final Map<String, String?> participantUsernames;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  const DmConversation({
    required this.id,
    required this.teamId,
    required this.participantIds,
    required this.participantNames,
    required this.participantUsernames,
    this.lastMessage,
    this.lastMessageAt,
    required this.createdAt,
  });

  String otherUserId(String myUid) =>
      participantIds.firstWhere((id) => id != myUid, orElse: () => myUid);

  String otherDisplayName(String myUid) {
    final otherId = otherUserId(myUid);
    return participantNames[otherId] ?? 'Kullanıcı';
  }

  String? otherUsername(String myUid) {
    final otherId = otherUserId(myUid);
    return participantUsernames[otherId];
  }

  factory DmConversation.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DmConversation(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      participantIds: List<String>.from(data['participantIds'] ?? []),
      participantNames: Map<String, String>.from(data['participantNames'] ?? {}),
      participantUsernames:
          Map<String, String?>.from(data['participantUsernames'] ?? {}),
      lastMessage: data['lastMessage'],
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  static String conversationIdFor(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }
}
