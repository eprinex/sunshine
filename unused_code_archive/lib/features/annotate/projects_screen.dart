import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/realtime_sync_controller.dart';

import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});
  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> with RouteAware {
  final AnnotationStorageService _storage = AnnotationStorageService();
  List<ProjectItem> _projects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  // Ekrana her dönüşte projeleri yenile
  @override
  void didPopNext() {
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() => _loading = true);
    _projects = await _storage.listProjects();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Ölçüm Projeleri'),
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProjects,
        child: _projects.isEmpty
          ? ListView(
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.6,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          size: 80,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Henüz proje yok',
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Resim veya Canvas projesi ekleyin',
                          style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Aşağı çekerek yenile',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _projects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final project = _projects[i];
                return _ProjectCard(
                  project: project,
                  onTap: () => _openProject(project),
                  onDelete: () => _deleteProject(project),
                );
              },
            ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'image_project',
            onPressed: _createImageProject,
            icon: const Icon(Icons.add_photo_alternate),
            label: const Text('Resim Projesi'),
            backgroundColor: Colors.blue,
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'canvas_project',
            onPressed: _createCanvasProject,
            icon: const Icon(Icons.grid_on),
            label: const Text('Canvas Projesi'),
            backgroundColor: Colors.teal,
          ),
        ],
      ),
    );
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
          decoration: const InputDecoration(
            labelText: 'Ad',
            hintText: 'Örn: Salon Ölçümü',
          ),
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

    try {
      final projectId = const Uuid().v4();
      final imagePath = await _storage.copyImageToAppDir(
        File(image.path),
        projectId,
      );

      final project = ProjectItem(
        id: projectId,
        name: name,
        type: ProjectType.image,
        imagePath: imagePath,
        createdAt: DateTime.now(),
      );

      await _storage.saveProject(project, []);
      await _loadProjects();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    }
  }

  void _createCanvasProject() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Canvas Proje Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Ad',
            hintText: 'Örn: Plan Çizimi',
          ),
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

    final projectId = const Uuid().v4();
    final project = ProjectItem(
      id: projectId,
      name: name,
      type: ProjectType.canvas,
      createdAt: DateTime.now(),
    );

    await _storage.saveProject(project, []);
    await _loadProjects();
  }

  void _deleteProject(ProjectItem project) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Projeyi Sil'),
        content: Text('"${project.name}" silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await _storage.deleteProject(project.id);
    await _loadProjects();
  }

  void _openProject(ProjectItem project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AnnotateScreen(projectItem: project)),
    );
    // Reload after returning from annotate screen
    _loadProjects();
  }
}

class ProjectDocument {
  final String name;
  final ProjectType type;
  final String? imagePath;
  final DateTime createdAt;

  ProjectDocument({
    required this.name,
    required this.type,
    this.imagePath,
    required this.createdAt,
  });
}

class _ProjectCard extends ConsumerWidget {
  final ProjectItem project;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ProjectCard({
    required this.project,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(realtimeSyncControllerProvider);
    final activeUserCount = syncState.getActiveUserCount(project.id);
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Thumbnail / Icon
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: project.type == ProjectType.image
                      ? Colors.blue.shade50
                      : Colors.teal.shade50,
                ),
                child:
                    project.type == ProjectType.image &&
                        project.imagePath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(project.imagePath!),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.broken_image,
                            size: 32,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      )
                    : Icon(
                        project.type == ProjectType.image
                            ? Icons.image_outlined
                            : Icons.grid_on,
                        size: 32,
                        color: project.type == ProjectType.image
                            ? Colors.blue
                            : Colors.teal,
                      ),
              ),
              const SizedBox(width: 16),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      project.type == ProjectType.image
                          ? 'Resim Projesi'
                          : 'Canvas Projesi',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(project.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    if (activeUserCount > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$activeUserCount aktif',
                            style: TextStyle(fontSize: 11, color: Colors.green.shade700, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.grey.shade600),
                onPressed: onDelete,
                tooltip: 'Sil',
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      return 'Bugün';
    } else if (diff.inDays == 1) {
      return 'Dün';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} gün önce';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}
