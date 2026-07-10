import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/direct_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_dm_chat_screen.dart';

class TeamDirectHubScreen extends ConsumerStatefulWidget {
  final String teamId;
  const TeamDirectHubScreen({super.key, required this.teamId});

  @override
  ConsumerState<TeamDirectHubScreen> createState() =>
      _TeamDirectHubScreenState();
}

class _TeamDirectHubScreenState extends ConsumerState<TeamDirectHubScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(directChatControllerProvider.notifier).watchHub(widget.teamId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(directChatControllerProvider);
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Aynı takımdaki üyelere kullanıcı adı ile mesaj isteği gönderin',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showSearchDialog(context),
                icon: const Icon(Icons.person_search_rounded, size: 18),
                label: const Text('Ara'),
              ),
            ],
          ),
        ),
        if (state.incomingRequests.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Gelen istekler',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          ...state.incomingRequests.map((req) => Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.mail_outline)),
                  title: Text(req.fromDisplayName),
                  subtitle: Text(
                    req.fromUsername != null
                        ? '@${req.fromUsername}'
                        : 'Sohbet isteği',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check_circle, color: Colors.green),
                        onPressed: () async {
                          final err = await ref
                              .read(directChatControllerProvider.notifier)
                              .acceptRequest(req);
                          if (!context.mounted) return;
                          if (err != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err)),
                            );
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.cancel, color: Colors.red),
                        onPressed: () => ref
                            .read(directChatControllerProvider.notifier)
                            .declineRequest(req.id),
                      ),
                    ],
                  ),
                ),
              )),
        ],
        if (state.outgoingRequests.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Gönderilen istekler (${state.outgoingRequests.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        Expanded(
          child: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.conversations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.forum_outlined,
                              size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            'Henüz kişisel sohbet yok',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _showSearchDialog(context),
                            child: const Text('Kullanıcı adı ile ara'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: state.conversations.length,
                      itemBuilder: (context, index) {
                        final conv = state.conversations[index];
                        return _ConversationTile(
                          conversation: conv,
                          currentUid: currentUid,
                          onTap: () => _openChat(conv),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  void _openChat(DmConversation conv) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeamDmChatScreen(
          teamId: widget.teamId,
          conversation: conv,
        ),
      ),
    );
    if (!mounted) return;
    ref.read(directChatControllerProvider.notifier).watchHub(widget.teamId);
  }

  void _showSearchDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kullanıcı adı ile ara'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'ornek_kullanici',
            prefixText: '@',
          ),
          autocorrect: false,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              final query = controller.text.trim();
              Navigator.pop(ctx);
              if (query.isEmpty) return;

              final profile = await ref
                  .read(directChatControllerProvider.notifier)
                  .searchTeammate(query);

              if (!context.mounted) return;
              if (profile == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Kullanıcı bulunamadı veya aynı takımda değil',
                    ),
                  ),
                );
                return;
              }

              _showRequestDialog(context, profile);
            },
            child: const Text('Ara'),
          ),
        ],
      ),
    );
  }

  void _showRequestDialog(BuildContext context, UserProfile profile) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(profile.displayName),
        content: Text(
          profile.username != null
              ? '@${profile.username} kullanıcısına sohbet isteği gönderilsin mi?'
              : 'Sohbet isteği gönderilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final err = await ref
                  .read(directChatControllerProvider.notifier)
                  .sendChatRequest(profile.uid);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    err ?? 'Sohbet isteği gönderildi',
                  ),
                ),
              );
            },
            child: const Text('İstek Gönder'),
          ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final DmConversation conversation;
  final String currentUid;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.conversation,
    required this.currentUid,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = conversation.otherDisplayName(currentUid);
    final username = conversation.otherUsername(currentUid);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?'),
        ),
        title: Text(name),
        subtitle: Text(
          username != null ? '@$username' : (conversation.lastMessage ?? ''),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
