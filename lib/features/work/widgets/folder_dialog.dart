import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/task_controller.dart';

class FolderDialog extends ConsumerStatefulWidget {
  const FolderDialog({super.key});

  @override
  ConsumerState<FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends ConsumerState<FolderDialog> {
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _addFolder() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    await ref.read(taskControllerProvider.notifier).addFolder(name);
    _nameCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskControllerProvider);
    final folders = state.folders;

    return AlertDialog(
      title: const Text('Klasör Yönetimi'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Yeni Klasör',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addFolder(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _addFolder,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (folders.isEmpty)
              const Text('Henüz klasör yok.')
            else
              ...folders.map((f) => ListTile(
                    leading: const Icon(Icons.folder),
                    title: Text(f),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Klasörü Sil'),
                            content: Text('$f klasörünü silmek istediğinize emin misiniz? İçindeki görevler klasörsüz olacak.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
                              ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await ref.read(taskControllerProvider.notifier).deleteFolder(f);
                        }
                      },
                    ),
                  )),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
      ],
    );
  }
}
