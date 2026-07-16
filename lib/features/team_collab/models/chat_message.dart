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

/// Sohbette # ile etiketlenen klasör / proje (resim, kanvas, PDF).
/// Dokunulunca ilgili öğeye gidilir.
class ChatFileTag {
  final String itemId;
  final String? projectId;
  final String name;

  /// folder | image | canvas | canvas3d | pdf
  final String type;
  final String? imagePath;

  const ChatFileTag({
    required this.itemId,
    this.projectId,
    required this.name,
    required this.type,
    this.imagePath,
  });

  factory ChatFileTag.fromMap(Map<String, dynamic> map) {
    return ChatFileTag(
      itemId: map['itemId'] as String? ?? '',
      projectId: map['projectId'] as String?,
      name: map['name'] as String? ?? '',
      type: map['type'] as String? ?? 'folder',
      imagePath: map['imagePath'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        if (projectId != null) 'projectId': projectId,
        'name': name,
        'type': type,
        if (imagePath != null) 'imagePath': imagePath,
      };

  bool get isFolder => type == 'folder';
  bool get isProject => !isFolder;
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
  final List<ChatFileTag> fileTags;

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
    this.fileTags = const [],
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawMentions = data['mentions'] as List<dynamic>? ?? [];
    final rawFileTags = data['fileTags'] as List<dynamic>? ?? [];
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
      fileTags: rawFileTags
          .whereType<Map>()
          .map((m) => ChatFileTag.fromMap(Map<String, dynamic>.from(m)))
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
        if (fileTags.isNotEmpty)
          'fileTags': fileTags.map((t) => t.toMap()).toList(),
      };
}
