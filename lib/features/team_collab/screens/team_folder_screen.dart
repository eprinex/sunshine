import 'dart:io';
import 'package:file_picker/file_picker.dart';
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
import 'package:sunshine_life_hub/features/team_collab/screens/team_folder_trash_screen.dart';
import 'package:sunshine_life_hub/features/annotate/services/pdf_page_renderer.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/documents/services/document_share_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/features/work/models/task_item.dart';

import 'package:sunshine_life_hub/features/team_collab/widgets/team_folder_dialogs.dart';
import 'package:sunshine_life_hub/widgets/project_thumbnail.dart';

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
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isCaptain = currentMember?.isCaptain ?? false;

    if (folderState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final items = folderState.visibleItems(uid, isCaptain: isCaptain);

    final trashCount = folderState.trashedItems.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: folderState.breadcrumb.isNotEmpty
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => ref
                                  .read(teamFolderControllerProvider.notifier)
                                  .navigateToRoot(),
                              child: const Icon(Icons.home, size: 20),
                            ),
                            ...folderState.breadcrumb.asMap().entries.map((
                              entry,
                            ) {
                              final index = entry.key;
                              final folderId = entry.value;
                              final folder = folderState.allItems
                                  .where((i) => i.id == folderId)
                                  .firstOrNull;
                              final isLast =
                                  index == folderState.breadcrumb.length - 1;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.chevron_right, size: 16),
                                  InkWell(
                                    onTap: isLast
                                        ? null
                                        : () => ref
                                              .read(
                                                teamFolderControllerProvider
                                                    .notifier,
                                              )
                                              .navigateToBreadcrumbIndex(index),
                                    child: Text(
                                      folder?.name ?? '...',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: isLast
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                        color: isLast ? null : Colors.blueGrey,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              IconButton(
                tooltip: 'Çöp Kutusu',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TeamFolderTrashScreen(
                        teamId: teamId,
                        canEdit: canEdit,
                      ),
                    ),
                  );
                },
                icon: Badge(
                  isLabelVisible: trashCount > 0,
                  label: Text('$trashCount'),
                  child: const Icon(Icons.delete_outline),
                ),
              ),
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
                      isCaptain: isCaptain,
                      uid: uid,
                    );
                  },
                ),
        ),
        if (canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showCreateFolderDialog(context, ref),
                  icon: const Icon(Icons.create_new_folder),
                  label: const Text('Klasör'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _createCanvasProject(context, ref),
                  icon: const Icon(Icons.draw),
                  label: const Text('2D Kanvas'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickImageProject(context, ref),
                  icon: const Icon(Icons.image),
                  label: const Text('Resim'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickPdfProject(context, ref),
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('PDF'),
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
              'Klasör, kanvas, resim veya PDF ekleyin',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showCreateFolderDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final team = ref.read(teamControllerProvider).activeTeam;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final members = team?.members.values.toList() ?? [];
    final isCaptain = team?.getMember(uid)?.isCaptain ?? false;
    final input = await showCreateTeamFolderDialog(
      context,
      members: members,
      currentUid: uid,
      isCaptain: isCaptain,
    );
    if (input == null) return;
    await ref
        .read(teamFolderControllerProvider.notifier)
        .createFolder(
          teamId,
          name: input.name,
          note: input.note,
          colorValue: input.colorValue,
          accessAll: input.accessAll,
          viewerIds: input.viewerIds,
          editorIds: input.editorIds,
        );
  }

  // ignore: unused_element
  Future<void> _createCanvas3dProject(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final input = await showCreateTeamProjectDialog(
      context,
      title: 'Yeni 3D Çizim Kanvası',
    );
    if (input == null) return;
    await ref
        .read(teamFolderControllerProvider.notifier)
        .createCanvas3dProject(
          teamId,
          input.name,
          projectDate: input.date,
          projectNote: input.note,
        );
  }

  Future<void> _createCanvasProject(BuildContext context, WidgetRef ref) async {
    final input = await showCreateTeamProjectDialog(
      context,
      title: 'Yeni Kanvas',
    );
    if (input == null) return;
    await ref
        .read(teamFolderControllerProvider.notifier)
        .createCanvasProject(
          teamId,
          input.name,
          projectDate: input.date,
          projectNote: input.note,
        );
  }

  Future<void> _pickImageProject(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 90,
    );
    if (xFile == null) return;
    if (!context.mounted) return;

    final input = await showCreateTeamProjectDialog(
      context,
      title: 'Yeni Resim Projesi',
    );
    if (input == null) return;
    if (!context.mounted) return;

    // Show loading dialog during upload
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Expanded(child: Text('Resim yükleniyor, lütfen bekleyin...')),
            ],
          ),
        ),
      );
    }

    try {
      final storage = TeamStorageService();
      final url = await storage.uploadImage(teamId, File(xFile.path));

      await ref
          .read(teamFolderControllerProvider.notifier)
          .createImageProject(
            teamId,
            input.name,
            url,
            projectDate: input.date,
            projectNote: input.note,
          );

      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Resim başarıyla eklendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Resim yüklenemedi: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _pickPdfProject(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null) return;
    final pdfFile = File(path);

    var pageIndex = 0;
    var pageCount = 1;
    try {
      pageCount = await PdfPageRenderer.countPages(pdfFile);
      if (!context.mounted) return;
      if (pageCount > 1) {
        final selected = await showDialog<int>(
          context: context,
          builder: (ctx) {
            var current = 0;
            return StatefulBuilder(
              builder: (ctx, setLocal) => AlertDialog(
                title: const Text('Sayfa seç'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Bu PDF $pageCount sayfa. Ölçüm tek sayfa üzerinde yapılır.',
                    ),
                    const SizedBox(height: 12),
                    DropdownButton<int>(
                      value: current,
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < pageCount; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('Sayfa ${i + 1}'),
                          ),
                      ],
                      onChanged: (v) => setLocal(() => current = v ?? 0),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('İptal'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, current),
                    child: const Text('Devam'),
                  ),
                ],
              ),
            );
          },
        );
        if (selected == null) return;
        pageIndex = selected;
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF okunamadı: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!context.mounted) return;
    final input = await showCreateTeamProjectDialog(
      context,
      title: 'Yeni PDF Projesi',
    );
    if (input == null) return;
    if (!context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Expanded(child: Text('PDF işleniyor ve yükleniyor...')),
          ],
        ),
      ),
    );

    try {
      final render = await PdfPageRenderer.renderPage(
        pdfFile: pdfFile,
        pageIndex: pageIndex,
        knownPageCount: pageCount,
        copySource: false,
      );
      final storage = TeamStorageService();
      // Only wait for the sharp page render upload; the full-size raw PDF is
      // uploaded in the background and attached to the project when ready.
      final imageUrl = await storage.uploadImage(
        teamId,
        File(render.imagePath),
        maxDimension: 3500,
        quality: 88,
      );

      final created = await ref
          .read(teamFolderControllerProvider.notifier)
          .createPdfProject(
            teamId,
            input.name,
            imageUrl,
            pageIndex: render.pageIndex,
            pageCount: render.pageCount,
            projectDate: input.date,
            projectNote: input.note,
          );
      if (created.projectId != null) {
        TeamFolderService().attachRawPdfInBackground(
          teamId: teamId,
          projectId: created.projectId!,
          pdfFile: pdfFile,
        );
      }

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF başarıyla eklendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF yüklenemedi: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }
}

