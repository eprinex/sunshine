import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/meal_menu_admin_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/direct_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/role_badge.dart';

class TeamMembersScreen extends ConsumerWidget {
  final String teamId;
  const TeamMembersScreen({super.key, required this.teamId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamState = ref.watch(teamControllerProvider);
    final team = teamState.activeTeam;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final myRole = team?.getRole(currentUid);
    final isCaptain = myRole == TeamRole.captain;

    if (team == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final members = team.memberList
      ..sort((a, b) {
        const order = {
          TeamRole.captain: 0,
          TeamRole.senior: 1,
          TeamRole.support: 2,
          TeamRole.member: 3,
        };
        return (order[a.role] ?? 3).compareTo(order[b.role] ?? 3);
      });

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: members.length,
            itemBuilder: (context, index) {
              final member = members[index];
              final isMe = member.uid == currentUid;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: member.photoUrl != null
                        ? NetworkImage(member.photoUrl!)
                        : null,
                    child: member.photoUrl == null
                        ? Text(member.displayName.isNotEmpty
                            ? member.displayName[0].toUpperCase()
                            : '?')
                        : null,
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          member.displayName + (isMe ? ' (Ben)' : ''),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      RoleBadge(role: member.role),
                    ],
                  ),
                  trailing: isMe
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!member.isSupport)
                              IconButton(
                                icon: const Icon(Icons.chat_bubble_outline),
                                tooltip: 'Kişisel sohbet isteği',
                                onPressed: () =>
                                    _sendDmRequest(context, ref, member),
                              ),
                            if (isCaptain && !member.isSupport)
                              PopupMenuButton<String>(
                                onSelected: (value) => _handleAction(
                                    context, ref, member, value),
                                itemBuilder: (_) => [
                                  if (member.role != TeamRole.captain)
                                    const PopupMenuItem(
                                      value: 'captain',
                                      child: Text('Kaptan Yap'),
                                    ),
                                  if (member.role != TeamRole.senior)
                                    const PopupMenuItem(
                                      value: 'senior',
                                      child: Text('Kıdemli Yap'),
                                    ),
                                  if (member.role != TeamRole.member)
                                    const PopupMenuItem(
                                      value: 'member',
                                      child: Text('Üye Yap'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'remove',
                                    child: Text('Takımdan Çıkar',
                                        style: TextStyle(color: Colors.red)),
                                  ),
                                ],
                              ),
                            if (isCaptain && member.isSupport)
                              IconButton(
                                icon: const Icon(Icons.person_remove,
                                    color: Colors.red),
                                tooltip: 'Takımdan çıkar',
                                onPressed: () => _handleAction(
                                    context, ref, member, 'remove'),
                              ),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
        if (isCaptain)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () => _showAddMemberDialog(context, ref),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Üye Ekle'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            MealMenuAdminScreen(teamId: teamId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.restaurant_menu_rounded),
                  label: const Text('Yemek Menüsü (Admin)'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _sendDmRequest(
      BuildContext context, WidgetRef ref, TeamMember member) async {
    ref.read(directChatControllerProvider.notifier).watchHub(teamId);
    final err = await ref
        .read(directChatControllerProvider.notifier)
        .sendChatRequest(member.uid);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? '${member.displayName} kullanıcısına istek gönderildi'),
      ),
    );
  }

  void _handleAction(
      BuildContext context, WidgetRef ref, TeamMember member, String action) {
    final notifier = ref.read(teamControllerProvider.notifier);
    switch (action) {
      case 'captain':
        notifier.updateRole(member.uid, TeamRole.captain);
        break;
      case 'senior':
        notifier.updateRole(member.uid, TeamRole.senior);
        break;
      case 'member':
        notifier.updateRole(member.uid, TeamRole.member);
        break;
      case 'remove':
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Üyeyi Çıkar'),
            content: Text('${member.displayName} takımdan çıkarılsın mı?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () {
                  notifier.removeMember(member.uid);
                  Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Çıkar'),
              ),
            ],
          ),
        );
        break;
    }
  }

  void _showAddMemberDialog(BuildContext context, WidgetRef ref) {
    final searchController = TextEditingController();
    List<Map<String, dynamic>> results = [];
    String? searchError;
    bool searched = false;
    bool searching = false;

    Future<void> runSearch(void Function(void Function()) setDialogState) async {
      final query = searchController.text.trim();
      if (query.length < 2) {
        setDialogState(() {
          searchError = 'En az 2 karakter girin';
          results = [];
          searched = false;
        });
        return;
      }
      setDialogState(() {
        searching = true;
        searchError = null;
      });
      final r = await ref.read(teamControllerProvider.notifier).searchUsers(query);
      final team = ref.read(teamControllerProvider).activeTeam;
      final memberIds = team?.members.keys.toSet() ?? {};
      setDialogState(() {
        searching = false;
        searched = true;
        results = r.users
            .where((u) => !memberIds.contains(u['uid']))
            .toList();
        searchError = r.error;
      });
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Üye Ekle'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    labelText: 'İsim veya e-posta ile ara',
                    hintText: 'örn. ahmet veya mail@domain.com',
                    border: const OutlineInputBorder(),
                    suffixIcon: searching
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            icon: const Icon(Icons.search),
                            onPressed: searching
                                ? null
                                : () => runSearch(setDialogState),
                          ),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => runSearch(setDialogState),
                ),
                const SizedBox(height: 8),
                Text(
                  'Davet edilecek kişinin uygulamaya en az bir kez giriş yapmış olması gerekir.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                if (searchError != null)
                  Text(
                    searchError!,
                    style: TextStyle(fontSize: 13, color: Colors.red.shade700),
                  ),
                if (searched && searchError == null && results.isEmpty)
                  Text(
                    'Kullanıcı bulunamadı. İsim veya e-postayı kontrol edin.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                if (results.isNotEmpty)
                  SizedBox(
                    height: 200,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final user = results[i];
                        final name = user['displayName'] as String? ?? '';
                        final email = user['email'] as String? ?? '';
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: user['photoUrl'] != null
                                ? NetworkImage(user['photoUrl'] as String)
                                : null,
                            child: user['photoUrl'] == null
                                ? Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : (email.isNotEmpty ? email[0].toUpperCase() : '?'),
                                  )
                                : null,
                          ),
                          title: Text(name.isNotEmpty ? name : email),
                          subtitle: name.isNotEmpty ? Text(email) : null,
                          onTap: () {
                            ref.read(teamControllerProvider.notifier).addMember(
                                  uid: user['uid'] as String,
                                  displayName: name.isNotEmpty ? name : email,
                                  photoUrl: user['photoUrl'] as String?,
                                );
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${name.isNotEmpty ? name : email} takıma eklendi',
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      ),
    );
  }
}
