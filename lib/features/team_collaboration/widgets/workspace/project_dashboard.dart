import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/workspace_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/project_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/task_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/workspace/task_board_screen.dart';
import 'package:intl/intl.dart';

class ProjectDashboard extends ConsumerStatefulWidget {
  final String teamId;

  const ProjectDashboard({super.key, required this.teamId});

  @override
  ConsumerState<ProjectDashboard> createState() => _ProjectDashboardState();
}

class _ProjectDashboardState extends ConsumerState<ProjectDashboard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(workspaceControllerProvider.notifier).listenToTeamProjects(widget.teamId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final workspaceState = ref.watch(workspaceControllerProvider);
    final theme = Theme.of(context);

    if (workspaceState.isLoading && workspaceState.projects.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (workspaceState.error != null && workspaceState.projects.isEmpty) {
      return Center(
        child: Text('Hata: ${workspaceState.error}', style: TextStyle(color: theme.colorScheme.error)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projeler & Ar-Ge'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showCreateProjectDialog(context, ref),
          ),
        ],
      ),
      body: workspaceState.projects.isEmpty
          ? const Center(child: Text('Henüz proje oluşturulmamış.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: workspaceState.projects.length,
              itemBuilder: (context, index) {
                final project = workspaceState.projects[index];
                return _buildProjectCard(context, project, ref, theme);
              },
            ),
    );
  }

  Widget _buildProjectCard(BuildContext context, ProjectModel project, WidgetRef ref, ThemeData theme) {
    final progress = project.completionPercentage;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          ref.read(workspaceControllerProvider.notifier).selectProject(project);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TaskBoardScreen(projectId: project.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      project.name,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildStatusChip(project.status, theme),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                project.description,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('İlerleme', style: theme.textTheme.labelMedium),
                  Text('${(progress * 100).toInt()}%', style: theme.textTheme.labelMedium),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: progress == 1.0 ? Colors.green : theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flag, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('${project.activeMilestones.length} Aktif Aşama', style: theme.textTheme.bodySmall),
                    ],
                  ),
                  Text(
                    'Oluşturulma: ${DateFormat('dd MMM yyyy').format(project.createdAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(ProjectStatus status, ThemeData theme) {
    Color color;
    String text;

    switch (status) {
      case ProjectStatus.active:
        color = Colors.blue;
        text = 'Aktif';
        break;
      case ProjectStatus.completed:
        color = Colors.green;
        text = 'Tamamlandı';
        break;
      case ProjectStatus.archived:
        color = Colors.grey;
        text = 'Arşivlendi';
        break;
      case ProjectStatus.onHold:
        color = Colors.orange;
        text = 'Beklemede';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }

  void _showCreateProjectDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yeni Proje Oluştur'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Proje Adı'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descController,
              decoration: const InputDecoration(labelText: 'Açıklama'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.isNotEmpty) {
                ref.read(workspaceControllerProvider.notifier).createProject(
                  teamId: widget.teamId,
                  name: nameController.text,
                  description: descController.text,
                );
                Navigator.pop(context);
              }
            },
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
  }
}
