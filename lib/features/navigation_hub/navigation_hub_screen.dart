import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/widgets/app_drawer.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_detail_screen.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/cloud/widgets/sync_status_widget.dart';
import 'package:sunshine_life_hub/services/notifications/notification_inbox.dart';
import 'package:sunshine_life_hub/features/auth/widgets/username_setup_gate.dart';
import 'package:sunshine_life_hub/widgets/app_update_dialog.dart';
import 'package:sunshine_life_hub/features/commemorate/commemorate_prompt.dart';
import 'package:sunshine_life_hub/features/friends/controllers/friends_controller.dart';
import 'package:sunshine_life_hub/features/navigation_hub/global_search.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/features/games/memory_game.dart';
import 'package:sunshine_life_hub/features/games/number_puzzle_game.dart';
import 'package:sunshine_life_hub/features/games/game_2048.dart';
const _kTeal = Color(0xFF2DD4BF);
const _kOrangeFab = Color(0xFFF97316);
const _kCardBg = Color(0xFF1E1E1E);
const _kSearchBg = Color(0xFF2A2A2A);
const _kHubBg = Color(0xFF121212);

class NavigationHubScreen extends ConsumerStatefulWidget {
  const NavigationHubScreen({super.key});

  @override
  ConsumerState<NavigationHubScreen> createState() => _NavigationHubScreenState();
}

class _NavigationHubScreenState extends ConsumerState<NavigationHubScreen>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _folderService = FolderStorageService();
  final _annotationStorage = AnnotationStorageService();
  final _globalSearch = GlobalSearchService();

  List<_RecentProject> _recent = [];
  bool _loadingRecent = true;
  String _query = '';
  List<GlobalSearchHit> _searchHits = [];
  bool _searching = false;
  Timer? _searchDebounce;
  List<SupportTicket> _tickets = [];
  StreamSubscription? _ticketsSub;

  static const _shortcuts = [
    _HubShortcut(
      title: 'Ölçüm & Notlar',
      subtitle: 'Ölçü al, not ekle ve düzenle',
      icon: Icons.straighten_rounded,
      route: '/annotate',
    ),
    _HubShortcut(
      title: 'Takım',
      subtitle: 'Ekip üyeleri ve sohbetler',
      icon: Icons.groups_rounded,
      route: '/team-collaboration',
    ),
    _HubShortcut(
      title: 'Notlarım',
      subtitle: 'Notlar ve görevler',
      icon: Icons.note_alt_rounded,
      route: '/work',
    ),
  ];

  static const _bottomLinks = [
    _HubShortcut(
      title: 'Oyunlar',
      subtitle: 'Akıl oyunları ve eğlence',
      icon: Icons.sports_esports_rounded,
      route: '/games',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_onSearchTextChanged);
    _loadRecent();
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
        context.push('/team-collaboration?teamId=$teamId');
        return;
      }
    }

    // Local-only games without dedicated routes
    if (hit.group == GlobalSearchGroup.games) {
      if (hit.title == 'Sayı Bulmacası') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NumberPuzzleGame()),
        );
        return;
      }
      if (hit.title == '2048') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const Game2048()),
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
    _ticketsSub?.cancel();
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
        try {
          final loaded = await _annotationStorage.loadProject(item.projectId!);
          measurements = loaded?.annotations.length ?? 0;
        } catch (_) {}
        recent.add(
          _RecentProject(
            item: item,
            measurements: measurements,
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

  List<_RecentProject> get _filteredRecent {
    // Global search replaces project-only filtering when query is active.
    return _recent;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Günaydın 👋';
    if (hour < 18) return 'İyi günler 👋';
    return 'İyi akşamlar 👋';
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

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final filtered = _filteredRecent;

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
        if (ok == true) exit(0);
      },
      child: Scaffold(
        backgroundColor: _kHubBg,
        drawer: const AppDrawer(),
        floatingActionButton: _HubFabs(
          onChat: () => _go('/conversations'),
          onAdd: () => _go('/annotate'),
        ),
        body: Stack(
          children: [
            Positioned(
              left: -40,
              bottom: -20,
              child: CustomPaint(
                size: const Size(280, 280),
                painter: _SunGlowPainter(),
              ),
            ),
            SafeArea(
              child: RefreshIndicator(
                color: _kTeal,
                onRefresh: _loadRecent,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    sliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: _HubHeader(
                        greeting: _greeting,
                        photoUrl: authState.user?.photoUrl,
                        displayName: authState.user?.displayName,
                        onProfileTap: () => _go('/settings'),
                        onNotificationsTap: () => _go('/notifications'),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: _SearchField(
                          controller: _searchController,
                          focusNode: _searchFocus,
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _GlobalSearchResults(
                          searching: _searching,
                          hits: _searchHits,
                          onTap: _openSearchHit,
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
                              onTap: () => _go('/incoming-shares'),
                            ),
                          );
                        },
                      ),
                    ),
                    if (_query.isEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: _SectionHeader(
                          title: 'Son kullanılanlar',
                          actionLabel: 'Tümünü gör',
                          onAction: () => _go('/annotate'),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 168,
                        child: _loadingRecent
                            ? const Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _kTeal,
                                  ),
                                ),
                              )
                            : filtered.isEmpty
                                ? _EmptyRecent(
                                    hasQuery: false,
                                    onBrowse: () => _go('/annotate'),
                                  )
                                : ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      12,
                                      20,
                                      4,
                                    ),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 12),
                                    itemBuilder: (context, index) {
                                      final project = filtered[index];
                                      return _RecentCard(
                                        project: project,
                                        onTap: () => _openProject(project),
                                      );
                                    },
                                  ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: _SectionHeader(title: 'Kısayollar'),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final item = _shortcuts[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: index == _shortcuts.length - 1 ? 0 : 10,
                              ),
                              child: _ShortcutTile(
                                item: item,
                                onTap: () => _go(item.route),
                              ),
                            );
                          },
                          childCount: _shortcuts.length,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: _SectionHeader(title: 'Oyunlar'),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final item = _bottomLinks[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    index == _bottomLinks.length - 1 ? 0 : 10,
                              ),
                              child: _ShortcutTile(
                                item: item,
                                onTap: () => _go(item.route),
                              ),
                            );
                          },
                          childCount: _bottomLinks.length,
                        ),
                      ),
                    ),
                    ] else
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                ),
              ),
            ),
            const Positioned(
              right: 16,
              bottom: 96,
              child: SyncStatusWidget(compact: true),
            ),
          ],
        ),
      ),
    );
  }

  /// Helper so header stays a Sliver without wrapping boilerplate at call site.
  Widget sliverPadding({required EdgeInsets padding, required Widget child}) {
    return SliverPadding(
      padding: padding,
      sliver: SliverToBoxAdapter(child: child),
    );
  }
}

