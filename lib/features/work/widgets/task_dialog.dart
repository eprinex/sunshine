import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/task_controller.dart';
import '../models/task_item.dart';

class TaskDialog extends ConsumerStatefulWidget {
  final TaskItem? task;
  final TaskType type;
  const TaskDialog({super.key, this.task, required this.type});

  @override
  ConsumerState<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends ConsumerState<TaskDialog> {
  late TextEditingController _titleCtrl;
  late TextEditingController _descCtrl;
  late TaskPriority _priority;
  late Color _color;
  String? _folder;
  late double _fontSize;
  late FontWeight _fontWeight;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.task?.title ?? '');
    _descCtrl = TextEditingController(text: widget.task?.description ?? '');
    _priority = widget.task?.priority ?? TaskPriority.medium;
    _color = widget.task?.color ?? Colors.blue;
    _folder = widget.task?.folder;
    _fontSize = widget.task?.fontSize ?? 16.0;
    _fontWeight = widget.task?.fontWeight ?? FontWeight.normal;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    final controller = ref.read(taskControllerProvider.notifier);
    final item = TaskItem(
      id: widget.task?.id ?? '',
      title: title,
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      type: widget.type,
      priority: _priority,
      color: _color,
      folder: _folder,
      fontSize: _fontSize,
      fontWeight: _fontWeight,
      createdAt: widget.task?.createdAt ?? DateTime.now(),
      isCompleted: widget.task?.isCompleted ?? false,
    );

    if (widget.task == null) {
      await controller.addTask(item);
    } else {
      await controller.updateTask(widget.task!.id, item);
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskControllerProvider);
    final folders = state.folders;

    return AlertDialog(
      title: Text(widget.task == null ? (widget.type == TaskType.todo ? 'Görev Ekle' : 'Not Ekle') : 'Düzenle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Başlık *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(labelText: 'Açıklama', border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            const Text('Öncelik:', style: TextStyle(fontWeight: FontWeight.bold)),
            SegmentedButton<TaskPriority>(
              segments: const [
                ButtonSegment(value: TaskPriority.low, label: Text('Düşük'), icon: Icon(Icons.low_priority)),
                ButtonSegment(value: TaskPriority.medium, label: Text('Orta'), icon: Icon(Icons.remove)),
                ButtonSegment(value: TaskPriority.high, label: Text('Yüksek'), icon: Icon(Icons.priority_high)),
              ],
              selected: {_priority},
              onSelectionChanged: (v) => setState(() => _priority = v.first),
            ),
            const SizedBox(height: 12),
            const Text('Renk:', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 8,
              children: [
                Colors.blue,
                Colors.red,
                Colors.green,
                Colors.orange,
                Colors.purple,
                Colors.teal,
                Colors.pink,
                Colors.amber,
              ].map((c) => InkWell(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: _color == c ? Colors.black : Colors.transparent, width: 3),
                      ),
                    ),
                  )).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Yazı Boyutu:', style: TextStyle(fontWeight: FontWeight.bold)),
                Expanded(
                  child: Slider(
                    value: _fontSize,
                    min: 12,
                    max: 24,
                    divisions: 12,
                    label: _fontSize.toStringAsFixed(0),
                    onChanged: (v) => setState(() => _fontSize = v),
                  ),
                ),
              ],
            ),
            const Text('Yazı Kalınlığı:', style: TextStyle(fontWeight: FontWeight.bold)),
            SegmentedButton<FontWeight>(
              segments: const [
                ButtonSegment(value: FontWeight.normal, label: Text('Normal')),
                ButtonSegment(value: FontWeight.bold, label: Text('Kalın')),
              ],
              selected: {_fontWeight},
              onSelectionChanged: (v) => setState(() => _fontWeight = v.first),
            ),
            if (folders.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _folder,
                decoration: const InputDecoration(labelText: 'Klasör', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: null, child: Text('(Klasörsüz)')),
                  ...folders.map((f) => DropdownMenuItem(value: f, child: Text(f))),
                ],
                onChanged: (v) => setState(() => _folder = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
        ElevatedButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}
