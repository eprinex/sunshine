import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/workspace_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/task_model.dart';
import 'package:intl/intl.dart';

class TaskBoardScreen extends ConsumerWidget {
  final String projectId;
  
  const TaskBoardScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspaceState = ref.watch(workspaceControllerProvider);
    final theme = Theme.of(context);

    if (workspaceState.selectedProject == null) {
      return const Scaffold(body: Center(child: Text('Proje seçilmedi')));
    }

    final project = workspaceState.selectedProject!;
    final tasks = workspaceState.tasks;

    return Scaffold(
      appBar: AppBar(
        title: Text('${project.name} - Görevler'),
        actions: [
          IconButton(
            icon: const Icon(Icons.brush),
            tooltip: 'Çizim Alanına Geç',
            onPressed: () => context.push(
              '/design-canvas?drawingId=${project.id}&projectName=${Uri.encodeComponent(project.name)}',
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_task),
            onPressed: () => _showCreateTaskDialog(context, ref, project.id),
          ),
        ],
      ),
      body: Row(
        children: [
          _buildTaskColumn(context, 'Yapılacak', TaskStatus.todo, tasks, theme, ref),
          _buildTaskColumn(context, 'Devam Eden', TaskStatus.inProgress, tasks, theme, ref),
          _buildTaskColumn(context, 'İncelemede', TaskStatus.review, tasks, theme, ref),
          _buildTaskColumn(context, 'Tamamlandı', TaskStatus.done, tasks, theme, ref),
        ],
      ),
    );
  }

  Widget _buildTaskColumn(BuildContext context, String title, TaskStatus status, List<TaskModel> allTasks, ThemeData theme, WidgetRef ref) {
    final columnTasks = allTasks.where((t) => t.status == status).toList();

    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${columnTasks.length}', style: theme.textTheme.labelMedium),
                  ),
                ],
              ),
            ),
            Expanded(
              child: DragTarget<TaskModel>(
                onAcceptWithDetails: (details) {
                  ref.read(workspaceControllerProvider.notifier).updateTaskStatus(details.data.id, status);
                },
                builder: (context, candidateData, rejectedData) {
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: columnTasks.length,
                    itemBuilder: (context, index) {
                      final task = columnTasks[index];
                      return Draggable<TaskModel>(
                        data: task,
                        feedback: Material(
                          elevation: 8,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 250,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(task.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.5,
                          child: _buildTaskCard(task, theme),
                        ),
                        child: _buildTaskCard(task, theme),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(TaskModel task, ThemeData theme) {
    Color priorityColor;
    switch (task.priority) {
      case TaskPriority.urgent: priorityColor = Colors.red; break;
      case TaskPriority.high: priorityColor = Colors.orange; break;
      case TaskPriority.medium: priorityColor = Colors.blue; break;
      case TaskPriority.low: priorityColor = Colors.grey; break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: priorityColor, shape: BoxShape.circle),
                ),
                if (task.dueDate != null)
                  Text(
                    DateFormat('dd MMM').format(task.dueDate!),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: task.dueDate!.isBefore(DateTime.now()) ? Colors.red : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(task.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                task.description,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16),
                const SizedBox(width: 4),
                Text(
                  task.assignedTo != null ? 'Atandı' : 'Atanmadı',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateTaskDialog(BuildContext context, WidgetRef ref, String projectId) {
    final titleController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yeni Görev'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Görev Adı')),
            const SizedBox(height: 8),
            TextField(controller: descController, decoration: const InputDecoration(labelText: 'Açıklama')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          FilledButton(
            onPressed: () {
              if (titleController.text.isNotEmpty) {
                ref.read(workspaceControllerProvider.notifier).createTask(
                  projectId: projectId,
                  title: titleController.text,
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
