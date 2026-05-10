import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';

import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

class ProjectHomeScreen extends ConsumerStatefulWidget {
  const ProjectHomeScreen({super.key});
  @override
  ConsumerState<ProjectHomeScreen> createState() => _ProjectHomeScreenState();
}

class _ProjectHomeScreenState extends ConsumerState<ProjectHomeScreen> {
  final List<dynamic> _folders = [];
  String _currentPath = '';

  @override
  Widget build(BuildContext context) {
    final currentFolder = _getCurrentFolder();
    final items = currentFolder?.items ?? _folders;

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentPath.isEmpty ? 'Projeler' : _currentPath),
        leading: _currentPath.isNotEmpty
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _goBack)
            : null,
      ),
      body:
          _folders.isEmpty ||
              (_getCurrentFolder()?.items.isEmpty ?? true) &&
                  _currentPath.isNotEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.folder_open,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Henüz proje yok',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Yeni klasör oluşturarak başlayın',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final item = items[i];
                if (item is ProjectFolder) {
                  return _FolderCard(
                    folder: item,
                    onTap: () => _openFolder(item.name),
                    onDelete: () => _deleteItem(item),
                  );
                } else if (item is ProjectItem) {
                  return _ProjectCard(
                    item: item,
                    onTap: () => _openProject(item),
                    onDelete: () => _deleteItem(item),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'folder',
            onPressed: _createFolder,
            icon: const Icon(Icons.create_new_folder),
            label: const Text('Klasör'),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'image',
            onPressed: _createImageProject,
            icon: const Icon(Icons.image),
            label: const Text('Resim'),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'canvas',
            onPressed: _createCanvasProject,
            icon: const Icon(Icons.grid_on),
            label: const Text('Canvas'),
          ),
        ],
      ),
    );
  }

  ProjectFolder? _getCurrentFolder() {
    if (_currentPath.isEmpty) return null;
    final parts = _currentPath.split('/');
    ProjectFolder? current;
    List<dynamic> searchIn = _folders;

    for (final part in parts) {
      final found = searchIn.firstWhere(
        (item) => item is ProjectFolder && item.name == part,
        orElse: () => null,
      );
      if (found == null) return null;
      current = found as ProjectFolder;
      searchIn = current.items;
    }
    return current;
  }

  void _openFolder(String name) {
    setState(() {
      _currentPath = _currentPath.isEmpty ? name : '$_currentPath/$name';
    });
  }

  void _goBack() {
    setState(() {
      final parts = _currentPath.split('/');
      parts.removeLast();
      _currentPath = parts.join('/');
    });
  }

  void _deleteItem(dynamic item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sil'),
        content: Text(
          '${item is ProjectFolder ? 'Klasör' : 'Proje'} silinsin mi?',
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
    if (ok != true) return;

    setState(() {
      final currentFolder = _getCurrentFolder();
      if (currentFolder != null) {
        currentFolder.items.remove(item);
      } else {
        _folders.remove(item);
      }
    });
  }

  void _createFolder() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Yeni Klasör'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Klasör Adı',
                prefixIcon: Icon(Icons.folder),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)',
                prefixIcon: Icon(Icons.notes),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (result != true || nameCtrl.text.trim().isEmpty) return;

    setState(() {
      final folder = ProjectFolder(
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
      );
      final currentFolder = _getCurrentFolder();
      if (currentFolder != null) {
        currentFolder.items.add(folder);
      } else {
        _folders.add(folder);
      }
    });
  }

  void _createImageProject() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    if (!mounted) return;

    final nameCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Yeni Resim Projesi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Proje Adı',
                prefixIcon: Icon(Icons.image),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)',
                prefixIcon: Icon(Icons.notes),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (result != true || nameCtrl.text.trim().isEmpty) return;
    final name = nameCtrl.text.trim();

    final item = ProjectItem(
      id: const Uuid().v4(),
      name: name,
      type: ProjectType.image,
      imagePath: image.path,
      createdAt: DateTime.now(),
      description: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
    );

    setState(() {
      final currentFolder = _getCurrentFolder();
      if (currentFolder != null) {
        currentFolder.items.add(item);
      } else {
        _folders.add(item);
      }
    });
  }

  void _createCanvasProject() async {
    final nameCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Yeni Canvas Projesi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Proje Adı',
                prefixIcon: Icon(Icons.grid_on),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)',
                prefixIcon: Icon(Icons.notes),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (result != true || nameCtrl.text.trim().isEmpty) return;
    final name = nameCtrl.text.trim();

    final item = ProjectItem(
      id: const Uuid().v4(),
      name: name,
      type: ProjectType.canvas,
      createdAt: DateTime.now(),
      description: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
    );

    setState(() {
      final currentFolder = _getCurrentFolder();
      if (currentFolder != null) {
        currentFolder.items.add(item);
      } else {
        _folders.add(item);
      }
    });
  }

  void _openProject(ProjectItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AnnotateScreen(projectItem: item)),
    );
  }
}

