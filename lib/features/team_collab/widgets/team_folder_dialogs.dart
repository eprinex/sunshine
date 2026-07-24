import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';

class TeamFolderCreateInput {
  final String name;
  final String? note;
  final int colorValue;
  final bool accessAll;
  final List<String> viewerIds;
  final List<String> editorIds;

  const TeamFolderCreateInput({
    required this.name,
    this.note,
    required this.colorValue,
    required this.accessAll,
    required this.viewerIds,
    required this.editorIds,
  });
}

class TeamProjectCreateInput {
  final String name;
  final DateTime? date;
  final String? note;

  const TeamProjectCreateInput({
    required this.name,
    this.date,
    this.note,
  });
}

Future<TeamFolderCreateInput?> showCreateTeamFolderDialog(
  BuildContext context, {
  required List<TeamMember> members,
  required String currentUid,
  required bool isCaptain,
}) {
  final nameCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  var color = const Color(0xFFF59E0B);
  var accessAll = true;
  final viewers = <String>{};
  final editors = <String>{};

  return showDialog<TeamFolderCreateInput>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Yeni Klasör'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Klasör adı',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Not',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final c in [
                      const Color(0xFFF59E0B),
                      const Color(0xFF6366F1),
                      const Color(0xFF10B981),
                      const Color(0xFFEF4444),
                      const Color(0xFF06B6D4),
                    ])
                      GestureDetector(
                        onTap: () => setState(() => color = c),
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: c,
                          child: color == c
                              ? const Icon(Icons.check, size: 16, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
              if (isCaptain) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tüm takım görebilsin'),
                  value: accessAll,
                  onChanged: (v) => setState(() => accessAll = v),
                ),
                if (!accessAll) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Görüntüleyebilir', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  ...members.where((m) => m.uid != currentUid).map(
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
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Düzenleyebilir', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  ...members.where((m) => m.uid != currentUid).map(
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
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                TeamFolderCreateInput(
                  name: nameCtrl.text.trim(),
                  note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                  colorValue: color.toARGB32(),
                  accessAll: accessAll,
                  viewerIds: viewers.toList(),
                  editorIds: editors.toList(),
                ),
              );
            },
            child: const Text('Oluştur'),
          ),
        ],
      ),
    ),
  );
}

Future<TeamProjectCreateInput?> showCreateTeamProjectDialog(
  BuildContext context, {
  required String title,
}) {
  final nameCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  DateTime? date = DateTime.now();

  return showDialog<TeamProjectCreateInput>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Ad',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                date == null
                    ? 'Tarih seçilmedi'
                    : '${date!.day}.${date!.month}.${date!.year}',
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: date ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => date = picked);
              },
            ),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Not',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                TeamProjectCreateInput(
                  name: nameCtrl.text.trim(),
                  date: date,
                  note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Oluştur'),
          ),
        ],
      ),
    ),
  );
}

/// Result of [showTeamFolderDestinationDialog].
/// Dialog cancel returns `null`; selecting root returns a result with
/// `folderId == null`.
class TeamFolderDestination {
  final String? folderId;
  const TeamFolderDestination(this.folderId);
}

/// Picks a destination folder within the same team (null folderId = team root).
/// [excludeFolderIds] prevents choosing the item itself or its descendants
/// when moving/copying a folder.
Future<TeamFolderDestination?> showTeamFolderDestinationDialog(
  BuildContext context, {
  required List<TeamFolderItem> allItems,
  required String title,
  String? currentParentId,
  Set<String> excludeFolderIds = const {},
}) {
  final folders = allItems
      .where(
        (i) =>
            i.isFolder &&
            !i.isTrashed &&
            !excludeFolderIds.contains(i.id),
      )
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  String pathLabel(TeamFolderItem folder) {
    final parts = <String>[folder.name];
    var parent = folder.parentId;
    var guard = 0;
    final byId = {for (final i in allItems) i.id: i};
    while (parent != null && guard++ < 32) {
      final p = byId[parent];
      if (p == null) break;
      parts.insert(0, p.name);
      parent = p.parentId;
    }
    return parts.join(' / ');
  }

  return showDialog<TeamFolderDestination>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        SimpleDialogOption(
          onPressed: () =>
              Navigator.pop(ctx, const TeamFolderDestination(null)),
          child: Row(
            children: [
              Icon(
                Icons.home_outlined,
                color: currentParentId == null
                    ? Theme.of(ctx).colorScheme.primary
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Takım kökü',
                  style: TextStyle(
                    fontWeight: currentParentId == null
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              if (currentParentId == null)
                Icon(Icons.check, color: Theme.of(ctx).colorScheme.primary),
            ],
          ),
        ),
        const Divider(height: 1),
        if (folders.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Başka klasör yok.'),
          )
        else
          ...folders.map((folder) {
            final selected = folder.id == currentParentId;
            return SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(ctx, TeamFolderDestination(folder.id)),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    color: selected
                        ? Theme.of(ctx).colorScheme.primary
                        : (folder.colorValue != null
                            ? Color(folder.colorValue!)
                            : null),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      pathLabel(folder),
                      style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check, color: Theme.of(ctx).colorScheme.primary),
                ],
              ),
            );
          }),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
        ),
      ],
    ),
  );
}
