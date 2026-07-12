import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_home_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/team_create_dialog.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/inactive_team_dialog.dart';

class TeamListScreen extends ConsumerWidget {
  const TeamListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamState = ref.watch(teamControllerProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            // go() ile stack silinmişse pop siyah ekran verir → ana menüye git
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: const Text('Takımlarım'),
      ),
      body: teamState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : teamState.teams.isEmpty
              ? _buildEmptyState(context, ref)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: teamState.teams.length,
                  itemBuilder: (context, index) {
                    final team = teamState.teams[index];
                    return _TeamCard(team: team);
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateDialog(context, ref),
        icon: const Icon(Icons.group_add),
        label: const Text('Takım Oluştur'),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.groups_outlined, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Henüz bir takımınız yok',
            style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Text(
            'Yeni bir takım oluşturun veya davet bekleyin',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _showCreateDialog(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Takım Oluştur'),
          ),
        ],
      ),
    );
  }

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => const TeamCreateDialog(),
    );
  }
}

class _TeamCard extends ConsumerWidget {
  final Team team;
  const _TeamCard({required this.team});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (!team.active) {
            showInactiveTeamDialog(context, team: team);
            return;
          }
          ref.read(teamControllerProvider.notifier).selectTeam(team);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeamHomeScreen(teamId: team.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: team.active
                      ? const Color(0xFF06B6D4).withAlpha(30)
                      : Colors.orange.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  team.active ? Icons.groups_rounded : Icons.lock_outline,
                  color: team.active
                      ? const Color(0xFF06B6D4)
                      : Colors.orange,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      team.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      team.active
                          ? '${team.memberCount} üye'
                          : 'Pasif — erişim kısıtlı · Desteğe yazın',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: team.active
                            ? Colors.grey.shade600
                            : Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
