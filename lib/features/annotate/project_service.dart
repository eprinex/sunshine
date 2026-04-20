import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sunshine_life_hub/features/annotate/project_model.dart';

class ProjectService {
  static Future<Directory> _baseDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final projects = Directory('${dir.path}${Platform.pathSeparator}projects');
    if (!await projects.exists()) {
      await projects.create(recursive: true);
    }
    return projects;
  }

  static Future<ProjectModel> saveProject({
    required ProjectModel project,
    File? sourceImage,
  }) async {
    final base = await _baseDir();
    final nested = (project.folderPath ?? '').trim();
    final dirPath = nested.isEmpty
        ? '${base.path}${Platform.pathSeparator}${project.id}'
        : '${base.path}${Platform.pathSeparator}$nested${Platform.pathSeparator}${project.id}';
    final pdir = Directory(dirPath);
    if (!await pdir.exists()) {
      await pdir.create(recursive: true);
    }

    String imagePath = project.imagePath;
    if (sourceImage != null) {
      final ext = sourceImage.path.split('.').last;
      final target = File('${pdir.path}${Platform.pathSeparator}image.$ext');
      await sourceImage.copy(target.path);
      imagePath = target.path;
    }

    final updated = project.copyWith(
      imagePath: imagePath,
      updatedAt: DateTime.now(),
    );

    final jsonFile = File('${pdir.path}${Platform.pathSeparator}project.json');
    await jsonFile.writeAsString(jsonEncode(updated.toJson()));
    return updated;
  }

  static Future<List<ProjectModel>> listProjects() async {
    final base = await _baseDir();
    final List<ProjectModel> items = [];
    Future<void> scan(Directory d, {String? nested}) async {
      await for (final e in d.list(recursive: false, followLinks: false)) {
        if (e is Directory) {
          final f = File('${e.path}${Platform.pathSeparator}project.json');
          if (await f.exists()) {
            try {
              final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
              final p = ProjectModel.fromJson(m);
              items.add(p);
            } catch (_) {}
          } else {
            await scan(e);
          }
        }
      }
    }
    await scan(base);
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  static Future<ProjectModel?> loadProject(ProjectModel meta) async {
    final base = await _baseDir();
    final nested = (meta.folderPath ?? '').trim();
    final path = nested.isEmpty
        ? '${base.path}${Platform.pathSeparator}${meta.id}${Platform.pathSeparator}project.json'
        : '${base.path}${Platform.pathSeparator}$nested${Platform.pathSeparator}${meta.id}${Platform.pathSeparator}project.json';
    final f = File(path);
    if (!await f.exists()) return null;
    final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    return ProjectModel.fromJson(m);
  }

  static Future<void> deleteProject(ProjectModel meta) async {
    final base = await _baseDir();
    final nested = (meta.folderPath ?? '').trim();
    final dir = nested.isEmpty
        ? '${base.path}${Platform.pathSeparator}${meta.id}'
        : '${base.path}${Platform.pathSeparator}$nested${Platform.pathSeparator}${meta.id}';
    final d = Directory(dir);
    if (await d.exists()) {
      await d.delete(recursive: true);
    }
  }
}
