import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/chat/conversations_service.dart';
import 'package:sunshine_life_hub/features/friends/controllers/friends_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_dm_chat_screen.dart';

const _kTeal = Color(0xFF2DD4BF);

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _service = ConversationsService();
  List<ConversationEntry> _entries = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusManager.instance.primaryFocus?.unfocus();
      _reload();
    });
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final teams = ref.read(teamControllerProvider).teams;
      final list = await _service.loadAll(teams);
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openEntry(ConversationEntry entry) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (entry.kind == ConversationKind.teamChat) {
      context.push(
        '/team-collaboration?teamId=${entry.teamId}&tab=chat',
      );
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
    if (mounted) _reload();
  }

  Future<void> _startNewChat() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final teams = ref.read(teamControllerProvider).teams;
    final friends = ref.read(friendsControllerProvider).friends;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final candidates = <_ChatCandidate>[];
    final seen = <String>{};

    for (final f in friends) {
      if (seen.add(f.uid)) {
        candidates.add(
          _ChatCandidate(
            uid: f.uid,
            displayName: f.displayName,
            username: f.username,
            photoUrl: f.photoUrl,
            source: 'Arkadaş',
          ),
        );
      }
    }

    for (final team in teams) {
      for (final m in team.members.values) {
        if (m.uid == uid) continue;
        if (!seen.add(m.uid)) continue;
        candidates.add(
          _ChatCandidate(
            uid: m.uid,
            displayName: m.displayName,
            username: null,
            photoUrl: m.photoUrl,
            source: team.name,
          ),
        );
      }
    }

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sohbet başlatmak için arkadaş veya takım üyesi ekleyin',
          ),
        ),
      );
      return;
    }

    candidates.sort(
      (a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );

    final picked = await showModalBottomSheet<_ChatCandidate>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return _NewChatPicker(candidates: candidates);
      },
    );
    if (picked == null || !mounted) return;
    await _beginChatWith(picked, teams);
  }

  Future<void> _beginChatWith(
    _ChatCandidate person,
    List<Team> teams,
  ) async {
    final existing = await _service.findExistingDm(teams, person.uid);
    if (!mounted) return;

    if (existing != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TeamDmChatScreen(
            teamId: existing.teamId,
            conversation: existing.conversation,
          ),
        ),
      );
      if (mounted) _reload();
      return;
    }

    final shared = _service.sharedTeams(teams, person.uid);
    if (shared.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bu kişiyle ortak takımınız yok. Önce aynı takımda olun, '
            'ardından sohbet isteği gönderebilirsiniz.',
          ),
        ),
      );
      return;
    }

    Team team;
    if (shared.length == 1) {
      team = shared.first;
    } else {
      final chosen = await showDialog<Team>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Takım seç'),
          children: [
            for (final t in shared)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, t),
                child: Text(t.name),
              ),
          ],
        ),
      );
      if (chosen == null || !mounted) return;
      team = chosen;
    }

    final err = await _service.sendChatRequest(team.id, person.uid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              'Sohbet isteği ${person.displayName} kullanıcısına gönderildi',
        ),
      ),
    );
    if (err == null) {
      context.push(
        '/team-collaboration?teamId=${team.id}&tab=dm',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final friendsState = ref.watch(friendsControllerProvider);
    final pending = friendsState.incoming.length;
    // Refresh when teams finish loading
    ref.listen(teamControllerProvider, (prev, next) {
      if (prev?.teams.length != next.teams.length ||
          (prev?.isLoading == true && next.isLoading == false)) {
        _reload();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Konuşmalarım'),
        actions: [
          IconButton(
            tooltip: 'Arkadaşlar',
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              context.push('/friends');
            },
            icon: Badge(
              isLabelVisible: pending > 0,
              label: Text(pending > 9 ? '9+' : '$pending'),
              child: const Icon(Icons.people_alt_rounded),
            ),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startNewChat,
        backgroundColor: _kTeal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.chat_bubble_outline_rounded),
        label: const Text('Yeni sohbet'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: _entries.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.55,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.forum_outlined,
                                        size: 64,
                                        color: Colors.grey.shade400,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Henüz konuşma yok',
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Takım sohbetleri ve kişisel mesajlar burada listelenir.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton.tonalIcon(
                                        onPressed: _startNewChat,
                                        icon: const Icon(Icons.add_comment_rounded),
                                        label: const Text('Yeni sohbet başlat'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                          itemCount: _entries.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                          itemBuilder: (context, i) {
                            final e = _entries[i];
                            final isTeam = e.kind == ConversationKind.teamChat;
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isTeam
                                      ? _kTeal.withValues(alpha: 0.2)
                                      : Colors.indigo.withValues(alpha: 0.15),
                                  child: Icon(
                                    isTeam
                                        ? Icons.groups_rounded
                                        : Icons.person_rounded,
                                    color: isTeam ? _kTeal : Colors.indigo,
                                  ),
                                ),
                                title: Text(
                                  e.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  e.lastMessage?.isNotEmpty == true
                                      ? e.lastMessage!
                                      : (e.subtitle ?? ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => _openEntry(e),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

class _ChatCandidate {
  final String uid;
  final String displayName;
  final String? username;
  final String? photoUrl;
  final String source;

  const _ChatCandidate({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.photoUrl,
    required this.source,
  });
}

class _NewChatPicker extends StatefulWidget {
  final List<_ChatCandidate> candidates;

  const _NewChatPicker({required this.candidates});

  @override
  State<_NewChatPicker> createState() => _NewChatPickerState();
}

class _NewChatPickerState extends State<_NewChatPicker> {
  final _filter = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.candidates.where((c) {
      if (_q.isEmpty) return true;
      final hay =
          '${c.displayName} ${c.username ?? ''} ${c.source}'.toLowerCase();
      return hay.contains(_q);
    }).toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Yeni sohbet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _filter,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: 'İsim veya kullanıcı adı ara',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('Eşleşen kişi yok'))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final c = filtered[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: c.photoUrl != null
                                ? NetworkImage(c.photoUrl!)
                                : null,
                            child: c.photoUrl == null
                                ? Text(
                                    c.displayName.isNotEmpty
                                        ? c.displayName[0].toUpperCase()
                                        : '?',
                                  )
                                : null,
                          ),
                          title: Text(c.displayName),
                          subtitle: Text(
                            c.username != null
                                ? '@${c.username} · ${c.source}'
                                : c.source,
                          ),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
