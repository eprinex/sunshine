import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/utils/text_sanitizer.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/services/backup/delta_sync_manager.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Simple ProjectItem class for storage
class ProjectItem {
  final String id;
  final String name;
  final ProjectType type;
  final String? imagePath;
  final DateTime createdAt;
  final String? description;
  final String? pdfPath;
  final int? pdfPageIndex;
  final int? pdfPageCount;
  // PDF page indices included in this project. Empty/null = single page
  // ([pdfPageIndex]). Used for multi-page PDF projects (page navigation).
  final List<int>? pdfPages;

  const ProjectItem({
    required this.id,
    required this.name,
    required this.type,
    this.imagePath,
    required this.createdAt,
    this.description,
    this.pdfPath,
    this.pdfPageIndex,
    this.pdfPageCount,
    this.pdfPages,
  });

  /// Effective ordered list of PDF page indices for this project.
  List<int> get effectivePdfPages {
    if (pdfPages != null && pdfPages!.isNotEmpty) return pdfPages!;
    return [pdfPageIndex ?? 0];
  }
}

enum ProjectType { image, canvas, pdf }

class AnnotationStorageService {
  static final Set<String> _corruptProjectIds = <String>{};

  Future<Directory> get _appDir async {
    final dir = await getApplicationDocumentsDirectory();
    final appDir = Directory('${dir.path}/sunshine_annotations');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return appDir;
  }

  // Save project with annotations
  Future<void> saveProject(
    ProjectItem project,
    List<Annotation> annotations, {
    bool? editLocked,
  }) async {
    final dir = await _appDir;
    final projectFile = File('${dir.path}/${project.id}.json');

    bool locked = editLocked ?? false;
    if (editLocked == null && await projectFile.exists()) {
      try {
        locked = await loadEditLocked(project.id);
      } catch (_) {}
    } else if (editLocked != null) {
      locked = editLocked;
    }

    final stamped = await _stampChangedAnnotations(projectFile, annotations);
    final data = {
      'project': {
        'id': project.id,
        'name': project.name,
        'type': project.type.name,
        'imagePath': project.imagePath,
        'createdAt': project.createdAt.toIso8601String(),
        if (project.pdfPath != null) 'pdfPath': project.pdfPath,
        if (project.pdfPageIndex != null) 'pdfPageIndex': project.pdfPageIndex,
        if (project.pdfPageCount != null) 'pdfPageCount': project.pdfPageCount,
        if (project.pdfPages != null) 'pdfPages': project.pdfPages,
      },
      'annotations': stamped.map((a) => a.toJson()).toList(),
      'editLocked': locked,
      'updatedAt': DateTime.now().toIso8601String(),
    };
    
    await projectFile.writeAsString(jsonEncode(data), encoding: utf8);
    
    // Mark as changed in DeltaSyncManager
    await _markAsChanged(project.id, DataType.project);
    
    // Trigger automatic backup after project changes
    _scheduleBackup();
  }
  
