import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_folder_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_chat_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_direct_hub_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_members_screen.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/video_call_screen.dart';
import 'package:sunshine_life_hub/services/notifications/chat_notification_listener.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/inactive_team_dialog.dart';

class TeamHomeScreen extends ConsumerStatefulWidget {
  final String teamId;
  final int initialTabIndex;
  final bool showBackToTeamList;
  final String? initialFolderId;

  const TeamHomeScreen({
    super.key,
    required this.teamId,
    this.initialTabIndex = 0,
    this.showBackToTeamList = false,
    this.initialFolderId,
  });

  @override
  ConsumerState<TeamHomeScreen> createState() => _TeamHomeScreenState();
}

class _TeamHomeScreenState extends ConsumerState<TeamHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _inactiveHandled = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncActiveChat();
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
      _revealInitialFolderIfNeeded();
    });
  }

  Future<void> _revealInitialFolderIfNeeded() async {
    final folderId = widget.initialFolderId;
    if (folderId == null || folderId.isEmpty) return;
    final folderCtrl = ref.read(teamFolderControllerProvider.notifier);
    for (var i = 0; i < 20; i++) {
      final items = ref.read(teamFolderControllerProvider).allItems;
      if (items.any((item) => item.id == folderId)) {
        folderCtrl.revealFolder(folderId);
        if (_tabController.index != 0) {
          _tabController.animateTo(0);
        }
        return;
      }
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    _syncActiveChat();
  }

  void _syncActiveChat() {
    if (_tabController.index == 1) {
      ChatNotificationListener.instance.setActiveChat(
        teamId: widget.teamId,
        conversationId: null,
      );
    } else {
      ChatNotificationListener.instance.setActiveChat();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    ChatNotificationListener.instance.setActiveChat();
    super.dispose();
  }

  void _handleBack() {
    // Klasör derinliği Navigator'da değil — önce bir üst klasöre dön
    final folderState = ref.read(teamFolderControllerProvider);
    if (folderState.breadcrumb.isNotEmpty) {
      // Dosyalar sekmesine geç ki kullanıcı klasör değişimini görsün
      if (_tabController.index != 0) {
        _tabController.animateTo(0);
      }
      ref.read(teamFolderControllerProvider.notifier).navigateBack();
      return;
    }

    // Deep-link ile açıldıysa takım listesine dön
    if (widget.showBackToTeamList) {
      if (context.canPop()) {
        context.pushReplacement('/team-collaboration');
      } else {
        context.go('/team-collaboration');
      }
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamState = ref.watch(teamControllerProvider);
    final team = teamState.activeTeam;

    if (team == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/team-collaboration');
              }
            },
          ),
          title: const Text('Takım'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!team.active) {
      if (!_inactiveHandled) {
        _inactiveHandled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await showInactiveTeamDialog(context, team: team);
          if (!mounted) return;
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/team-collaboration');
          }
        });
      }
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/team-collaboration');
              }
            },
          ),
          title: Text(team.name),
        ),
        body: const Center(child: Text('Takım pasif — erişim kısıtlı')),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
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
              Tab(icon: Icon(Icons.groups_rounded), text: 'Takım Sohbeti'),
              Tab(icon: Icon(Icons.person_rounded), text: 'Kişisel'),
              Tab(icon: Icon(Icons.people_rounded), text: 'Üyeler'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            TeamFolderScreen(teamId: widget.teamId),
            TeamChatScreen(
              teamId: widget.teamId,
              onOpenFolderTab: () => _tabController.animateTo(0),
            ),
            TeamDirectHubScreen(teamId: widget.teamId),
            TeamMembersScreen(teamId: widget.teamId),
          ],
        ),
      ),
    );
  }
}
