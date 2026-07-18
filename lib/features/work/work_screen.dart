import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'controllers/task_controller.dart';
import 'models/task_item.dart';
import 'widgets/task_dialog.dart';
import 'widgets/quick_note_dialog.dart';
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
    _tabController.addListener(() => setState(() {}));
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
    final isNotesTab = _tabController.index == 1;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Notlarım'),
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
            Tab(icon: Icon(Icons.check_box_rounded), text: 'Görevler'),
            Tab(icon: Icon(Icons.sticky_note_2_rounded), text: 'Notlar'),
          ],
        ),
      ),
      body: Column(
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
                  ChoiceChip(
                    label: const Text('Tümü'),
                    selected: state.activeFolder == null,
                    onSelected: (selected) {
                      if (selected) controller.setActiveFolder(null);
                    },
                  ),
                  const SizedBox(width: 8),
                  ...state.folders.map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: state.activeFolder == f,
                        onSelected: (selected) {
                          // Seçili klasöre tekrar basınca Tümü'ye dön
                          controller.setActiveFolder(selected ? f : null);
                        },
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
                _NoteGrid(isSelectionMode: _isSelectionMode),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (isNotesTab) {
            // Notlar için hızlı not dialog'u
            await showDialog(
              context: context,
              builder: (_) => const QuickNoteDialog(),
            );
          } else {
            // Görevler için standart dialog
            await showDialog(
              context: context,
              builder: (_) => const TaskDialog(type: TaskType.todo),
            );
          }
        },
        icon: Icon(
          isNotesTab ? Icons.sticky_note_2_rounded : Icons.add_task_rounded,
        ),
        label: Text(isNotesTab ? 'Not Ekle' : 'Görev Ekle'),
      ),
    );
  }
}

// ─── GÖREV LİSTESİ ──────────────────────────────────────────────────────────

class _TaskList extends ConsumerWidget {
  final TaskType type;
  final bool isSelectionMode;
  const _TaskList({required this.type, required this.isSelectionMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(taskControllerProvider);
    final controller = ref.read(taskControllerProvider.notifier);
    final items = state.todos;

    if (items.isEmpty) {
      final inFolder = state.activeFolder != null;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              inFolder ? Icons.folder_open_rounded : Icons.task_alt_rounded,
              size: 64,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 12),
            Text(
              inFolder
                  ? '"${state.activeFolder}" klasörü boş'
                  : 'Henüz görev yok',
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
              textAlign: TextAlign.center,
            ),
            if (inFolder) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => controller.setActiveFolder(null),
                child: const Text('Tümüne dön'),
              ),
            ],
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final task = items[i];
        final isSelected = state.selectedIds.contains(task.id);
        return Card(
          color: task.color.withValues(alpha: 0.1),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: ListTile(
            leading: isSelectionMode
                ? Checkbox(
                    value: isSelected,
                    onChanged: (_) => controller.toggleSelection(task.id),
                  )
                : Checkbox(
                    value: task.isCompleted,
                    onChanged: (_) => controller.toggleTask(task.id),
                  ),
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
                          builder: (_) =>
                              TaskDialog(task: task, type: TaskType.todo),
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
                : () => controller.toggleTask(task.id),
          ),
        );
      },
    );
  }
}

// ─── NOT GRID'İ ─────────────────────────────────────────────────────────────

class _NoteGrid extends ConsumerWidget {
  final bool isSelectionMode;
  const _NoteGrid({required this.isSelectionMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(taskControllerProvider);
    final controller = ref.read(taskControllerProvider.notifier);
    final notes = state.notes;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (notes.isEmpty) {
      final inFolder = state.activeFolder != null;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              inFolder
                  ? Icons.folder_open_rounded
                  : Icons.sticky_note_2_rounded,
              size: 64,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 12),
            Text(
              inFolder
                  ? '"${state.activeFolder}" klasörü boş'
                  : 'Henüz not yok',
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              inFolder
                  ? 'Tüm notları görmek için Tümü\'ye dönün'
                  : 'Sağ alttaki butona basarak not ekleyin',
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
              textAlign: TextAlign.center,
            ),
            if (inFolder) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => controller.setActiveFolder(null),
                child: const Text('Tümüne dön'),
              ),
            ],
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: notes.length,
      itemBuilder: (context, i) {
        final note = notes[i];
        final isSelected = state.selectedIds.contains(note.id);

        return GestureDetector(
          onTap: isSelectionMode
              ? () => controller.toggleSelection(note.id)
              : () async {
                  await showDialog(
                    context: context,
                    builder: (_) => QuickNoteDialog(task: note),
                  );
                },
          onLongPress: () {
            if (!isSelectionMode) {
              controller.toggleSelection(note.id);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: note.color,
              borderRadius: BorderRadius.circular(16),
              border: isSelected
                  ? Border.all(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2.5,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Seçim işareti
                if (isSelectionMode)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : Colors.white.withValues(alpha: 0.7),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              size: 14,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),

                // Not içeriği
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Başlık
                      Text(
                        note.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.grey[900],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (note.description != null &&
                          note.description!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Expanded(
                          child: Text(
                            note.description!,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.white70 : Colors.grey[700],
                              height: 1.4,
                            ),
                            overflow: TextOverflow.fade,
                          ),
                        ),
                      ] else
                        const Spacer(),

                      if (note.attachments.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.attach_file,
                              size: 14,
                              color: isDark ? Colors.white70 : Colors.grey[700],
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '${note.attachments.length} dosya',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? Colors.white70
                                    : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],

                      // Tarih
                      Text(
                        _formatDate(note.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white38 : Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ),

                // Sil butonu (seçim modu değilken)
                if (!isSelectionMode)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert,
                        size: 18,
                        color: isDark ? Colors.white38 : Colors.grey[500],
                      ),
                      onSelected: (v) async {
                        if (v == 'edit') {
                          await showDialog(
                            context: context,
                            builder: (_) => QuickNoteDialog(task: note),
                          );
                        } else if (v == 'delete') {
                          await controller.deleteTask(note.id);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 18),
                              SizedBox(width: 8),
                              Text('Düzenle'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, size: 18),
                              SizedBox(width: 8),
                              Text('Sil'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return 'Bugün';
    if (diff.inDays == 1) return 'Dün';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';
    return '${dt.day}.${dt.month}.${dt.year}';
  }
}
