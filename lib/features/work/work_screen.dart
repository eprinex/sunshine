import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'controllers/task_controller.dart';
import 'models/task_item.dart';
import 'widgets/task_dialog.dart';
import 'widgets/folder_dialog.dart';

class WorkScreen extends ConsumerStatefulWidget {
  const WorkScreen({super.key});

  @override
  ConsumerState<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends ConsumerState<WorkScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isSelectionMode = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _toggleSelectionMode() {
    setState(() => _isSelectionMode = !_isSelectionMode);
    if (!_isSelectionMode) {
      ref.read(taskControllerProvider.notifier).clearSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskControllerProvider);
    final controller = ref.read(taskControllerProvider.notifier);
    final hasSelection = state.selectedIds.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Yapılacaklar ve Notlar'),
        actions: [
          if (_isSelectionMode && hasSelection)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Seçilenleri Sil'),
                    content: Text(
                      '${state.selectedIds.length} öğe silinecek. Emin misiniz?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('İptal'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Sil'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await controller.deleteSelected();
                  _toggleSelectionMode();
                }
              },
              tooltip: 'Seçilenleri Sil',
            ),
          IconButton(
            icon: Icon(
              _isSelectionMode
                  ? Icons.check_box
                  : Icons.check_box_outline_blank,
            ),
            onPressed: _toggleSelectionMode,
            tooltip: _isSelectionMode ? 'Seçimi İptal' : 'Toplu Seçim',
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'folder') {
                await showDialog(
                  context: context,
                  builder: (_) => const FolderDialog(),
                );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'folder',
                child: Row(
                  children: [
                    Icon(Icons.folder),
                    SizedBox(width: 8),
                    Text('Klasörler'),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.check_box), text: 'Görevler'),
            Tab(icon: Icon(Icons.note), text: 'Notlar'),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (state.folders.isNotEmpty)
                SizedBox(
                  height: 50,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    children: [
                      FilterChip(
                        label: const Text('Tümü'),
                        selected: state.activeFolder == null,
                        onSelected: (_) => controller.setActiveFolder(null),
                      ),
                      const SizedBox(width: 8),
                      ...state.folders.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(f),
                            selected: state.activeFolder == f,
                            onSelected: (_) => controller.setActiveFolder(f),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _TaskList(
                      type: TaskType.todo,
                      isSelectionMode: _isSelectionMode,
                    ),
                    _TaskList(
                      type: TaskType.note,
                      isSelectionMode: _isSelectionMode,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await showDialog(
            context: context,
            builder: (_) => TaskDialog(
              type: _tabController.index == 0 ? TaskType.todo : TaskType.note,
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: Text(_tabController.index == 0 ? 'Görev Ekle' : 'Not Ekle'),
      ),
    );
  }
}

class _TaskList extends ConsumerWidget {
  final TaskType type;
  final bool isSelectionMode;
  const _TaskList({required this.type, required this.isSelectionMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(taskControllerProvider);
    final controller = ref.read(taskControllerProvider.notifier);
    final items = type == TaskType.todo ? state.todos : state.notes;

    if (items.isEmpty) {
      return Center(
        child: Text(type == TaskType.todo ? 'Görev yok' : 'Not yok'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final task = items[i];
        final isSelected = state.selectedIds.contains(task.id);
        return Card(
          color: task.color.withOpacity(0.1),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: ListTile(
            leading: isSelectionMode
                ? Checkbox(
                    value: isSelected,
                    onChanged: (_) => controller.toggleSelection(task.id),
                  )
                : (type == TaskType.todo
                      ? Checkbox(
                          value: task.isCompleted,
                          onChanged: (_) => controller.toggleTask(task.id),
                        )
                      : Icon(Icons.note, color: task.color)),
            title: Text(
              task.title,
              style: TextStyle(
                decoration: task.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
                fontSize: task.fontSize,
                fontWeight: task.fontWeight,
                color: task.isCompleted ? Colors.grey : null,
              ),
            ),
            subtitle: task.description != null
                ? Text(
                    task.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )
                : null,
            trailing: isSelectionMode
                ? null
                : PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        await showDialog(
                          context: context,
                          builder: (_) => TaskDialog(task: task, type: type),
                        );
                      } else if (v == 'delete') {
                        await controller.deleteTask(task.id);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit),
                            SizedBox(width: 8),
                            Text('Düzenle'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete),
                            SizedBox(width: 8),
                            Text('Sil'),
                          ],
                        ),
                      ),
                    ],
                  ),
            onTap: isSelectionMode
                ? () => controller.toggleSelection(task.id)
                : (type == TaskType.todo
                      ? () => controller.toggleTask(task.id)
                      : null),
          ),
        );
      },
    );
  }
}
