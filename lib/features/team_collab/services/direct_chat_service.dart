import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_chat_request.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_service.dart';

class DirectChatService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _teamService = TeamService();

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference _requestsRef(String teamId) => _firestore
      .collection('teams')
      .doc(teamId)
      .collection('dm_requests');

  CollectionReference _conversationsRef(String teamId) => _firestore
      .collection('teams')
      .doc(teamId)
      .collection('dm_conversations');

  CollectionReference _messagesRef(String teamId, String conversationId) =>
      _conversationsRef(teamId).doc(conversationId).collection('messages');

  Future<bool> _areBothTeamMembers(String teamId, String uidA, String uidB) async {
    final team = await _teamService.getTeam(teamId);
    if (team == null) return false;
    return team.isMember(uidA) && team.isMember(uidB);
  }

  Stream<List<DmChatRequest>> watchIncomingRequests(String teamId) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();

    return _requestsRef(teamId)
        .where('toUserId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => DmChatRequest.fromFirestore(d))
            .where((r) => r.isPending)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  Stream<List<DmChatRequest>> watchOutgoingRequests(String teamId) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();

    return _requestsRef(teamId)
        .where('fromUserId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => DmChatRequest.fromFirestore(d))
            .where((r) => r.isPending)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  Stream<List<DmConversation>> watchConversations(String teamId) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();

    return _conversationsRef(teamId)
        .where('participantIds', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final list =
              snap.docs.map((d) => DmConversation.fromFirestore(d)).toList();
          list.sort((a, b) {
            final aTime = a.lastMessageAt ?? a.createdAt;
            final bTime = b.lastMessageAt ?? b.createdAt;
            return bTime.compareTo(aTime);
          });
          return list;
        });
  }

  Stream<List<ChatMessage>> watchMessages(
    String teamId,
    String conversationId, {
    int limit = 50,
  }) {
    return _messagesRef(teamId, conversationId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ChatMessage.fromFirestore(d)).toList());
  }

  Future<UserProfile?> searchTeammateByUsername(
    String teamId,
    String usernameQuery,
  ) async {
    final uid = _uid;
    if (uid == null) return null;

    final profile = await UserProfileService.findByUsername(usernameQuery);
    if (profile == null) return null;
    if (profile.uid == uid) return null;

    final team = await _teamService.getTeam(teamId);
    if (team == null || !team.isMember(profile.uid)) return null;

    return profile;
  }

  Future<String?> sendChatRequest(String teamId, String targetUserId) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';
    if (user.uid == targetUserId) return 'Kendinize istek gönderemezsiniz';

    final myUsername = await UserProfileService.getCurrentUsername();
    if (myUsername == null) {
      return 'Önce profilinizden kullanıcı adı belirleyin';
    }

    final targetUsername = await UserProfileService.getUsername(targetUserId);
    if (targetUsername == null) {
      return 'Bu kullanıcının henüz kullanıcı adı yok';
    }

    if (!await _areBothTeamMembers(teamId, user.uid, targetUserId)) {
      return 'Yalnızca aynı takımdaki üyelere istek gönderebilirsiniz';
    }

    final conversationId =
        DmConversation.conversationIdFor(user.uid, targetUserId);
    final existingConv =
        await _conversationsRef(teamId).doc(conversationId).get();
    if (existingConv.exists) {
      return 'Bu kullanıcıyla zaten sohbetiniz var';
    }

    final existingReq = await _requestsRef(teamId)
        .where('fromUserId', isEqualTo: user.uid)
        .where('toUserId', isEqualTo: targetUserId)
        .where('status', isEqualTo: DmRequestStatus.pending.name)
        .limit(1)
        .get();
    if (existingReq.docs.isNotEmpty) {
      return 'Bekleyen bir isteğiniz zaten var';
    }

    final reverseReq = await _requestsRef(teamId)
        .where('fromUserId', isEqualTo: targetUserId)
        .where('toUserId', isEqualTo: user.uid)
        .where('status', isEqualTo: DmRequestStatus.pending.name)
        .limit(1)
        .get();
    if (reverseReq.docs.isNotEmpty) {
      return 'Karşı taraf size zaten istek göndermiş — gelen isteklerden kabul edin';
    }

    final targetUserDoc =
        await _firestore.collection('users').doc(targetUserId).get();
    final targetData = targetUserDoc.data() ?? {};

    await _requestsRef(teamId).add({
      'teamId': teamId,
      'fromUserId': user.uid,
      'toUserId': targetUserId,
      'fromDisplayName': user.displayName ?? 'Bilinmeyen',
      'toDisplayName': targetData['displayName'] ?? '',
      'fromUsername': myUsername,
      'toUsername': targetData['username'],
      'status': DmRequestStatus.pending.name,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return null;
  }

  Future<String?> acceptRequest(String teamId, DmChatRequest request) async {
    final uid = _uid;
    if (uid == null) return 'Giriş yapılmamış';
    if (request.toUserId != uid) return 'Bu isteği kabul edemezsiniz';

    final conversationId = DmConversation.conversationIdFor(
      request.fromUserId,
      request.toUserId,
    );

    await _firestore.runTransaction((tx) async {
      final reqRef = _requestsRef(teamId).doc(request.id);
      tx.update(reqRef, {
        'status': DmRequestStatus.accepted.name,
        'respondedAt': FieldValue.serverTimestamp(),
      });

      final convRef = _conversationsRef(teamId).doc(conversationId);
      tx.set(convRef, {
        'teamId': teamId,
        'participantIds': [request.fromUserId, request.toUserId],
        'participantNames': {
          request.fromUserId: request.fromDisplayName,
          request.toUserId: request.toDisplayName,
        },
        'participantUsernames': {
          request.fromUserId: request.fromUsername,
          request.toUserId: request.toUsername,
        },
        'lastMessage': null,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });

    return null;
  }

  Future<void> declineRequest(String teamId, String requestId) async {
    await _requestsRef(teamId).doc(requestId).update({
      'status': DmRequestStatus.declined.name,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendTextMessage(
    String teamId,
    String conversationId,
    String text, {
    List<ChatFileTag> fileTags = const [],
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');

    // Firestore request.auth için token'ı taze tut
    await user.getIdToken(true);

    final messagesRef = _firestore
        .collection('teams')
        .doc(teamId)
        .collection('dm_conversations')
        .doc(conversationId)
        .collection('messages');

    await messagesRef.add({
      'senderId': user.uid,
      'senderName': user.displayName ?? 'Bilinmeyen',
      'senderPhotoUrl': user.photoURL,
      'text': text,
      'type': ChatMessageType.text.name,
      'createdAt': FieldValue.serverTimestamp(),
      if (fileTags.isNotEmpty)
        'fileTags': fileTags.map((t) => t.toMap()).toList(),
    });

    await _firestore
        .collection('teams')
        .doc(teamId)
        .collection('dm_conversations')
        .doc(conversationId)
        .update({
      'lastMessage': text,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
  }
}