  /// Mark item as changed for delta sync
  Future<void> _markAsChanged(String itemId, DataType dataType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deltaSyncManager = DeltaSyncManager(prefs);
      await deltaSyncManager.markChanged(
        itemId: itemId,
        dataType: dataType,
        changeType: ChangeType.created,
      );
      BackupLogger.info('Marked $itemId as changed for delta sync');
    } catch (e) {
      BackupLogger.error('Failed to mark item as changed', e);
    }
  }
  
  Future<List<Annotation>> _stampChangedAnnotations(
    File projectFile,
    List<Annotation> annotations,
  ) async {
    final previous = <String, Annotation>{};
    if (await projectFile.exists()) {
      try {
        final bytes = await projectFile.readAsBytes();
        final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (decoded is Map<String, dynamic>) {
          final raw = decoded['annotations'];
          if (raw is List) {
            for (final entry in raw) {
              if (entry is! Map) continue;
              final ann = Annotation.fromJson(Map<String, dynamic>.from(entry));
              if (ann.id.isEmpty) continue;
              previous[ann.id] = ann;
            }
          }
        }
      } catch (_) {}
    }

    final now = DateTime.now();
    return [
      for (final annotation in annotations)
        _annotationBodyEquals(previous[annotation.id], annotation)
            ? annotation.copyWith(updatedAt: previous[annotation.id]?.updatedAt)
            : annotation.copyWith(updatedAt: now),
    ];
  }

  bool _annotationBodyEquals(Annotation? previous, Annotation next) {
    if (previous == null) return false;
    final prevJson = previous.toJson()..remove('updatedAt');
    final nextJson = next.toJson()..remove('updatedAt');
    return jsonEncode(prevJson) == jsonEncode(nextJson);
  }

  void _scheduleBackup() {
    if (!_canScheduleBackup()) {
      return;
    }

    BackupService.getInstance().then((backupService) {
      backupService.scheduleBackup(type: BackupType.delta);
    }).catchError((error) {
      if (error is! UnimplementedError) {
        // Yedek zamanlayıcısı kaydı geri almaz.
      }
    });
  }

  bool _canScheduleBackup() {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      // Firebase may not be initialized in some environments; skip backup.
      return false;
    }
  }

  Future<bool> loadEditLocked(String projectId) async {
    try {
      final dir = await _appDir;
      final projectFile = File('${dir.path}/$projectId.json');
      if (!await projectFile.exists()) return false;
      final bytes = await projectFile.readAsBytes();
      final jsonStr = utf8.decode(bytes, allowMalformed: true);
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;
      return data['editLocked'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  // Load project with annotations
  Future<({ProjectItem project, List<Annotation> annotations, bool editLocked, DateTime? updatedAt})?> loadProject(String projectId) async {
    if (_corruptProjectIds.contains(projectId)) {
      return null;
    }

    try {
      final dir = await _appDir;
      final projectFile = File('${dir.path}/$projectId.json');
      
      if (!await projectFile.exists()) return null;
      
      final bytes = await projectFile.readAsBytes();
      final jsonStr = utf8.decode(bytes, allowMalformed: true);
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;
      
      final projectData = data['project'] as Map<String, dynamic>;
      final sanitizedProjectName =
          sanitizeDisplayText(projectData['name'] as String);
      final project = ProjectItem(
        id: projectData['id'],
        name: sanitizedProjectName,
        type: ProjectType.values.firstWhere(
          (e) => e.name == projectData['type'],
          orElse: () => ProjectType.image,
        ),
        imagePath: projectData['imagePath'],
        createdAt: DateTime.parse(projectData['createdAt']),
        pdfPath: projectData['pdfPath'] as String?,
        pdfPageIndex: projectData['pdfPageIndex'] as int?,
        pdfPageCount: projectData['pdfPageCount'] as int?,
        pdfPages: (projectData['pdfPages'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList(),
      );
      
      final annotationsData = data['annotations'] as List;
      final annotations = annotationsData
          .map((a) => Annotation.fromJson(a as Map<String, dynamic>))
          .toList();

      final editLocked = data['editLocked'] as bool? ?? false;
      var updatedAt = data['updatedAt'] is String
          ? DateTime.tryParse(data['updatedAt'] as String)
          : null;

      final originalName = projectData['name'] as String;
      final needsMigration = sanitizedProjectName != originalName ||
          _annotationsNeedSanitization(annotationsData, annotations);
      if (needsMigration) {
        await saveProject(project, annotations, editLocked: editLocked);
        updatedAt = DateTime.now();
      }

      return (
        project: project,
        annotations: annotations,
        editLocked: editLocked,
        updatedAt: updatedAt,
      );
    } catch (e, stackTrace) {
      // Avoid repeating the same corruption log on every refresh/backup cycle.
      if (_corruptProjectIds.add(projectId)) {
        BackupLogger.error('Error loading project $projectId', e, stackTrace);
      }
      return null;
    }
  }

  bool _annotationsNeedSanitization(
    List<dynamic> raw,
    List<Annotation> sanitized,
  ) {
    if (raw.length != sanitized.length) return false;
    for (var i = 0; i < raw.length; i++) {
      final m = raw[i] as Map<String, dynamic>;
      final a = sanitized[i];
      for (final field in ['label', 'name', 'description', 'counterName']) {
        final original = m[field] as String?;
        final fixed = switch (field) {
          'label' => a.label,
          'name' => a.name,
          'description' => a.description,
          'counterName' => a.counterName,
          _ => null,
        };
        if (original != null && fixed != null && original != fixed) {
          return true;
        }
      }
    }
    return false;
  }

  // List all projects
  Future<List<ProjectItem>> listProjects() async {
    try {
      final dir = await _appDir;
      final files = dir.listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      
      final projects = <ProjectItem>[];
      for (final file in files) {
        try {
          final bytes = await file.readAsBytes();
          final jsonStr = utf8.decode(bytes, allowMalformed: true);
          final data = jsonDecode(jsonStr) as Map<String, dynamic>;
          final projectData = data['project'] as Map<String, dynamic>;
          
          projects.add(ProjectItem(
            id: projectData['id'],
            name: sanitizeDisplayText(projectData['name'] as String),
            type: ProjectType.values.firstWhere(
              (e) => e.name == projectData['type'],
              orElse: () => ProjectType.image,
            ),
            imagePath: projectData['imagePath'],
            createdAt: DateTime.parse(projectData['createdAt']),
            pdfPath: projectData['pdfPath'] as String?,
            pdfPageIndex: projectData['pdfPageIndex'] as int?,
            pdfPageCount: projectData['pdfPageCount'] as int?,
            pdfPages: (projectData['pdfPages'] as List?)
                ?.map((e) => (e as num).toInt())
                .toList(),
          ));
        } catch (e) {
          BackupLogger.error('Error reading project file ${file.path}', e);
        }
      }
      
      projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return projects;
    } catch (e) {
      BackupLogger.error('Error listing projects', e);
      return [];
    }
  }

  // Delete project
  Future<void> deleteProject(String projectId) async {
    try {
      final dir = await _appDir;
      final projectFile = File('${dir.path}/$projectId.json');
      
      if (await projectFile.exists()) {
        await projectFile.delete();
      }
      
      // Mark as changed in DeltaSyncManager
      await _markAsChanged(projectId, DataType.project);
      
      // Trigger automatic backup after project deletion
      _scheduleBackup();
    } catch (e) {
      BackupLogger.error('Error deleting project $projectId', e);
    }
  }

  // Copy image to app directory
  Future<String> copyImageToAppDir(File sourceImage, String projectId) async {
    try {
      final dir = await _appDir;
      final imagesDir = Directory('${dir.path}/images');
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }
      
      final extension = sourceImage.path.split('.').last;
      final targetPath = '${imagesDir.path}/$projectId.$extension';
      
      await sourceImage.copy(targetPath);
      return targetPath;
    } catch (e) {
      BackupLogger.error('Error copying image', e);
      rethrow;
    }
  }
}
