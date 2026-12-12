import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/core/theme/hub_layout_controller.dart';
import 'package:sunshine_life_hub/core/widgets/app_drawer.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_detail_screen.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/auth/widgets/username_setup_gate.dart';
import 'package:sunshine_life_hub/features/chat/conversations_service.dart';
import 'package:sunshine_life_hub/features/cloud/widgets/sync_status_widget.dart';
import 'package:sunshine_life_hub/features/commemorate/commemorate_prompt.dart';
import 'package:sunshine_life_hub/features/friends/controllers/friends_controller.dart';
import 'package:sunshine_life_hub/features/games/memory_game.dart';
import 'package:sunshine_life_hub/features/games/number_puzzle_game.dart';
import 'package:sunshine_life_hub/features/navigation_hub/global_search.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_notification_scheduler.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_dm_chat_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_draw_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_folder_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';
import 'package:sunshine_life_hub/features/weather/weather_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/services/notifications/notification_inbox.dart';
import 'package:sunshine_life_hub/widgets/app_update_dialog.dart';
import 'package:sunshine_life_hub/widgets/project_thumbnail.dart';

const _kCardBg = Color(0xFF1E1E1E);
const _kSearchBg = Color(0xFF2A2A2A);
const _kHubBg = Color(0xFF121212);

bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
Color _hubBackground(BuildContext context) =>
    _isDark(context) ? _kHubBg : const Color(0xFFF5F5F5);
Color _cardBackground(BuildContext context) =>
    _isDark(context) ? _kCardBg : Colors.white;
Color _searchBackground(BuildContext context) =>
    _isDark(context) ? _kSearchBg : Colors.white;
Color _primaryText(BuildContext context) =>
    _isDark(context) ? Colors.white : const Color(0xFF111827);
Color _secondaryText(BuildContext context) =>
    _isDark(context) ? Colors.grey[500]! : Colors.grey[600]!;
Color _tertiaryText(BuildContext context) =>
    _isDark(context) ? Colors.grey[600]! : Colors.grey[500]!;
Color _outline(BuildContext context) =>
    _isDark(context) ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.06);

class NavigationHubScreen extends ConsumerStatefulWidget {
  const NavigationHubScreen({super.key});

  @override
  ConsumerState<NavigationHubScreen> createState() =>
      _NavigationHubScreenState();
}

