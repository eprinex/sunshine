import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_storage_service.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_draw_screen.dart';

class TeamFolderScreen extends ConsumerWidget {
  final String teamId;
  const TeamFolderScreen({super.key, required this.teamId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderState = ref.watch(teamFolderControllerProvider);
    final teamState = ref.watch(teamControllerProvider);
    final currentMember = teamState.activeTeam?.getMember(
      FirebaseAuth.instance.currentUser?.uid ?? '',
    );
    final canEdit = currentMember?.canEdit ?? false;

    if (folderState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final items = folderState.currentItems;

    return Column(
      children: [
        if (folderState.breadcrumb.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                InkWell(
                  onTap: () =>
                      ref.read(teamFolderControllerProvider.notifier).navigateToRoot(),
                  child: const Icon(Icons.home, size: 20),
                ),
                ...folderState.breadcrumb.asMap().entries.map((entry) {
                  final folderId = entry.value;
                  final folder = folderState.allItems
                      .where((i) => i.id == folderId)
                      .firstOrNull;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chevron_right, size: 16),
                      Text(folder?.name ?? '...', style: const TextStyle(fontSize: 14)),
                    ],
                  );
                }),
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? _buildEmptyState(context, ref, canEdit)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    return _FolderItemCard(
                      item: items[index],
                      teamId: teamId,
                      canEdit: canEdit,
                    );
                  },
                ),
        ),
        if (canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showCreateFolderDialog(context, ref),
                    icon: const Icon(Icons.create_new_folder),
                    label: const Text('Klasör'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _createCanvasProject(context, ref),
                    icon: const Icon(Icons.draw),
                    label: const Text('Kanvas'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImageProject(context, ref),
                    icon: const Icon(Icons.image),
                    label: const Text('Resim'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref, bool canEdit) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'Bu klasör boş',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          if (canEdit) ...[
            const SizedBox(height: 16),
            Text(
              'Klasör, kanvas veya resim ekleyin',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            ),
          ],
        ],
      ),
    );
  }

  void _showCreateFolderDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Klasör'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Klasör adı',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                ref
                    .read(teamFolderControllerProvider.notifier)
                    .createFolder(teamId, controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
  }

  Future<void> _createCanvasProject(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Kanvas'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Proje adı',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      ref.read(teamFolderControllerProvider.notifier).createCanvasProject(teamId, name);
    }
  }

  Future<void> _pickImageProject(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(source: ImageSource.gallery);
    if (xFile == null) return;

    final storage = TeamStorageService();
    final url = await storage.uploadImage(teamId, File(xFile.path));
    final name = xFile.name.split('.').first;

    ref
        .read(teamFolderControllerProvider.notifier)
        .createImageProject(teamId, name, url);
  }
}

class _FolderItemCard extends ConsumerWidget {
  final TeamFolderItem item;
  final String teamId;
  final bool canEdit;

  const _FolderItemCard({
    required this.item,
    required this.teamId,
    required this.canEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = item.isFolder
        ? Icons.folder_rounded
        : item.isCanvas
            ? Icons.draw_rounded
            : Icons.image_rounded;
    final iconColor = item.isFolder
        ? const Color(0xFFF59E0B)
        : item.isCanvas
            ? const Color(0xFF6366F1)
            : const Color(0xFF10B981);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withAlpha(30),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(item.name),
        subtitle: Text(
          item.isFolder
              ? '${item.childIds.length} öğe'
              : item.isCanvas
                  ? 'Kanvas projesi'
                  : 'Resim projesi',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        trailing: canEdit
            ? PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') {
                    ref
                        .read(teamFolderControllerProvider.notifier)
                        .deleteItem(teamId, item.id);
                  } else if (value == 'rename') {
                    _showRenameDialog(context, ref);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'rename', child: Text('Yeniden Adlandır')),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Sil', style: TextStyle(color: Colors.red)),
                  ),
                ],
              )
            : null,
        onTap: () {
          if (item.isFolder) {
            ref
                .read(teamFolderControllerProvider.notifier)
                .navigateToFolder(item.id, item.name);
          } else if (item.isProject && item.projectId != null) {
            final teamState = ref.read(teamControllerProvider);
            final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
            final role = teamState.activeTeam?.getRole(uid) ?? TeamRole.member;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TeamDrawScreen(
                  teamId: teamId,
                  projectId: item.projectId!,
                  projectName: item.name,
                  imagePath: item.imagePath,
                  role: role,
                ),
              ),
            );
          }
        },
      ),
    );
  }

  void _showRenameDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController(text: item.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeniden Adlandır'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Yeni ad',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                ref
                    .read(teamFolderControllerProvider.notifier)
                    .renameItem(teamId, item.id, controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}
