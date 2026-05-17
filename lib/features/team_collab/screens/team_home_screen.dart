import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_folder_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_chat_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_members_screen.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/video_call_screen.dart';

class TeamHomeScreen extends ConsumerStatefulWidget {
  final String teamId;
  const TeamHomeScreen({super.key, required this.teamId});

  @override
  ConsumerState<TeamHomeScreen> createState() => _TeamHomeScreenState();
}

class _TeamHomeScreenState extends ConsumerState<TeamHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final teamState = ref.read(teamControllerProvider);
      if (teamState.activeTeam?.id != widget.teamId) {
        final team =
            teamState.teams.where((t) => t.id == widget.teamId).firstOrNull;
        if (team != null) {
          ref.read(teamControllerProvider.notifier).selectTeam(team);
        }
      }
      ref.read(teamFolderControllerProvider.notifier).watchTeamFolders(widget.teamId);
      ref.read(teamChatControllerProvider.notifier).watchMessages(widget.teamId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamState = ref.watch(teamControllerProvider);
    final team = teamState.activeTeam;

    if (team == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(team.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.video_call_rounded),
            tooltip: 'Video Konferans',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VideoCallScreen(teamId: widget.teamId),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.folder_rounded), text: 'Dosyalar'),
            Tab(icon: Icon(Icons.chat_rounded), text: 'Sohbet'),
            Tab(icon: Icon(Icons.people_rounded), text: 'Üyeler'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          TeamFolderScreen(teamId: widget.teamId),
          TeamChatScreen(teamId: widget.teamId),
          TeamMembersScreen(teamId: widget.teamId),
        ],
      ),
    );
  }
}
