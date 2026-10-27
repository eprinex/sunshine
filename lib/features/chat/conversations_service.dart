import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/direct_chat_service.dart';

enum ConversationKind { teamChat, directMessage }

class ConversationEntry {
  final ConversationKind kind;
  final String teamId;
  final String teamName;
  final String title;
  final String? subtitle;
  final String? lastMessage;
  final DateTime? lastAt;
  final DmConversation? dm;

  const ConversationEntry({
    required this.kind,
    required this.teamId,
    required this.teamName,
    required this.title,
    this.subtitle,
    this.lastMessage,
    this.lastAt,
    this.dm,
  });
}

class ConversationsService {
  ConversationsService({
    FirebaseFirestore? firestore,
    DirectChatService? directChatService,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _dm = directChatService ?? DirectChatService();

  final FirebaseFirestore _db;
  final DirectChatService _dm;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  /// One-shot load of team chats + all DMs across memberships.
  Future<List<ConversationEntry>> loadAll(List<Team> teams) async {
    final uid = _uid;
    if (uid == null) return const [];

    final entries = <ConversationEntry>[];

    for (final team in teams) {
      entries.add(
        ConversationEntry(
          kind: ConversationKind.teamChat,
          teamId: team.id,
          teamName: team.name,
          title: team.name,
          subtitle: 'Takım sohbeti',
          lastMessage: null,
          lastAt: team.createdAt,
        ),
      );

      try {
        final snap = await _db
            .collection('teams')
            .doc(team.id)
            .collection('dm_conversations')
            .where('participantIds', arrayContains: uid)
            .get();

        for (final doc in snap.docs) {
          final conv = DmConversation.fromFirestore(doc);
          entries.add(
            ConversationEntry(
              kind: ConversationKind.directMessage,
              teamId: team.id,
              teamName: team.name,
              title: conv.otherDisplayName(uid),
              subtitle: conv.otherUsername(uid) != null
                  ? '@${conv.otherUsername(uid)} · ${team.name}'
                  : team.name,
              lastMessage: conv.lastMessage,
              lastAt: conv.lastMessageAt ?? conv.createdAt,
              dm: conv,
            ),
          );
        }
      } catch (_) {}
    }

    entries.sort((a, b) {
      final aTime = a.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return entries;
  }

  /// Refresh when any team's DM collection changes.
  Stream<List<ConversationEntry>> watchAll(List<Team> teams) {
    if (teams.isEmpty) {
      return Stream.value(const []);
    }
    final uid = _uid;
    if (uid == null) {
      return Stream.value(const []);
    }

    late StreamController<List<ConversationEntry>> controller;
    final subs = <StreamSubscription>[];

    Future<void> emit() async {
      if (controller.isClosed) return;
      controller.add(await loadAll(teams));
    }

    controller = StreamController<List<ConversationEntry>>(
      onListen: () {
        emit();
        for (final team in teams) {
          subs.add(
            _db
                .collection('teams')
                .doc(team.id)
                .collection('dm_conversations')
                .where('participantIds', arrayContains: uid)
                .snapshots()
                .listen((_) => emit(), onError: (_) {}),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        subs.clear();
      },
    );

    return controller.stream;
  }

  Future<({String teamId, DmConversation conversation})?> findExistingDm(
    List<Team> teams,
    String otherUid,
  ) async {
    final uid = _uid;
    if (uid == null) return null;
    final conversationId = DmConversation.conversationIdFor(uid, otherUid);

    for (final team in teams) {
      if (!team.isMember(otherUid)) continue;
      try {
        final doc = await _db
            .collection('teams')
            .doc(team.id)
            .collection('dm_conversations')
            .doc(conversationId)
            .get();
        if (doc.exists) {
          return (
            teamId: team.id,
            conversation: DmConversation.fromFirestore(doc),
          );
        }
      } catch (_) {}
    }
    return null;
  }

  List<Team> sharedTeams(List<Team> teams, String otherUid) {
    return teams.where((t) => t.isMember(otherUid)).toList();
  }

  Future<String?> sendChatRequest(String teamId, String targetUserId) {
    return _dm.sendChatRequest(teamId, targetUserId);
  }
}