class _NavigationHubScreenState extends ConsumerState<NavigationHubScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _folderService = FolderStorageService();
  final _annotationStorage = AnnotationStorageService();
  final _globalSearch = GlobalSearchService();
  final _conversationsService = ConversationsService();

  List<_RecentProject> _recent = [];
  bool _loadingRecent = true;
  List<_TeamActivity> _teamActivities = [];
  List<_TeamProject> _teamProjects = [];
  bool _loadingActivities = true;
  List<ConversationEntry> _recentChats = [];
  bool _loadingChats = true;
  String _query = '';
  List<GlobalSearchHit> _searchHits = [];
  bool _searching = false;
  Timer? _searchDebounce;
  List<SupportTicket> _tickets = [];
  StreamSubscription? _ticketsSub;
  WeatherSnapshot? _weather;
  late final AnimationController _glowPulse;
  late final AnimationController _glowSparkle;
  Timer? _sparkleTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_onSearchTextChanged);
    _glowPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    )..repeat(reverse: true);
    _glowSparkle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _scheduleGlowSparkle();
    _loadRecent();
    _loadWeather();
    _ticketsSub = SupportTicketService.instance.watchMyTickets().listen((list) {
      if (mounted) setState(() => _tickets = list);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _dismissKeyboard();
      await NotificationInbox.refreshFromDisk();
      if (!mounted) return;
      await UsernameSetupGate.maybePrompt(context);
      if (!mounted) return;
      _dismissKeyboard();
      await CommemoratePrompt.maybeShowOnceOnJuly15(context);
      if (!mounted) return;
      _dismissKeyboard();
      AppUpdateChecker.maybePrompt(context);
      if (!mounted) return;
      _loadTeamFeed();
    });
  }

  void _scheduleGlowSparkle() {
    _sparkleTimer?.cancel();
    final delaySec = 8 + math.Random().nextInt(7);
    _sparkleTimer = Timer(Duration(seconds: delaySec), () async {
      if (!mounted) return;
      await _glowSparkle.forward(from: 0);
      if (!mounted) return;
      _glowSparkle.value = 0;
      _scheduleGlowSparkle();
    });
  }

  void _dismissKeyboard() {
    if (_searchFocus.hasFocus) _searchFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _go(String route) {
    _dismissKeyboard();
    context.push(route);
  }

  void _onSearchTextChanged() {
    final q = _searchController.text.trim();
    setState(() => _query = q.toLowerCase());
    _searchDebounce?.cancel();
    if (q.isEmpty) {
      setState(() {
        _searchHits = [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 320), () {
      _runGlobalSearch(q);
    });
  }

  Future<void> _runGlobalSearch(String raw) async {
    final teams = ref.read(teamControllerProvider).teams;
    final friends = ref.read(friendsControllerProvider).friends;
    final tasks = ref.read(taskControllerProvider).tasks;
    final hits = await _globalSearch.search(
      GlobalSearchQuery(
        query: raw,
        teams: teams,
        friends: friends,
        tasks: tasks,
        tickets: _tickets,
      ),
    );
    if (!mounted) return;
    if (_searchController.text.trim() != raw) return;
    setState(() {
      _searchHits = hits;
      _searching = false;
    });
  }

  Future<void> _openSearchHit(GlobalSearchHit hit) async {
    _dismissKeyboard();
    final extra = hit.extra;
    if (extra is Map) {
      final folderId = extra['folderId'] as String?;
      final projectId = extra['projectId'] as String?;
      final teamId = extra['teamId'] as String?;
      if (folderId != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FolderDetailScreen(folderId: folderId),
          ),
        );
        if (mounted) _loadRecent();
        return;
      }
      if (projectId != null) {
        final loaded = await _annotationStorage.loadProject(projectId);
        if (loaded == null || !mounted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Proje açılamadı')),
            );
          }
          return;
        }
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AnnotateScreen(projectItem: loaded.project),
          ),
        );
        if (mounted) _loadRecent();
        return;
      }
      if (teamId != null) {
        final teamItemId = extra['teamItemId'] as String?;
        if (teamItemId != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeamFolderScreen(teamId: teamId),
            ),
          );
        } else {
          context.push('/team-collaboration?teamId=$teamId');
        }
        return;
      }
    }

    if (hit.group == GlobalSearchGroup.games) {
      if (hit.title == 'Sayı Bulmacası') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NumberPuzzleGame()),
        );
        return;
      }
      if (hit.title == 'Hafıza Oyunu') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MemoryGame()),
        );
        return;
      }
    }

    context.push(hit.route);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _dismissKeyboard();
      NotificationInbox.refreshFromDisk();
      _loadRecent();
      _loadTeamFeed();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppUpdateChecker.maybePrompt(context, forceRefresh: true);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchDebounce?.cancel();
    _sparkleTimer?.cancel();
    _ticketsSub?.cancel();
    _glowPulse.dispose();
    _glowSparkle.dispose();
    _searchController.removeListener(_onSearchTextChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final items = await _folderService.loadAll();
      final projects = items.values
          .where(
            (e) =>
                e.deletedAt == null &&
                e.type != FolderItemType.folder &&
                e.projectId != null,
          )
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      final limited = projects.take(12).toList();
      final recent = <_RecentProject>[];

      for (final item in limited) {
        var measurements = 0;
        var annotations = const <Annotation>[];
        try {
          final loaded = await _annotationStorage.loadProject(item.projectId!);
          annotations = loaded?.annotations ?? const [];
          measurements = annotations.where((a) => a.deletedAt == null).length;
        } catch (_) {}
        recent.add(
          _RecentProject(
            item: item,
            measurements: measurements,
            annotations: annotations,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _recent = recent;
        _loadingRecent = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recent = [];
        _loadingRecent = false;
      });
    }
  }

  Future<void> _loadTeamFeed() async {
    final teams = ref.read(teamControllerProvider).teams;
    if (teams.isEmpty) {
      if (!mounted) return;
      setState(() {
        _teamActivities = [];
        _teamProjects = [];
        _recentChats = [];
        _loadingActivities = false;
        _loadingChats = false;
      });
      return;
    }

    setState(() {
      _loadingActivities = true;
      _loadingChats = true;
    });

    final activities = <_TeamActivity>[];
    final teamProjects = <_TeamProject>[];
    final db = FirebaseFirestore.instance;

    await Future.wait(
      teams.take(10).map((team) async {
        try {
          final chatSnap = await db
              .collection('teams')
              .doc(team.id)
              .collection('chat')
              .orderBy('createdAt', descending: true)
              .limit(3)
              .get();
          for (final doc in chatSnap.docs) {
            final msg = ChatMessage.fromFirestore(doc);
            final preview = msg.type == ChatMessageType.image
                ? 'Bir görsel gönderdi'
                : (msg.text?.trim().isNotEmpty == true
                    ? msg.text!.trim()
                    : 'Mesaj');
            activities.add(
              _TeamActivity(
                teamId: team.id,
                teamName: team.name,
                title: msg.senderName,
                subtitle: preview,
                at: msg.createdAt,
                icon: Icons.chat_bubble_outline_rounded,
                openTab: 'chat',
              ),
            );
          }
        } catch (_) {}

        try {
          final folderSnap = await db
              .collection('teams')
              .doc(team.id)
              .collection('folders')
              .orderBy('createdAt', descending: true)
              .limit(4)
              .get();
          for (final doc in folderSnap.docs) {
            final item = TeamFolderItem.fromFirestore(doc, team.id);
            if (item.deletedAt != null) continue;
            if (item.type != TeamFolderItemType.folder) {
              teamProjects.add(
                _TeamProject(
                  item: item,
                  teamId: team.id,
                  teamName: team.name,
                ),
              );
            }
            activities.add(
              _TeamActivity(
                teamId: team.id,
                teamName: team.name,
                title: item.name,
                subtitle: _folderTypeLabel(item.type),
                at: item.createdAt,
                icon: _folderTypeIcon(item.type),
                openTab: 'files',
                folderId: item.isFolder ? item.id : item.parentId,
                projectId: item.projectId,
                imagePath: item.imagePath,
                itemType: item.type,
              ),
            );
          }
        } catch (_) {}
      }),
    );

    activities.sort((a, b) => b.at.compareTo(a.at));
    teamProjects.sort((a, b) => b.item.createdAt.compareTo(a.item.createdAt));

    List<ConversationEntry> chats = const [];
    try {
      chats = await _conversationsService.loadAll(teams);
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _teamActivities = activities.take(3).toList();
      _teamProjects = teamProjects.take(8).toList();
      _recentChats = chats
          .where(
            (c) =>
                c.kind == ConversationKind.directMessage ||
                (c.lastMessage != null && c.lastMessage!.isNotEmpty) ||
                c.kind == ConversationKind.teamChat,
          )
          .take(3)
          .toList();
      _loadingActivities = false;
      _loadingChats = false;
    });
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Günaydın';
    if (hour < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  Future<void> _loadWeather() async {
    final snapshot = await WeatherService.instance.getWeather();
    if (!mounted) return;
    setState(() => _weather = snapshot);
  }

  Future<void> _openTeamProject(_TeamProject project) async {
    _dismissKeyboard();
    final item = project.item;
    final projectId = item.projectId;
    if (projectId == null) {
      _go(
        '/team-collaboration?teamId=${project.teamId}&tab=files'
        '${item.parentId != null ? '&folderId=${item.parentId}' : ''}',
      );
      return;
    }
    final teams = ref.read(teamControllerProvider).teams;
    final team = teams.where((t) => t.id == project.teamId).firstOrNull;
    if (team != null) {
      ref.read(teamControllerProvider.notifier).selectTeam(team);
    }
    final uid = FirebaseAuth.instance.currentUser?.uid ??
        ref.read(authProvider).user?.id ??
        '';
    final role = team?.getRole(uid) ?? TeamRole.member;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeamDrawScreen(
          teamId: project.teamId,
          projectId: projectId,
          projectName: item.name,
          imagePath: item.imagePath,
          role: role,
        ),
      ),
    );
  }

  Future<void> _openTeamActivity(_TeamActivity activity) async {
    _dismissKeyboard();
    if (activity.openTab == 'chat') {
      _go('/team-collaboration?teamId=${activity.teamId}&tab=chat');
      return;
    }

    final projectId = activity.projectId;
    if (projectId != null &&
        activity.itemType != null &&
        activity.itemType != TeamFolderItemType.folder) {
      final teams = ref.read(teamControllerProvider).teams;
      final team = teams.where((t) => t.id == activity.teamId).firstOrNull;
      if (team != null) {
        ref.read(teamControllerProvider.notifier).selectTeam(team);
      }
      final uid = FirebaseAuth.instance.currentUser?.uid ??
          ref.read(authProvider).user?.id ??
          '';
      final role = team?.getRole(uid) ?? TeamRole.member;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TeamDrawScreen(
            teamId: activity.teamId,
            projectId: projectId,
            projectName: activity.title,
            imagePath: activity.imagePath,
            role: role,
          ),
        ),
      );
      return;
    }

    final params = <String, String>{
      'teamId': activity.teamId,
      'tab': 'files',
    };
    final folderId = activity.folderId;
    if (folderId != null && folderId.isNotEmpty) {
      params['folderId'] = folderId;
    }
    _go(Uri(path: '/team-collaboration', queryParameters: params).toString());
  }

  List<Team> _sortedRecentTeams(List<Team> teams) {
    final lastByTeam = <String, DateTime>{};
    for (final chat in _recentChats) {
      final at = chat.lastAt;
      if (at == null) continue;
      final prev = lastByTeam[chat.teamId];
      if (prev == null || at.isAfter(prev)) {
        lastByTeam[chat.teamId] = at;
      }
    }
    for (final a in _teamActivities) {
      final prev = lastByTeam[a.teamId];
      if (prev == null || a.at.isAfter(prev)) {
        lastByTeam[a.teamId] = a.at;
      }
    }

    final sorted = List<Team>.from(teams)
      ..sort((a, b) {
        final aTime = lastByTeam[a.id] ?? a.createdAt;
        final bTime = lastByTeam[b.id] ?? b.createdAt;
        return bTime.compareTo(aTime);
      });
    return sorted.take(8).toList();
  }

  Future<void> _openProject(_RecentProject recent) async {
    _dismissKeyboard();
    final projectId = recent.item.projectId;
    if (projectId == null) return;
    final loaded = await _annotationStorage.loadProject(projectId);
    if (loaded == null || !mounted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Proje açılamadı')),
        );
      }
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnnotateScreen(projectItem: loaded.project),
      ),
    );
    if (mounted) {
      _dismissKeyboard();
      _loadRecent();
    }
  }

  Future<void> _openChat(ConversationEntry entry) async {
    _dismissKeyboard();
    if (entry.kind == ConversationKind.teamChat) {
      context.push('/team-collaboration?teamId=${entry.teamId}&tab=chat');
      return;
    }
    final dm = entry.dm;
    if (dm == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeamDmChatScreen(
          teamId: entry.teamId,
          conversation: dm,
        ),
      ),
    );
    if (mounted) _loadTeamFeed();
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadRecent(), _loadTeamFeed()]);
  }

  Widget _buildRecentTeamsSection(
    TeamState teamState,
    List<Team> recentTeams,
    Color accent,
  ) {
    return SliverToBoxAdapter(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: _SectionHeader(
              title: 'Son takımlar',
              accent: accent,
              actionLabel: 'Tümü',
              onAction: () => _go('/team-collaboration'),
            ),
          ),
          teamState.isLoading && recentTeams.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    ),
                  ),
                )
              : recentTeams.isEmpty
                  ? _EmptyHint(
                      text: 'Henüz takım yok',
                      actionLabel: 'Takım oluştur',
                      onAction: () => _go('/team-collaboration'),
                    )
                  : SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        itemCount: recentTeams.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final team = recentTeams[index];
                          return _TeamChip(
                            team: team,
                            accent: accent,
                            onTap: () => _go(
                              '/team-collaboration?teamId=${team.id}',
                            ),
                          );
                        },
                      ),
                    ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final accent = ref.watch(accentControllerProvider);
    final hubLayout = ref.watch(hubLayoutControllerProvider);
    final isSimple = hubLayout == HubLayoutMode.simple;
    final teamState = ref.watch(teamControllerProvider);
    final recentTeams = _sortedRecentTeams(teamState.teams);

    ref.listen(teamControllerProvider, (prev, next) {
      if (prev?.teams.length != next.teams.length ||
          (prev?.isLoading == true && next.isLoading == false)) {
        _loadTeamFeed();
        if (next.teams.isNotEmpty) {
          unawaited(
            MealNotificationScheduler.syncTeams(next.teams.map((t) => t.id)),
          );
        }
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Çıkış'),
            content: const Text(
              'Uygulamadan çıkmak istediğinize emin misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Çık'),
              ),
            ],
          ),
        );
        if (!context.mounted) return;
        if (ok == true) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: _hubBackground(context),
        drawer: const AppDrawer(),
        floatingActionButton: FloatingActionButton(
          heroTag: 'hub_chat_fab',
          backgroundColor: accent,
          foregroundColor: Colors.white,
          tooltip: 'Yazışmalar',
          onPressed: () => _go('/conversations'),
          child: const Icon(Icons.chat_bubble_rounded),
        ),
        body: Stack(
          children: [
            Positioned(
              left: -56,
              bottom: -36,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_glowPulse, _glowSparkle]),
                  builder: (context, _) {
                    final pulse = Curves.easeInOut.transform(_glowPulse.value);
                    final sparkle = Curves.easeOutCubic.transform(
                      _glowSparkle.value <= 0.5
                          ? _glowSparkle.value * 2
                          : (1 - _glowSparkle.value) * 2,
                    );
                    return Opacity(
                      opacity: (0.55 + pulse * 0.28 + sparkle * 0.22)
                          .clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 1.0 + pulse * 0.06 + sparkle * 0.08,
                        child: CustomPaint(
                          size: const Size(340, 340),
                          painter: _SunGlowPainter(
                            accent: accent,
                            intensity: 0.75 + pulse * 0.2 + sparkle * 0.35,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              child: RefreshIndicator(
                color: accent,
                onRefresh: _refreshAll,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _HubHeader(
                          greeting: _greeting,
                          weather: _weather,
                          photoUrl: authState.user?.photoUrl,
                          displayName: authState.user?.displayName,
                          accent: accent,
                          onProfileTap: () => _go('/settings'),
                          onNotificationsTap: () => _go('/notifications'),
                          onWeatherTap: _loadWeather,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: StreamBuilder<int>(
                        stream: ProjectShareService.getPendingShareCount(),
                        builder: (context, snapshot) {
                          final count = snapshot.data ?? 0;
                          if (count <= 0) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                            child: _PendingSharesChip(
                              count: count,
                              accent: accent,
                              onTap: () => _go('/incoming-shares'),
                            ),
                          );
                        },
                      ),
                    ),
                    if (isSimple)
                      ..._buildSimpleHubSlivers(accent)
                    else ...[
                      // Professional: search + activity feed
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: _SearchField(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            accent: accent,
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _GlobalSearchResults(
                            searching: _searching,
                            hits: _searchHits,
                            accent: accent,
                            onTap: _openSearchHit,
                          ),
                        ),
                      if (_query.isEmpty) ...[
                        _buildRecentTeamsSection(
                          teamState,
                          recentTeams,
                          accent,
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                            child: _SectionHeader(
                              title: 'Son çalışılan projeler',
                              accent: accent,
                              actionLabel: 'Tümü',
                              onAction: () => _go('/annotate'),
                            ),
                          ),
                        ),
                        ..._buildProfessionalFeedTail(accent),
                      ] else
                        const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
                  ],
                ),
              ),
            ),
            const Positioned(
              right: 16,
              bottom: 88,
              child: SyncStatusWidget(compact: true),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSimpleHubSlivers(Color accent) {
    final tiles = <({String title, IconData icon, String route, Color color})>[
      (
        title: 'Ölçüm & Notlar',
        icon: Icons.straighten_rounded,
        route: '/annotate',
        color: Color(0xFF6366F1),
      ),
      (
        title: 'Takım',
        icon: Icons.groups_rounded,
        route: '/team-collaboration',
        color: Color(0xFF06B6D4),
      ),
      (
        title: 'Notlarım',
        icon: Icons.task_alt_rounded,
        route: '/work',
        color: Color(0xFF10B981),
      ),
      (
        title: 'Oyunlar',
        icon: Icons.sports_esports_rounded,
        route: '/games',
        color: Color(0xFFF59E0B),
      ),
      (
        title: 'Yemek Listesi',
        icon: Icons.restaurant_menu_rounded,
        route: '/meal-menu',
        color: Color(0xFFEF4444),
      ),
    ];

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: _SearchField(
            controller: _searchController,
            focusNode: _searchFocus,
            accent: accent,
          ),
        ),
      ),
      if (_query.isNotEmpty)
        SliverToBoxAdapter(
          child: _GlobalSearchResults(
            searching: _searching,
            hits: _searchHits,
            accent: accent,
            onTap: _openSearchHit,
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final tile = tiles[index];
                return _HubTile(
                  title: tile.title,
                  icon: tile.icon,
                  color: tile.color,
                  onTap: () => _go(tile.route),
                );
              },
              childCount: tiles.length,
            ),
          ),
        ),
    ];
  }

  /// Remaining professional feed slivers after the "Son çalışılan projeler" header.
  List<Widget> _buildProfessionalFeedTail(Color accent) {
    return [
      SliverToBoxAdapter(
        child: SizedBox(
          height: 168,
          child: _loadingRecent
              ? Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  ),
                )
              : _recent.isEmpty
                  ? _EmptyHint(
                      text:
                          'Henüz kişisel proje yok — Ölçüm & Notlar ile başlayın',
                      actionLabel: 'Ölçüm & Notlar',
                      onAction: () => _go('/annotate'),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      itemCount: _recent.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final project = _recent[index];
                        return _RecentCard(
                          project: project,
                          accent: accent,
                          onTap: () => _openProject(project),
                        );
                      },
                    ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: _SectionHeader(
            title: 'Takımda son çalışılan projeler',
            accent: accent,
            actionLabel: 'Takımlar',
            onAction: () => _go('/team-collaboration'),
          ),
        ),
      ),
      // Continue with the rest — keep original inline body by calling helper
      // that mirrors the previous slivers from team projects through chats.
      ..._buildTeamAndChatFeedSlivers(accent),
    ];
  }

  List<Widget> _buildTeamAndChatFeedSlivers(Color accent) {
    return [
      SliverToBoxAdapter(
        child: _loadingActivities
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  ),
                ),
              )
            : _teamProjects.isEmpty
                ? const _EmptyHint(text: 'Takımda henüz proje yok')
                : SizedBox(
                    height: 112,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      itemCount: _teamProjects.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final project = _teamProjects[index];
                        return _TeamProjectChip(
                          project: project,
                          accent: accent,
                          onTap: () => _openTeamProject(project),
                        );
                      },
                    ),
                  ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: _SectionHeader(
            title: 'Takımda son hareketler',
            accent: accent,
            actionLabel: 'Takımlar',
            onAction: () => _go('/team-collaboration'),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: _loadingActivities
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  ),
                ),
              )
            : _teamActivities.isEmpty
                ? const _EmptyHint(text: 'Takımda henüz hareket yok')
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Column(
                      children: [
                        for (var i = 0; i < _teamActivities.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          _ActivityTile(
                            activity: _teamActivities[i],
                            accent: accent,
                            onTap: () =>
                                _openTeamActivity(_teamActivities[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: _SectionHeader(
            title: 'Son sohbetler',
            accent: accent,
            actionLabel: 'Tümü',
            onAction: () => _go('/conversations'),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        sliver: SliverToBoxAdapter(
          child: _loadingChats
              ? Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  ),
                )
              : _recentChats.isEmpty
                  ? _EmptyHint(
                      text: 'Henüz sohbet yok',
                      actionLabel: 'Konuşmalar',
                      onAction: () => _go('/conversations'),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < _recentChats.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          _ChatTile(
                            entry: _recentChats[i],
                            accent: accent,
                            onTap: () => _openChat(_recentChats[i]),
                          ),
                        ],
                      ],
                    ),
        ),
      ),
    ];
  }
}

