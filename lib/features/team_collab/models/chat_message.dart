import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatMessageType { text, image }

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String? senderPhotoUrl;
  final String? text;
  final String? imageUrl;
  final ChatMessageType type;
  final DateTime createdAt;
  final bool isAdminSupport;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.senderPhotoUrl,
    this.text,
    this.imageUrl,
    required this.type,
    required this.createdAt,
    this.isAdminSupport = false,
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChatMessage(
      id: doc.id,
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      senderPhotoUrl: data['senderPhotoUrl'],
      text: data['text'],
      imageUrl: data['imageUrl'],
      type: ChatMessageType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => ChatMessageType.text,
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isAdminSupport: data['isAdminSupport'] == true,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'senderId': senderId,
        'senderName': senderName,
        'senderPhotoUrl': senderPhotoUrl,
        'text': text,
        'imageUrl': imageUrl,
        'type': type.name,
        'createdAt': FieldValue.serverTimestamp(),
        if (isAdminSupport) 'isAdminSupport': true,
      };
}
