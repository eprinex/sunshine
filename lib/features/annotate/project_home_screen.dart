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
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Yeni Klasör'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Klasör Adı'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    setState(() {
      final folder = ProjectFolder(name: name);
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

    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Proje Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final item = ProjectItem(
      id: const Uuid().v4(),
      name: name,
      type: ProjectType.image,
      imagePath: image.path,
      createdAt: DateTime.now(),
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
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Proje Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final item = ProjectItem(
      id: const Uuid().v4(),
      name: name,
      type: ProjectType.canvas,
      createdAt: DateTime.now(),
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
  final List<dynamic> items = [];
  ProjectFolder({required this.name});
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

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.folder, color: Colors.amber, size: 32),
        title: Text(
          folder.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${folder.items.length} öğe'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
        ),
        onTap: onTap,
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
    return Card(
      child: ListTile(
        leading: item.type == ProjectType.image
            ? item.imagePath != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.file(
                        File(item.imagePath!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                              Icons.broken_image,
                              size: 32,
                              color: Colors.grey,
                            ),
                      ),
                    )
                  : const Icon(Icons.image, size: 32)
            : const Icon(Icons.grid_on, size: 32, color: Colors.blue),
        title: Text(
          item.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          item.type == ProjectType.image ? 'Resim Projesi' : 'Canvas Projesi',
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
        ),
        onTap: onTap,
      ),
    );
  }
}
