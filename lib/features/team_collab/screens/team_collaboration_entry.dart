import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_dm_chat_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_home_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_list_screen.dart';
import 'package:sunshine_life_hub/services/notifications/notification_router.dart';

/// Entry for `/team-collaboration` — list or deep-link into a team chat.
class TeamCollaborationEntry extends ConsumerStatefulWidget {
  final String? teamId;
  final String? tab;
  final String? conversationId;
  final String? folderId;

  const TeamCollaborationEntry({
    super.key,
    this.teamId,
    this.tab,
    this.conversationId,
    this.folderId,
  });

  @override
  ConsumerState<TeamCollaborationEntry> createState() =>
      _TeamCollaborationEntryState();
}

class _TeamCollaborationEntryState extends ConsumerState<TeamCollaborationEntry> {
  bool _openedDm = false;

  @override
  void initState() {
    super.initState();
    final conversationId = widget.conversationId;
    if (widget.teamId != null && conversationId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDm(conversationId));
    }
  }

  Future<void> _openDm(String conversationId) async {
    if (_openedDm || widget.teamId == null) return;
    _openedDm = true;

    final teamId = widget.teamId!;
    await _ensureTeamSelected(teamId);
    if (!mounted) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('teams')
          .doc(teamId)
          .collection('dm_conversations')
          .doc(conversationId)
          .get();
      if (doc.exists && mounted) {
        final conversation = DmConversation.fromFirestore(doc);
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TeamDmChatScreen(
              teamId: teamId,
              conversation: conversation,
            ),
          ),
        );
      }
    } catch (_) {}

    // Temiz liste rotası — teamId ile go() hub stack'ini silip siyah ekrana yol açabiliyordu
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/team-collaboration');
    }
  }

  Future<void> _ensureTeamSelected(String teamId) async {
    Team? team;
    for (var i = 0; i < 25; i++) {
      team = ref
          .read(teamControllerProvider)
          .teams
          .where((t) => t.id == teamId)
          .firstOrNull;
      if (team != null) break;
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (team != null) {
      ref.read(teamControllerProvider.notifier).selectTeam(team);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamId = widget.teamId;
    if (teamId == null) {
      return const TeamListScreen();
    }

    return TeamHomeScreen(
      teamId: teamId,
      initialTabIndex: NotificationRouter.tabIndexFromName(widget.tab),
      showBackToTeamList: true,
      initialFolderId: widget.folderId,
    );
  }
}
