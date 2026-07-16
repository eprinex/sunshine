import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';

class TeamChatService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  CollectionReference _chatRef(String teamId) =>
      _firestore.collection('teams/$teamId/chat');

  Stream<List<ChatMessage>> watchMessages(String teamId, {int limit = 50}) {
    return _chatRef(teamId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ChatMessage.fromFirestore(d)).toList());
  }

  Future<void> sendTextMessage(
    String teamId,
    String text, {
    List<ChatMention> mentions = const [],
    List<ChatFileTag> fileTags = const [],
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');
    await _chatRef(teamId).add({
      'senderId': user.uid,
      'senderName': user.displayName ?? 'Bilinmeyen',
      'senderPhotoUrl': user.photoURL,
      'text': text,
      'type': ChatMessageType.text.name,
      'createdAt': FieldValue.serverTimestamp(),
      if (mentions.isNotEmpty)
        'mentions': mentions.map((m) => m.toMap()).toList(),
      if (fileTags.isNotEmpty)
        'fileTags': fileTags.map((t) => t.toMap()).toList(),
    });
  }

  Future<void> sendImageMessage(String teamId, String imageUrl) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');
    await _chatRef(teamId).add({
      'senderId': user.uid,
      'senderName': user.displayName ?? 'Bilinmeyen',
      'senderPhotoUrl': user.photoURL,
      'imageUrl': imageUrl,
      'type': ChatMessageType.image.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