class _FolderItemCard extends ConsumerWidget {
  final TeamFolderItem item;
  final String teamId;
  final bool canEdit;
  final bool isCaptain;
  final String uid;

  const _FolderItemCard({
    required this.item,
    required this.teamId,
    required this.canEdit,
    required this.isCaptain,
    required this.uid,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = item.isFolder
        ? Icons.folder_rounded
        : item.isCanvas
        ? Icons.draw_rounded
        : item.isPdf
        ? Icons.picture_as_pdf_rounded
        : Icons.image_rounded;
    final iconColor = item.isFolder && item.colorValue != null
        ? Color(item.colorValue!)
        : item.isCanvas
        ? const Color(0xFF6366F1)
        : item.isPdf
        ? const Color(0xFFEF4444)
        : const Color(0xFF10B981);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 40,
            height: 40,
            child: item.isProject &&
                    item.imagePath != null &&
                    item.imagePath!.isNotEmpty
                ? ProjectThumbnail(
                    imagePath: item.imagePath,
                    isPdf: item.isPdf,
                    isCanvas: item.isCanvas || item.isCanvas3d,
                    accent: iconColor,
                    borderRadius: BorderRadius.circular(8),
                    fallbackIcon: icon,
                  )
                : Container(
                    color: iconColor.withAlpha(30),
                    child: Icon(icon, color: iconColor),
                  ),
          ),
        ),
        title: Text(item.name),
        subtitle: Text(
          _subtitle(item),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        trailing: (canEdit || (isCaptain && item.isFolder) || item.isProject)
            ? PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'trash') {
                    _moveToTrash(context, ref);
                  } else if (value == 'rename') {
                    _showRenameDialog(context, ref);
                  } else if (value == 'access') {
                    _showAccessDialog(context, ref);
                  } else if (value == 'export') {
                    _shareExternally(context);
                  } else if (value == 'note') {
                    _saveToNotes(context, ref);
                  } else if (value == 'measurements') {
                    _saveToPersonalMeasurements(context);
                  } else if (value == 'copy-team') {
                    _copyToAnotherTeam(context, ref);
                  } else if (value == 'move') {
                    _moveOrCopyWithinTeam(context, ref, copy: false);
                  } else if (value == 'copy') {
                    _moveOrCopyWithinTeam(context, ref, copy: true);
                  }
                },
                itemBuilder: (_) => [
                  if (item.isProject)
                    const PopupMenuItem(
                      value: 'export',
                      child: Text('Dışarı aktar'),
                    ),
                  if (item.isProject)
                    const PopupMenuItem(
                      value: 'note',
                      child: Text('Notlarıma ekle'),
                    ),
                  if (item.isProject)
                    const PopupMenuItem(
                      value: 'measurements',
                      child: Text('Ölçüm alanıma kaydet'),
                    ),
                  if (item.isProject)
                    const PopupMenuItem(
                      value: 'copy-team',
                      child: Text('Başka takıma kopyala'),
                    ),
                  if (canEdit) ...[
                    const PopupMenuItem(
                      value: 'move',
                      child: Text('Klasöre taşı'),
                    ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: Text('Klasöre kopyala'),
                    ),
                    const PopupMenuItem(
                      value: 'rename',
                      child: Text('Yeniden Adlandır'),
                    ),
                    if (isCaptain && item.isFolder)
                      const PopupMenuItem(
                        value: 'access',
                        child: Text('Erişim Ayarları'),
                      ),
                    const PopupMenuItem(
                      value: 'trash',
                      child: Text(
                        'Çöp Kutusuna Taşı',
                        style: TextStyle(color: Colors.orange),
                      ),
                    ),
                  ],
                ],
              )
            : null,
        onTap: () {
          if (!item.canAccess(uid, isCaptain: isCaptain)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Bu klasöre erişim yetkiniz yok')),
            );
            return;
          }
          if (item.isFolder) {
            FocusManager.instance.primaryFocus?.unfocus();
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

  String _subtitle(TeamFolderItem item) {
    if (item.isFolder) {
      final parts = <String>['${item.childIds.length} öğe'];
      if (item.note != null && item.note!.isNotEmpty) parts.add(item.note!);
      return parts.join(' • ');
    }
    final parts = <String>[
      if (item.isCanvas)
        '2D kanvas'
      else if (item.isPdf)
        'PDF projesi'
      else if (item.isCanvas3d)
        '3D kanvas'
      else
        'Resim projesi',
    ];
    if (item.projectDate != null) {
      final d = item.projectDate!;
      parts.add('${d.day}.${d.month}.${d.year}');
    }
    if (item.projectNote != null && item.projectNote!.isNotEmpty) {
      parts.add(item.projectNote!);
    }
    return parts.join(' • ');
  }

  Future<({String url, bool isPdf})> _sourceFile() async {
    if (item.projectId == null) throw StateError('Proje bilgisi bulunamadı.');
    final project = await TeamFolderService().getProject(
      teamId,
      item.projectId!,
    );
    final isPdf = item.isPdf;
    final url = isPdf ? (project?['pdfPath'] as String?) : item.imagePath;
    if (url == null || url.isEmpty) {
      throw StateError('Paylaşılacak kaynak dosya bulunamadı.');
    }
    return (url: url, isPdf: isPdf);
  }

  Future<void> _shareExternally(BuildContext context) async {
    try {
      final source = await _sourceFile();
      final extension = source.isPdf ? 'pdf' : 'jpg';
      await DocumentShareService.shareRemoteFile(
        source.url,
        fileName: '${item.name}.$extension',
        subject: item.name,
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dosya paylaşılamadı: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _saveToNotes(BuildContext context, WidgetRef ref) async {
    if (item.projectId == null) return;
    await ref
        .read(taskControllerProvider.notifier)
        .addTask(
          TaskItem(
            id: '',
            title: item.name,
            description: 'Takım çalışma alanından eklenen dosya',
            type: TaskType.note,
            createdAt: DateTime.now(),
            attachments: [
              DocumentAttachment(
                name: item.name,
                mimeType: item.isPdf ? 'application/pdf' : 'image/*',
                sourceTeamId: teamId,
                sourceProjectId: item.projectId!,
                previewUrl: item.imagePath,
              ),
            ],
          ),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dosya referansı Notlarım alanına eklendi.'),
      ),
    );
  }

  Future<void> _saveToPersonalMeasurements(BuildContext context) async {
    try {
      final source = await _sourceFile();
      final extension = source.isPdf ? 'pdf' : 'jpg';
      final file = await DocumentShareService.downloadToTemporaryFile(
        source.url,
        fileName: '${item.name}.$extension',
      );
      final folders = FolderStorageService();
      if (source.isPdf) {
        await folders.createPdfProject(name: item.name, pdfFile: file);
      } else {
        await folders.createImageProject(name: item.name, image: file);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dosya kişisel ölçüm alanına kaydedildi.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dosya kaydedilemedi: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _moveOrCopyWithinTeam(
    BuildContext context,
    WidgetRef ref, {
    required bool copy,
  }) async {
    final allItems = ref.read(teamFolderControllerProvider).allItems;
    final exclude = <String>{};
    if (item.isFolder) {
      exclude.add(item.id);
      // Exclude descendants so we don't nest a folder under itself.
      final byId = {for (final i in allItems) i.id: i};
      void collect(String id) {
        final node = byId[id];
        if (node == null) return;
        for (final childId in node.childIds) {
          final child = byId[childId];
          if (child == null || !child.isFolder) continue;
          if (exclude.add(child.id)) collect(child.id);
        }
      }

      collect(item.id);
    }

    final destination = await showTeamFolderDestinationDialog(
      context,
      allItems: allItems,
      title: copy ? 'Kopyala — hedef klasör' : 'Taşı — hedef klasör',
      currentParentId: item.parentId,
      excludeFolderIds: exclude,
    );
    if (destination == null) return;

    // Same location — nothing to do for move.
    if (!copy && destination.folderId == item.parentId) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Öğe zaten bu klasörde.')),
      );
      return;
    }

    try {
      final notifier = ref.read(teamFolderControllerProvider.notifier);
      if (copy) {
        await notifier.copyItem(
          teamId,
          item.id,
          newParentId: destination.folderId,
        );
      } else {
        await notifier.moveItem(
          teamId,
          item.id,
          newParentId: destination.folderId,
        );
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy
                ? '"${item.name}" kopyalandı.'
                : '"${item.name}" taşındı.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${copy ? 'Kopyalanamadı' : 'Taşınamadı'}: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _copyToAnotherTeam(BuildContext context, WidgetRef ref) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final targets = ref
        .read(teamControllerProvider)
        .teams
        .where(
          (team) =>
              team.id != teamId && (team.getMember(uid)?.canEdit ?? false),
        )
        .toList();
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dosya ekleyebileceğiniz başka takım yok.'),
        ),
      );
      return;
    }
    final target = await showDialog<Team>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Hedef takımı seçin'),
        children: targets
            .map(
              (team) => SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, team),
                child: Text(team.name),
              ),
            )
            .toList(),
      ),
    );
    if (target == null) return;

    try {
      final source = await _sourceFile();
      final extension = source.isPdf ? 'pdf' : 'jpg';
      final file = await DocumentShareService.downloadToTemporaryFile(
        source.url,
        fileName: '${item.name}.$extension',
      );
      final storage = TeamStorageService();
      final folderService = TeamFolderService();
      if (source.isPdf) {
        final render = await PdfPageRenderer.renderPage(
          pdfFile: file,
          copySource: false,
        );
        final imageUrl = await storage.uploadImage(
          target.id,
          File(render.imagePath),
          maxDimension: 3500,
          quality: 88,
        );
        final created = await folderService.createPdfProject(
          teamId: target.id,
          name: item.name,
          imageUrl: imageUrl,
          pageIndex: render.pageIndex,
          pageCount: render.pageCount,
        );
        if (created.projectId != null) {
          folderService.attachRawPdfInBackground(
            teamId: target.id,
            projectId: created.projectId!,
            pdfFile: file,
          );
        }
      } else {
        final imageUrl = await storage.uploadImage(target.id, file);
        await folderService.createImageProject(
          teamId: target.id,
          name: item.name,
          imageUrl: imageUrl,
        );
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${item.name}" ${target.name} takımına kopyalandı.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Takıma kopyalanamadı: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _moveToTrash(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çöp Kutusuna Taşı'),
        content: Text(
          '"${item.name}" çöp kutusuna taşınsın mı?\n\n'
          '30 gün içinde geri yükleyebilirsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Taşı'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final itemId = item.id;
    final itemName = item.name;
    await ref
        .read(teamFolderControllerProvider.notifier)
        .moveToTrash(teamId, itemId);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"$itemName" çöp kutusuna taşındı'),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Geri Al',
          onPressed: () async {
            await ref
                .read(teamFolderControllerProvider.notifier)
                .restoreItem(teamId, itemId);
          },
        ),
      ),
    );
  }

  Future<void> _showAccessDialog(BuildContext context, WidgetRef ref) async {
    final team = ref.read(teamControllerProvider).activeTeam;
    final members = team?.members.values.toList() ?? [];
    var accessAll = item.accessAll;
    final viewers = item.viewerIds.toSet();
    final editors = item.editorIds.toSet();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Klasör Erişimi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tüm takım görebilsin'),
                  value: accessAll,
                  onChanged: (v) => setState(() => accessAll = v),
                ),
                if (!accessAll) ...[
                  const Text(
                    'Görüntüleyebilir',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  ...members
                      .where((m) => m.uid != uid)
                      .map(
                        (m) => CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(m.displayName),
                          value: viewers.contains(m.uid),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              viewers.add(m.uid);
                            } else {
                              viewers.remove(m.uid);
                            }
                          }),
                        ),
                      ),
                  const Text(
                    'Düzenleyebilir',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  ...members
                      .where((m) => m.uid != uid)
                      .map(
                        (m) => CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(m.displayName),
                          value: editors.contains(m.uid),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              editors.add(m.uid);
                            } else {
                              editors.remove(m.uid);
                            }
                          }),
                        ),
                      ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(teamFolderControllerProvider.notifier)
                    .updateFolderAccess(
                      teamId,
                      item.id,
                      accessAll: accessAll,
                      viewerIds: viewers.toList(),
                      editorIds: editors.toList(),
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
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
