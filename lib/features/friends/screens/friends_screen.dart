import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/friends/controllers/friends_controller.dart';
import 'package:sunshine_life_hub/features/friends/models/friend_models.dart';

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showMessage(String? error, String? success) {
    final msg = error ?? success;
    if (msg == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error != null ? Colors.red.shade700 : null,
      ),
    );
  }

  Future<void> _sendRequest() async {
    final username = _searchCtrl.text.trim();
    if (username.isEmpty) return;
    await ref.read(friendsControllerProvider.notifier).sendRequest(username);
    final s = ref.read(friendsControllerProvider);
    _showMessage(s.error, s.success);
    if (s.error == null) _searchCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(friendsControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Arkadaşlar'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(
              text: state.incoming.isEmpty
                  ? 'Arkadaşlar'
                  : 'Arkadaşlar (${state.friends.length})',
            ),
            Tab(
              text: state.incoming.isEmpty
                  ? 'İstekler'
                  : 'İstekler (${state.incoming.length})',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    autofocus: false,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendRequest(),
                    decoration: InputDecoration(
                      hintText: 'Kullanıcı adı ile ekle (@ali)',
                      prefixIcon: const Icon(Icons.person_add_alt_1_rounded),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _sendRequest,
                  child: const Text('Ekle'),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _FriendsList(
                  friends: state.friends,
                  loading: state.loading,
                  onRemove: (uid) async {
                    await ref
                        .read(friendsControllerProvider.notifier)
                        .remove(uid);
                    final s = ref.read(friendsControllerProvider);
                    _showMessage(s.error, s.success);
                  },
                ),
                _RequestsList(
                  incoming: state.incoming,
                  outgoing: state.outgoing,
                  onAccept: (id) async {
                    await ref
                        .read(friendsControllerProvider.notifier)
                        .accept(id);
                    final s = ref.read(friendsControllerProvider);
                    _showMessage(s.error, s.success);
                  },
                  onDecline: (id) async {
                    await ref
                        .read(friendsControllerProvider.notifier)
                        .decline(id);
                  },
                  accent: scheme.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FriendsList extends StatelessWidget {
  final List<FriendEntry> friends;
  final bool loading;
  final Future<void> Function(String uid) onRemove;

  const _FriendsList({
    required this.friends,
    required this.loading,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    if (loading && friends.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (friends.isEmpty) {
      return const Center(
        child: Text(
          'Henüz arkadaş yok.\nYukarıdan kullanıcı adı ile ekle.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      itemCount: friends.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final f = friends[i];
        return ListTile(
          leading: CircleAvatar(
            backgroundImage:
                f.photoUrl != null ? NetworkImage(f.photoUrl!) : null,
            child: f.photoUrl == null
                ? Text(
                    f.displayName.isNotEmpty
                        ? f.displayName[0].toUpperCase()
                        : '?',
                  )
                : null,
          ),
          title: Text(f.displayName),
          subtitle: f.username != null ? Text('@${f.username}') : null,
          trailing: IconButton(
            icon: const Icon(Icons.person_remove_outlined),
            tooltip: 'Kaldır',
            onPressed: () => onRemove(f.uid),
          ),
        );
      },
    );
  }
}

class _RequestsList extends StatelessWidget {
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
  final Future<void> Function(String id) onAccept;
  final Future<void> Function(String id) onDecline;
  final Color accent;

  const _RequestsList({
    required this.incoming,
    required this.outgoing,
    required this.onAccept,
    required this.onDecline,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    if (incoming.isEmpty && outgoing.isEmpty) {
      return const Center(child: Text('Bekleyen istek yok'));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      children: [
        if (incoming.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              'Gelen',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ...incoming.map(
            (r) => ListTile(
              leading: CircleAvatar(
                backgroundImage: r.fromPhotoUrl != null
                    ? NetworkImage(r.fromPhotoUrl!)
                    : null,
                child: r.fromPhotoUrl == null
                    ? Text(
                        r.fromDisplayName.isNotEmpty
                            ? r.fromDisplayName[0].toUpperCase()
                            : '?',
                      )
                    : null,
              ),
              title: Text(r.fromDisplayName),
              subtitle: r.fromUsername != null
                  ? Text('@${r.fromUsername}')
                  : const Text('Arkadaşlık isteği'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.check_circle, color: accent),
                    onPressed: () => onAccept(r.id),
                  ),
                  IconButton(
                    icon: const Icon(Icons.cancel_outlined),
                    onPressed: () => onDecline(r.id),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (outgoing.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 16, 12, 4),
            child: Text(
              'Gönderilen',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ...outgoing.map(
            (r) => ListTile(
              leading: const Icon(Icons.hourglass_top_rounded),
              title: Text(
                r.toDisplayName.isNotEmpty ? r.toDisplayName : 'Bekleyen istek',
              ),
              subtitle: const Text('İstek gönderildi'),
            ),
          ),
        ],
      ],
    );
  }
}
