import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/project_model.dart';
import 'package:sunshine_life_hub/features/annotate/project_service.dart';

class ProjectBrowserScreen extends StatefulWidget {
  const ProjectBrowserScreen({super.key});

  @override
  State<ProjectBrowserScreen> createState() => _ProjectBrowserScreenState();
}

class _ProjectBrowserScreenState extends State<ProjectBrowserScreen> {
  late Future<List<ProjectModel>> _future;

  @override
  void initState() {
    super.initState();
    _future = ProjectService.listProjects();
  }

  Future<void> _refresh() async {
    setState(() => _future = ProjectService.listProjects());
  }

  Future<void> _delete(ProjectModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Proje silinsin mi?'),
        content: Text('"${p.name}" silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true) {
      await ProjectService.deleteProject(p);
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Projeler')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<ProjectModel>>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snap.data!;
            if (items.isEmpty) {
              return const Center(child: Text('Henüz proje yok.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(8),
              itemBuilder: (context, i) {
                final p = items[i];
                return ListTile(
                  leading: _Thumb(path: p.imagePath),
                  title: Text(p.name),
                  subtitle: Text('${p.folderPath ?? '-'} • ${p.annotations.length} çizim • ${p.updatedAt.toLocal()}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(p),
                  ),
                  onTap: () => Navigator.pop(context, p),
                );
              },
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemCount: items.length,
            );
          },
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String path;
  const _Thumb({required this.path});

  @override
  Widget build(BuildContext context) {
    final f = File(path);
    if (f.existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          f, 
          width: 48, 
          height: 48, 
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.broken_image, color: Colors.grey.shade400),
          ),
        ),
      );
    }
    return const SizedBox(width: 48, height: 48, child: ColoredBox(color: Colors.black12));
  }
}