class ProjectFolder {
  final String name;
  final String? description;
  final DateTime createdAt;
  final List<dynamic> items = [];
  ProjectFolder({
    required this.name,
    this.description,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class _FolderCard extends StatelessWidget {
  final ProjectFolder folder;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _FolderCard({
    required this.folder,
    required this.onTap,
    required this.onDelete,
  });

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) {
      return 'Bugün ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    if (diff.inDays == 1) return 'Dün';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';
    return '${dt.day}.${dt.month}.${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const accent = Color(0xFFF59E0B);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: () => _showDetailSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Folder icon box
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.folder_rounded, color: accent, size: 30),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      folder.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '📁 ${folder.items.length} öğe',
                            style: const TextStyle(
                              fontSize: 11,
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.schedule,
                          size: 12,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _formatDate(folder.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                    if (folder.description != null &&
                        folder.description!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.notes,
                            size: 12,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              folder.description!,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              // Actions
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chevron_right, color: Colors.grey.shade400),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: onDelete,
                    child: Icon(
                      Icons.delete_outline,
                      color: Colors.red.shade300,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetailSheet(BuildContext context) {
    const accent = Color(0xFFF59E0B);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Folder icon + name
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.folder_rounded, color: accent, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    folder.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _detailRow(
              Icons.folder_open,
              'İçerik',
              '${folder.items.length} öğe',
              accent,
            ),
            _detailRow(
              Icons.calendar_today,
              'Oluşturulma',
              '${folder.createdAt.day}.${folder.createdAt.month}.${folder.createdAt.year}  '
              '${folder.createdAt.hour.toString().padLeft(2, '0')}:'
              '${folder.createdAt.minute.toString().padLeft(2, '0')}',
              Colors.blue,
            ),
            if (folder.description != null && folder.description!.isNotEmpty)
              _detailRow(
                Icons.notes,
                'Not',
                folder.description!,
                Colors.teal,
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Klasörü Aç'),
                style: ElevatedButton.styleFrom(backgroundColor: accent),
                onPressed: () {
                  Navigator.pop(context);
                  onTap();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Colors.grey.shade700),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final ProjectItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ProjectCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isImage = item.type == ProjectType.image;
    final theme = Theme.of(context);
    final accent = isImage ? const Color(0xFFF59E0B) : const Color(0xFF6366F1);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: () => _showDetailSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Thumbnail / Icon
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: isImage && item.imagePath != null
                    ? Image.file(
                        File(item.imagePath!),
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _iconBox(accent, Icons.broken_image),
                      )
                    : _iconBox(accent, isImage ? Icons.image : Icons.grid_on),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isImage ? '📷 Resim' : '🎨 Canvas',
                            style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.schedule, size: 12, color: Colors.grey.shade500),
                        const SizedBox(width: 3),
                        Text(
                          _formatDate(item.createdAt),
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                    if (isImage && item.imagePath != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        _shortenPath(item.imagePath!),
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (item.description != null && item.description!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.notes, size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.description!,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              // Actions
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chevron_right, color: Colors.grey.shade400),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: onDelete,
                    child: Icon(Icons.delete_outline, color: Colors.red.shade300, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBox(Color color, IconData icon) {
    return Container(
      width: 64,
      height: 64,
      color: color.withValues(alpha: 0.12),
      child: Icon(icon, color: color, size: 30),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return 'Bugün ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    if (diff.inDays == 1) return 'Dün';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';
    return '${dt.day}.${dt.month}.${dt.year}';
  }

  String _shortenPath(String path) {
    final parts = path.split('/');
    if (parts.length <= 3) return path;
    return '…/${parts.sublist(parts.length - 2).join('/')}';
  }

  void _showDetailSheet(BuildContext context) {
    final isImage = item.type == ProjectType.image;
    final accent = isImage ? const Color(0xFFF59E0B) : const Color(0xFF6366F1);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            // Thumbnail
            if (isImage && item.imagePath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(item.imagePath!),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(height: 80, color: Colors.grey.shade100, child: const Icon(Icons.broken_image)),
                ),
              ),
            const SizedBox(height: 16),
            Text(item.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _detailRow(Icons.category, 'Tür', isImage ? 'Resim Projesi' : 'Canvas Projesi', accent),
            _detailRow(Icons.fingerprint, 'ID', item.id, Colors.grey),
            _detailRow(Icons.calendar_today, 'Oluşturulma', '${item.createdAt.day}.${item.createdAt.month}.${item.createdAt.year}  ${item.createdAt.hour.toString().padLeft(2,'0')}:${item.createdAt.minute.toString().padLeft(2,'0')}', Colors.blue),
            if (item.imagePath != null)
              _detailRow(Icons.image_outlined, 'Resim Yolu', item.imagePath!, Colors.green),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text('Sil', style: TextStyle(color: Colors.red)),
                    onPressed: () { Navigator.pop(context); },
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Aç'),
                    style: ElevatedButton.styleFrom(backgroundColor: accent),
                    onPressed: () { Navigator.pop(context); onTap(); },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          SizedBox(width: 90, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value, style: TextStyle(color: Colors.grey.shade700), softWrap: true)),
        ],
      ),
    );
  }
}

