import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';

class TeamFolderTrashScreen extends ConsumerStatefulWidget {
  final String teamId;
  final bool canEdit;

  const TeamFolderTrashScreen({
    super.key,
    required this.teamId,
    this.canEdit = true,
  });

  @override
  ConsumerState<TeamFolderTrashScreen> createState() =>
      _TeamFolderTrashScreenState();
}

class _TeamFolderTrashScreenState extends ConsumerState<TeamFolderTrashScreen> {
  bool _purging = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      setState(() => _purging = true);
      await ref
          .read(teamFolderControllerProvider.notifier)
          .purgeExpiredTrash(widget.teamId);
      if (mounted) setState(() => _purging = false);
    });
  }

  Future<void> _restore(TeamFolderItem item) async {
    await ref
        .read(teamFolderControllerProvider.notifier)
        .restoreItem(widget.teamId, item.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${item.name}" geri yüklendi')),
    );
  }

  Future<void> _permanentlyDelete(TeamFolderItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kalıcı Olarak Sil'),
        content: Text(
          '"${item.name}" kalıcı olarak silinecek.\nBu işlem geri alınamaz!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kalıcı Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await ref
          .read(teamFolderControllerProvider.notifier)
          .permanentlyDeleteItem(widget.teamId, item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${item.name}" kalıcı olarak silindi'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata: $e')),
      );
    }
  }

  Future<void> _emptyTrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çöp Kutusunu Boşalt'),
        content: const Text(
          'Tüm öğeler kalıcı olarak silinecek.\nBu işlem geri alınamaz!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tümünü Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    await ref
        .read(teamFolderControllerProvider.notifier)
        .emptyTrash(widget.teamId);

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Çöp kutusu boşaltıldı'),
        backgroundColor: Colors.red,
      ),
    );
  }

  IconData _iconFor(TeamFolderItem item) {
    if (item.isFolder) return Icons.folder_rounded;
    if (item.isCanvas) return Icons.draw_rounded;
    if (item.isPdf) return Icons.picture_as_pdf_rounded;
    if (item.isCanvas3d) return Icons.view_in_ar_rounded;
    return Icons.image_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final trashed = ref.watch(teamFolderControllerProvider).trashedItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Çöp Kutusu'),
        actions: [
          if (widget.canEdit && trashed.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_forever),
              tooltip: 'Tümünü Temizle',
              onPressed: _emptyTrash,
            ),
        ],
      ),
      body: _purging
          ? const Center(child: CircularProgressIndicator())
          : trashed.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 80,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Çöp kutusu boş',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Silinen öğeler 30 gün burada saklanır',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: trashed.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = trashed[i];
                    final daysLeft = item.trashDaysLeft;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          _iconFor(item),
                          color: item.colorValue != null
                              ? Color(item.colorValue!)
                              : Colors.grey,
                        ),
                        title: Text(item.name),
                        subtitle: Text(
                          '$daysLeft gün sonra otomatik silinecek',
                          style: TextStyle(
                            color: daysLeft <= 3
                                ? Colors.red
                                : Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                        trailing: widget.canEdit
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.restore,
                                      color: Colors.green,
                                    ),
                                    tooltip: 'Geri Yükle',
                                    onPressed: () => _restore(item),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_forever,
                                      color: Colors.red,
                                    ),
                                    tooltip: 'Kalıcı Sil',
                                    onPressed: () =>
                                        _permanentlyDelete(item),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    );
                  },
                ),
    );
  }
}
