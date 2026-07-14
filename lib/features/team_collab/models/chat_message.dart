import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatMessageType { text, image }

/// Sohbet @etiket: user | everyone | captains | seniors
class ChatMention {
  final String type;
  final String? uid;
  final String? display;

  const ChatMention({
    required this.type,
    this.uid,
    this.display,
  });

  factory ChatMention.fromMap(Map<String, dynamic> map) {
    return ChatMention(
      type: map['type'] as String? ?? 'user',
      uid: map['uid'] as String?,
      display: map['display'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type,
        if (uid != null) 'uid': uid,
        if (display != null) 'display': display,
      };

  bool get isUser => type == 'user';
  bool get isEveryone => type == 'everyone';
  bool get isCaptains => type == 'captains';
  bool get isSeniors => type == 'seniors';
}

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
  final List<ChatMention> mentions;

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
    this.mentions = const [],
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawMentions = data['mentions'] as List<dynamic>? ?? [];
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
      mentions: rawMentions
          .whereType<Map>()
          .map((m) => ChatMention.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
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
        if (mentions.isNotEmpty)
          'mentions': mentions.map((m) => m.toMap()).toList(),
      };
}