class _HubTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HubTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: isDark
                  ? [color.withValues(alpha: 0.22), cs.surface]
                  : [Colors.white, color.withValues(alpha: 0.12)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: color.withValues(alpha: 0.28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 30, color: color),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentProject {
  final FolderItem item;
  final int measurements;
  final List<Annotation> annotations;

  const _RecentProject({
    required this.item,
    required this.measurements,
    this.annotations = const [],
  });
}

class _TeamActivity {
  final String teamId;
  final String teamName;
  final String title;
  final String subtitle;
  final DateTime at;
  final IconData icon;
  final String openTab;
  final String? folderId;
  final String? projectId;
  final String? imagePath;
  final TeamFolderItemType? itemType;

  const _TeamActivity({
    required this.teamId,
    required this.teamName,
    required this.title,
    required this.subtitle,
    required this.at,
    required this.icon,
    required this.openTab,
    this.folderId,
    this.projectId,
    this.imagePath,
    this.itemType,
  });
}

class _TeamProject {
  final TeamFolderItem item;
  final String teamId;
  final String teamName;

  const _TeamProject({
    required this.item,
    required this.teamId,
    required this.teamName,
  });
}

class _HubHeader extends StatelessWidget {
  final String greeting;
  final WeatherSnapshot? weather;
  final String? photoUrl;
  final String? displayName;
  final Color accent;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback? onWeatherTap;

  const _HubHeader({
    required this.greeting,
    required this.weather,
    required this.photoUrl,
    required this.displayName,
    required this.accent,
    required this.onProfileTap,
    required this.onNotificationsTap,
    this.onWeatherTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Builder(
                    builder: (context) => IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      tooltip: 'Menü',
                      onPressed: () => Scaffold.of(context).openDrawer(),
                      icon: Icon(
                        Icons.menu_rounded,
                        color: _secondaryText(context),
                        size: 22,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            greeting,
                            style: TextStyle(
                              color: _primaryText(context),
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _WeatherBadge(
                          weather: weather,
                          accent: accent,
                          onTap: onWeatherTap,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.wb_sunny_rounded,
                      size: 16,
                      color: accent.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sunshine Life Hub',
                      style: TextStyle(
                        color: _secondaryText(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ValueListenableBuilder<List<AppNotificationItem>>(
          valueListenable: NotificationInbox.items,
          builder: (context, list, _) {
            final unread = list.where((e) => !e.read).length;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  onPressed: onNotificationsTap,
                  tooltip: 'Bildirimler',
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: _secondaryText(context),
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        unread > 9 ? '9+' : '$unread',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onProfileTap,
          child: photoUrl != null
              ? CircleAvatar(
                  radius: 22,
                  backgroundImage: NetworkImage(photoUrl!),
                  backgroundColor: accent,
                )
              : CircleAvatar(
                  radius: 22,
                  backgroundColor: accent,
                  child: Text(
                    displayName != null && displayName!.isNotEmpty
                        ? displayName![0].toUpperCase()
                        : 'S',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _WeatherBadge extends StatelessWidget {
  final WeatherSnapshot? weather;
  final Color accent;
  final VoidCallback? onTap;

  const _WeatherBadge({
    required this.weather,
    required this.accent,
    this.onTap,
  });

  IconData get _icon {
    final code = weather?.weatherCode ?? -1;
    if (code < 0) return Icons.place_outlined;
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.wb_cloudy_rounded;
    if (code <= 48) return Icons.cloud_rounded;
    if (code <= 67) return Icons.umbrella_rounded;
    if (code <= 77) return Icons.ac_unit_rounded;
    if (code <= 82) return Icons.grain_rounded;
    return Icons.thunderstorm_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final label = weather?.temperatureLabel;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 18, color: accent),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: _primaryText(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final Color accent;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: false,
      style: TextStyle(color: _primaryText(context), fontSize: 15),
      cursorColor: accent,
      decoration: InputDecoration(
        hintText: 'Uygulamada ara...',
        hintStyle: TextStyle(color: _secondaryText(context), fontSize: 15),
        prefixIcon: Icon(Icons.search_rounded, color: _secondaryText(context)),
        filled: true,
        fillColor: _searchBackground(context),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.2),
        ),
      ),
    );
  }
}

class _GlobalSearchResults extends StatelessWidget {
  final bool searching;
  final List<GlobalSearchHit> hits;
  final Color accent;
  final ValueChanged<GlobalSearchHit> onTap;

  const _GlobalSearchResults({
    required this.searching,
    required this.hits,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (searching && hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          ),
        ),
      );
    }
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Text(
          'Sonuç bulunamadı',
          style: TextStyle(color: _secondaryText(context), fontSize: 14),
        ),
      );
    }

    final groups = <GlobalSearchGroup, List<GlobalSearchHit>>{};
    for (final h in hits) {
      groups.putIfAbsent(h.group, () => []).add(h);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Row(
                children: [
                  Icon(entry.key.icon, size: 16, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    entry.key.label,
                    style: TextStyle(
                      color: _primaryText(context),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            for (final hit in entry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: _cardBackground(context),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => onTap(hit),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hit.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _primaryText(context),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                if (hit.subtitle != null &&
                                    hit.subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    hit.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _secondaryText(context),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: _tertiaryText(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PendingSharesChip extends StatelessWidget {
  final int count;
  final Color accent;
  final VoidCallback onTap;

  const _PendingSharesChip({
    required this.count,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.inbox_rounded, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$count bekleyen paylaşım',
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: _secondaryText(context), size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    required this.accent,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              '$actionLabel >',
              style: TextStyle(
                color: accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyHint({
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: _secondaryText(context), fontSize: 13),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  final _RecentProject project;
  final Color accent;
  final VoidCallback onTap;

  const _RecentCard({
    required this.project,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final item = project.item;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 148,
        decoration: BoxDecoration(
          color: _cardBackground(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _outline(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProjectThumbnail.personal(
                    type: item.type,
                    imagePath: item.imagePath,
                    annotations: project.annotations,
                    accent: accent,
                    borderRadius: BorderRadius.zero,
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _iconFor(item.type),
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _primaryText(context),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_formatDate(item.createdAt)} · ${project.measurements} ölçüm',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _secondaryText(context),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(FolderItemType type) {
    switch (type) {
      case FolderItemType.folder:
        return Icons.folder_rounded;
      case FolderItemType.canvas:
        return Icons.grid_on_rounded;
      case FolderItemType.pdf:
        return Icons.picture_as_pdf_rounded;
      case FolderItemType.image:
        return Icons.photo_rounded;
    }
  }
}

class _ActivityTile extends StatelessWidget {
  final _TeamActivity activity;
  final Color accent;
  final VoidCallback onTap;

  const _ActivityTile({
    required this.activity,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preview = activity.imagePath;
    return Material(
      color: _cardBackground(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: preview != null && preview.isNotEmpty
                      ? ProjectThumbnail(
                          imagePath: preview,
                          isPdf: activity.itemType == TeamFolderItemType.pdf,
                          isCanvas:
                              activity.itemType == TeamFolderItemType.canvas ||
                                  activity.itemType ==
                                      TeamFolderItemType.canvas3d,
                          isFolder:
                              activity.itemType == TeamFolderItemType.folder,
                          accent: accent,
                          borderRadius: BorderRadius.circular(11),
                          fallbackIcon: activity.icon,
                        )
                      : Container(
                          color: accent.withValues(alpha: 0.18),
                          child: Icon(activity.icon, color: accent, size: 20),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _primaryText(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${activity.teamName} · ${activity.subtitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatDate(activity.at),
                style: TextStyle(color: _tertiaryText(context), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamChip extends StatelessWidget {
  final Team team;
  final Color accent;
  final VoidCallback onTap;

  const _TeamChip({
    required this.team,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardBackground(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 140,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.groups_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const Spacer(),
              Text(
                team.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _primaryText(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              Text(
                '${team.memberCount} üye',
                style: TextStyle(color: _secondaryText(context), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamProjectChip extends StatelessWidget {
  final _TeamProject project;
  final Color accent;
  final VoidCallback onTap;

  const _TeamProjectChip({
    required this.project,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final item = project.item;
    return Material(
      color: _cardBackground(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 172,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: _outline(context)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: ProjectThumbnail(
                  imagePath: item.imagePath,
                  isPdf: item.isPdf,
                  isCanvas: item.isCanvas || item.isCanvas3d,
                  accent: accent,
                  borderRadius: BorderRadius.circular(12),
                  fallbackIcon: _folderTypeIcon(item.type),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _primaryText(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      project.teamName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _secondaryText(context),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final ConversationEntry entry;
  final Color accent;
  final VoidCallback onTap;

  const _ChatTile({
    required this.entry,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isTeam = entry.kind == ConversationKind.teamChat;
    return Material(
      color: _cardBackground(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isTeam ? Icons.forum_rounded : Icons.chat_rounded,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _primaryText(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.lastMessage?.trim().isNotEmpty == true
                          ? entry.lastMessage!
                          : (entry.subtitle ?? entry.teamName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.lastAt != null)
                Text(
                  _formatDate(entry.lastAt!),
                  style: TextStyle(color: _tertiaryText(context), fontSize: 11),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SunGlowPainter extends CustomPainter {
  final Color accent;
  final double intensity;

  _SunGlowPainter({
    required this.accent,
    this.intensity = 1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.30, size.height * 0.70);
    final i = intensity.clamp(0.4, 1.4);
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: (0.55 * i).clamp(0.0, 1.0)),
          accent.withValues(alpha: (0.28 * i).clamp(0.0, 1.0)),
          accent.withValues(alpha: (0.10 * i).clamp(0.0, 1.0)),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.72));
    canvas.drawCircle(center, size.width * 0.72, glow);

    final core = Paint()..color = accent.withValues(alpha: (0.85 * i).clamp(0.0, 1.0));
    canvas.drawCircle(center, 30, core);

    final highlight = Paint()
      ..color = Colors.white.withValues(alpha: (0.18 * i).clamp(0.0, 0.35));
    canvas.drawCircle(
      Offset(center.dx - 8, center.dy - 10),
      8,
      highlight,
    );

    final ringPaint = Paint()
      ..color = accent.withValues(alpha: (0.34 * i).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    for (var n = 1; n <= 4; n++) {
      final r = 42.0 + n * 30;
      _drawDashedCircle(canvas, center, r, ringPaint, dash: 8, gap: 6);
    }

    final rayPaint = Paint()
      ..color = accent.withValues(alpha: (0.28 * i).clamp(0.0, 1.0))
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var n = 0; n < 12; n++) {
      final angle = (n / 12) * math.pi * 2;
      final inner = Offset(
        center.dx + math.cos(angle) * 38,
        center.dy + math.sin(angle) * 38,
      );
      final outer = Offset(
        center.dx + math.cos(angle) * 78,
        center.dy + math.sin(angle) * 78,
      );
      canvas.drawLine(inner, outer, rayPaint);
    }
  }

  void _drawDashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    final circumference = 2 * math.pi * radius;
    final count = (circumference / (dash + gap)).floor();
    for (var i = 0; i < count; i++) {
      final start = (i * (dash + gap)) / radius;
      final end = start + dash / radius;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        end - start,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SunGlowPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.intensity != intensity;
}

String _formatDate(DateTime d) {
  const months = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];
  return '${d.day} ${months[d.month - 1]}';
}

String _folderTypeLabel(TeamFolderItemType type) {
  switch (type) {
    case TeamFolderItemType.folder:
      return 'Klasör eklendi';
    case TeamFolderItemType.image:
      return 'Görsel proje';
    case TeamFolderItemType.canvas:
      return 'Kanvas proje';
    case TeamFolderItemType.canvas3d:
      return '3D kanvas';
    case TeamFolderItemType.pdf:
      return 'PDF proje';
  }
}

IconData _folderTypeIcon(TeamFolderItemType type) {
  switch (type) {
    case TeamFolderItemType.folder:
      return Icons.folder_rounded;
    case TeamFolderItemType.image:
      return Icons.photo_rounded;
    case TeamFolderItemType.canvas:
    case TeamFolderItemType.canvas3d:
      return Icons.grid_on_rounded;
    case TeamFolderItemType.pdf:
      return Icons.picture_as_pdf_rounded;
  }
}