class _RecentProject {
  final FolderItem item;
  final int measurements;

  const _RecentProject({
    required this.item,
    required this.measurements,
  });
}

class _HubShortcut {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;

  const _HubShortcut({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });
}

class _HubHeader extends StatelessWidget {
  final String greeting;
  final String? photoUrl;
  final String? displayName;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;

  const _HubHeader({
    required this.greeting,
    required this.photoUrl,
    required this.displayName,
    required this.onProfileTap,
    required this.onNotificationsTap,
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
                        color: Colors.grey[400],
                        size: 22,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      greeting,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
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
                      color: AppTheme.sunPrimary.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sunshine Life Hub',
                      style: TextStyle(
                        color: Colors.grey[500],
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
                    color: Colors.grey[300],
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
                  backgroundColor: AppTheme.sunPrimary,
                )
              : CircleAvatar(
                  radius: 22,
                  backgroundColor: AppTheme.sunPrimary,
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

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;

  const _SearchField({
    required this.controller,
    required this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: false,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      cursorColor: _kTeal,
      decoration: InputDecoration(
        hintText: 'Uygulamada ara...',
        hintStyle: TextStyle(color: Colors.grey[500], fontSize: 15),
        prefixIcon: Icon(Icons.search_rounded, color: Colors.grey[400]),
        filled: true,
        fillColor: _kSearchBg,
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
          borderSide: const BorderSide(color: _kTeal, width: 1.2),
        ),
      ),
    );
  }
}

class _GlobalSearchResults extends StatelessWidget {
  final bool searching;
  final List<GlobalSearchHit> hits;
  final ValueChanged<GlobalSearchHit> onTap;

  const _GlobalSearchResults({
    required this.searching,
    required this.hits,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (searching && hits.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: _kTeal),
          ),
        ),
      );
    }
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Text(
          'Sonuç bulunamadı',
          style: TextStyle(color: Colors.grey[500], fontSize: 14),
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
                  Icon(entry.key.icon, size: 16, color: _kTeal),
                  const SizedBox(width: 8),
                  Text(
                    entry.key.label,
                    style: const TextStyle(
                      color: Colors.white,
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
                  color: _kCardBg,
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
                                  style: const TextStyle(
                                    color: Colors.white,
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
                                      color: Colors.grey[500],
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.grey[600],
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
  final VoidCallback onTap;

  const _PendingSharesChip({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _kTeal.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.inbox_rounded, color: _kTeal, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$count bekleyen paylaşım',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey[500], size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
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
            style: const TextStyle(
              color: Colors.white,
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
              style: const TextStyle(
                color: _kTeal,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  final bool hasQuery;
  final VoidCallback onBrowse;

  const _EmptyRecent({required this.hasQuery, required this.onBrowse});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            hasQuery
                ? 'Aramayla eşleşen proje yok'
                : 'Henüz proje yok — Ölçüm & Notlar ile başlayın',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),
          if (!hasQuery) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: onBrowse,
              child: const Text('Ölçüm & Notlar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  final _RecentProject project;
  final VoidCallback onTap;

  const _RecentCard({required this.project, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final item = project.item;
    final imagePath = item.imagePath;
    final hasImage =
        imagePath != null && imagePath.isNotEmpty && File(imagePath).existsSync();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 148,
        decoration: BoxDecoration(
          color: _kCardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    Image.file(
                      File(imagePath),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _thumbPlaceholder(item),
                    )
                  else
                    _thumbPlaceholder(item),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: _kTeal,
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
                    style: const TextStyle(
                      color: Colors.white,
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
                      color: Colors.grey[500],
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

  Widget _thumbPlaceholder(FolderItem item) {
    return Container(
      color: const Color(0xFF2A2A2A),
      alignment: Alignment.center,
      child: Icon(_iconFor(item.type), color: Colors.grey[600], size: 36),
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
}

class _ShortcutTile extends StatelessWidget {
  final _HubShortcut item;
  final VoidCallback onTap;

  const _ShortcutTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _kCardBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _kTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey[600]),
            ],
          ),
        ),
      ),
    );
  }
}

class _HubFabs extends StatelessWidget {
  final VoidCallback onChat;
  final VoidCallback onAdd;

  const _HubFabs({required this.onChat, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _kTeal.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: FloatingActionButton.small(
            heroTag: 'hub_chat_fab',
            backgroundColor: _kTeal,
            foregroundColor: Colors.white,
            onPressed: onChat,
            child: const Icon(Icons.chat_bubble_rounded, size: 20),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _kOrangeFab.withValues(alpha: 0.45),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: FloatingActionButton(
            heroTag: 'hub_add_fab',
            backgroundColor: _kOrangeFab,
            foregroundColor: Colors.white,
            onPressed: onAdd,
            child: const Icon(Icons.add_rounded, size: 28),
          ),
        ),
      ],
    );
  }
}

class _SunGlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.28, size.height * 0.72);
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFDB813).withValues(alpha: 0.55),
          const Color(0xFFF97316).withValues(alpha: 0.22),
          const Color(0xFFF97316).withValues(alpha: 0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.7));
    canvas.drawCircle(center, size.width * 0.7, glow);

    final core = Paint()
      ..color = const Color(0xFFFDB813).withValues(alpha: 0.85);
    canvas.drawCircle(center, 28, core);

    final ringPaint = Paint()
      ..color = const Color(0xFFFDB813).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (var i = 1; i <= 4; i++) {
      final r = 40.0 + i * 28;
      _drawDashedCircle(canvas, center, r, ringPaint, dash: 8, gap: 6);
    }

    final rayPaint = Paint()
      ..color = const Color(0xFFFDB813).withValues(alpha: 0.25)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final angle = (i / 12) * math.pi * 2;
      final inner = Offset(
        center.dx + math.cos(angle) * 36,
        center.dy + math.sin(angle) * 36,
      );
      final outer = Offset(
        center.dx + math.cos(angle) * 70,
        center.dy + math.sin(angle) * 70,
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
