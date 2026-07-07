import 'dart:io';
import 'dart:convert';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/utils/text_sanitizer.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/models/backup/project_metadata.dart';
import 'package:sunshine_life_hub/models/backup/restore_result.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/services/backup/firestore_service.dart';
import 'package:sunshine_life_hub/services/backup/storage_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RestoreService {
  final FirestoreService _firestoreService;
  final StorageService _storageService;
  final AnnotationStorageService _localStorage;
  final FolderStorageService _folderStorage;
  final FirebaseAuth _auth;

  static RestoreService? _instance;

  RestoreService._({
    required FirestoreService firestoreService,
    required StorageService storageService,
    required AnnotationStorageService localStorage,
    required FolderStorageService folderStorage,
    required FirebaseAuth auth,
  }) : _firestoreService = firestoreService,
       _storageService = storageService,
       _localStorage = localStorage,
       _folderStorage = folderStorage,
       _auth = auth;

  static RestoreService getInstance({
    FirestoreService? firestoreService,
    StorageService? storageService,
    AnnotationStorageService? localStorage,
    FolderStorageService? folderStorage,
    FirebaseAuth? auth,
  }) {
    _instance ??= RestoreService._(
      firestoreService: firestoreService ?? FirestoreService(),
      storageService: storageService ?? StorageService(),
      localStorage: localStorage ?? AnnotationStorageService(),
      folderStorage: folderStorage ?? FolderStorageService(),
      auth: auth ?? FirebaseAuth.instance,
    );
    return _instance!;
  }

  String? get _userId => _auth.currentUser?.uid;

  /// Check if cloud backup exists
  Future<bool> hasCloudBackup() async {
    if (_userId == null) return false;

    try {
      final metadata = await getBackupMetadata();
      return metadata != null;
    } catch (e) {
      return false;
    }
  }

  /// Get backup metadata
  Future<BackupMetadata?> getBackupMetadata() async {
    if (_userId == null) return null;

    try {
      final data = await _firestoreService.fetchAllMetadata();
      return data.metadata;
    } catch (e) {
      return null;
    }
  }

  /// List available JSON snapshots from Storage
  Future<List<Reference>> getAvailableSnapshots() async {
    try {
      return await _storageService.listJsonSnapshots();
    } catch (e) {
      BackupLogger.error('Failed to list snapshots', e, null);
      return [];
    }
  }

  /// Download and parse a specific JSON snapshot
  Future<CloudBackupData?> downloadSnapshot(Reference ref) async {
    try {
      final jsonString = await _storageService.downloadJsonSnapshot(ref);
      return CloudBackupData.fromJson(jsonDecode(jsonString));
    } catch (e, st) {
      BackupLogger.error('Failed to download snapshot', e, st);
      return null;
    }
  }

  /// Restore all data from cloud
  Future<RestoreResult> restoreAll({
    required ProgressCallback onProgress,
    bool clearLocalData = false,
    CloudBackupData? snapshotData,
  }) async {
    if (_userId == null) {
      BackupLogger.error('Restore failed: User not authenticated');
      return RestoreResult.failure('User not authenticated', Duration.zero);
    }

    BackupLogger.info('Starting full restore for user: $_userId');
    final startTime = DateTime.now();

    try {
      // 1. Fetch all metadata from cloud or use snapshot
      BackupLogger.info('Fetching metadata from cloud');
      onProgress(
        ProgressInfo(
          operation: 'restore',
          current: 1,
          total: 10,
          currentItem: 'Fetching metadata',
        ),
      );
      final cloudData = snapshotData ?? await _firestoreService.fetchAllMetadata();
      BackupLogger.info(
        'Fetched ${cloudData.projects.length} projects, ${cloudData.tasks.length} tasks, ${cloudData.annotations.length} annotations',
      );

      // 2. Clear local data if requested
      if (clearLocalData) {
        BackupLogger.info('Clearing local data');
        onProgress(
          ProgressInfo(
            operation: 'restore',
            current: 2,
            total: 10,
            currentItem: 'Clearing local data',
          ),
        );

        // Delete all local projects
        final localProjects = await _localStorage.listProjects();
        for (final project in localProjects) {
          await _localStorage.deleteProject(project.id);
        }
        BackupLogger.info(
          'Local data cleared: ${localProjects.length} projects deleted',
        );
      }

      // 3. Download photos
      BackupLogger.info('Downloading photos');
      onProgress(
        ProgressInfo(
          operation: 'restore',
          current: 3,
          total: 10,
          currentItem: 'Downloading photos',
        ),
      );
      final appDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory('${appDir.path}/sunshine_annotations/images');
      if (!await photosDir.exists()) {
        await photosDir.create(recursive: true);
      }

      final photoTasks = <PhotoDownloadTask>[];
      for (final project in cloudData.projects) {
        if (project.photoStorageUrl != null) {
          final extension = project.photoStorageUrl!
              .split('.')
              .last
              .split('?')
              .first;
          final localPath = '${photosDir.path}/${project.id}.$extension';
          photoTasks.add(
            PhotoDownloadTask(
              storageUrl: project.photoStorageUrl!,
              localPath: localPath,
            ),
          );
        } else if (project.type == ProjectType.image) {
          // photoStorageUrl null ama resim projesi - Storage'dan URL oluştur
          // Storage path: users/{userId}/photos/{projectId}.jpg
          final storagePath = 'users/$_userId/photos/${project.id}.jpg';
          try {
            final ref = FirebaseStorage.instance.ref(storagePath);
            final downloadUrl = await ref.getDownloadURL();
            final localPath = '${photosDir.path}/${project.id}.jpg';
            photoTasks.add(
              PhotoDownloadTask(storageUrl: downloadUrl, localPath: localPath),
            );
            BackupLogger.info(
              'Found photo in Storage for project ${project.id}: $downloadUrl',
            );
          } catch (e) {
            // Try .png extension
            try {
              final storagePathPng = 'users/$_userId/photos/${project.id}.png';
              final refPng = FirebaseStorage.instance.ref(storagePathPng);
              final downloadUrlPng = await refPng.getDownloadURL();
              final localPath = '${photosDir.path}/${project.id}.png';
              photoTasks.add(
                PhotoDownloadTask(
                  storageUrl: downloadUrlPng,
                  localPath: localPath,
                ),
              );
              BackupLogger.info(
                'Found PNG photo in Storage for project ${project.id}',
              );
            } catch (e2) {
              BackupLogger.warning(
                'No photo found in Storage for project ${project.id}',
                report: false,
              );
            }
          }
        }
      }

      BackupLogger.info('Downloading ${photoTasks.length} photos');
      // Log all projects with their photoStorageUrl
      for (final project in cloudData.projects) {
        BackupLogger.info(
          'Project ${project.id} (${project.name}): photoStorageUrl=${project.photoStorageUrl}',
        );
      }

      final downloadedPhotos = await _storageService.downloadPhotos(
        tasks: photoTasks,
        onProgress: (info) {
          onProgress(
            ProgressInfo(
              operation: 'restore',
              current: 3 + (info.current * 4 ~/ info.total),
              total: 10,
              currentItem: 'Downloading photo ${info.current}/${info.total}',
            ),
          );
        },
      );

      BackupLogger.info('Downloaded ${downloadedPhotos.length} photos');
      for (var i = 0; i < downloadedPhotos.length; i++) {
        BackupLogger.info('Downloaded photo $i: ${downloadedPhotos[i].path}');
      }

      // 4. Restore projects to local storage
      BackupLogger.info('Restoring projects to local storage');
      onProgress(
        ProgressInfo(
          operation: 'restore',
          current: 7,
          total: 10,
          currentItem: 'Restoring projects',
        ),
      );

      // Create a map of project IDs to downloaded photo paths
      final photoPathMap = <String, String>{};
      for (
        var i = 0;
        i < photoTasks.length && i < downloadedPhotos.length;
        i++
      ) {
        final localPath = downloadedPhotos[i].path;
        final filename = localPath.split('/').last;
        final projectId = filename.split('.').first;
        photoPathMap[projectId] = localPath;
        BackupLogger.info('Photo path mapped: $projectId → $localPath');
      }

      // Load existing folder items ONCE — we'll update in memory and save once at the end
      final restoredFolderItems = await _folderStorage.loadAll();

      // Sort: folders first (parents before children), then projects
      // This ensures parent folders exist before children reference them
      final sortedProjects = List<ProjectMetadata>.from(cloudData.projects);
      sortedProjects.sort((a, b) {
        final aIsFolder = a.folderItemType == FolderItemType.folder;
        final bIsFolder = b.folderItemType == FolderItemType.folder;
        if (aIsFolder && !bIsFolder) return -1;
        if (!aIsFolder && bIsFolder) return 1;
        // Among folders: root folders (no parent) before nested ones
        if (aIsFolder && bIsFolder) {
          final aHasParent = a.parentId != null;
          final bHasParent = b.parentId != null;
          if (!aHasParent && bHasParent) return -1;
          if (aHasParent && !bHasParent) return 1;
        }
        return 0;
      });

      for (final projectMeta in sortedProjects) {
        // --- Pure folder: restore hierarchy only ---
        if (projectMeta.folderItemType == FolderItemType.folder) {
          final folderId = projectMeta.folderItemId ?? projectMeta.id;
          if (!restoredFolderItems.containsKey(folderId)) {
            restoredFolderItems[folderId] = FolderItem(
              id: folderId,
              name: sanitizeDisplayText(projectMeta.name),
              type: FolderItemType.folder,
              parentId: projectMeta.parentId,
              createdAt: projectMeta.createdAt,
              childIds: projectMeta.childIds,
              colorValue: projectMeta.colorValue,
            );
            BackupLogger.info(
              'Queued folder restore: ${projectMeta.name} (id=$folderId, parent=${projectMeta.parentId})',
            );
          }
          continue;
        }

        // --- Image / Canvas project ---
        final projectAnnotations = cloudData.annotations
            .where((a) => a.projectId == projectMeta.id)
            .toList();

        final project = ProjectItem(
          id: projectMeta.id,
          name: sanitizeDisplayText(projectMeta.name),
          type: projectMeta.type,
          imagePath: photoPathMap[projectMeta.id],
          createdAt: projectMeta.createdAt,
        );

        final annotations = projectAnnotations
            .map((a) => Annotation.fromJson(a.data))
            .toList();

        // Save annotations to AnnotationStorageService
        BackupLogger.info(
          'Saving project ${projectMeta.id} with ${annotations.length} annotations',
        );
        await _localStorage.saveProject(project, annotations);

        // Add to folder items map
        final folderItemId = projectMeta.folderItemId ?? projectMeta.id;
        if (!restoredFolderItems.containsKey(folderItemId)) {
          final folderItemType =
              projectMeta.folderItemType ??
              (projectMeta.type == ProjectType.image
                  ? FolderItemType.image
                  : FolderItemType.canvas);
          restoredFolderItems[folderItemId] = FolderItem(
            id: folderItemId,
            name: sanitizeDisplayText(projectMeta.name),
            type: folderItemType,
            parentId: projectMeta.parentId,
            createdAt: projectMeta.createdAt,
            imagePath: photoPathMap[projectMeta.id],
            projectId: projectMeta.id,
            childIds: projectMeta.childIds,
            colorValue: projectMeta.colorValue,
          );
          BackupLogger.info(
            'Queued project restore: ${projectMeta.id} (parent=${projectMeta.parentId})',
          );
        } else if (photoPathMap.containsKey(projectMeta.id)) {
          // Update imagePath for existing item
          restoredFolderItems[folderItemId] = restoredFolderItems[folderItemId]!
              .copyWith(imagePath: photoPathMap[projectMeta.id]);
        }
      }

      // Save ALL folder items in one shot — avoids race conditions
      await _folderStorage.saveAll(restoredFolderItems);
      BackupLogger.info(
        'Saved ${restoredFolderItems.length} folder items to FolderStorageService',
      );

      BackupLogger.info('All projects restored to local storage');

      // 5. Restore tasks and notes
      BackupLogger.info('Restoring ${cloudData.tasks.length} tasks');
      onProgress(
        ProgressInfo(
          operation: 'restore',
          current: 9,
          total: 10,
          currentItem: 'Restoring tasks',
        ),
      );

      if (cloudData.tasks.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final tasksKey = 'tasks_storage_$_userId';

        // Convert TaskMetadata to TaskItem JSON format
        final tasksJson = cloudData.tasks
            .map(
              (taskMeta) => {
                'id': taskMeta.id,
                'title': taskMeta.title,
                if (taskMeta.description != null)
                  'description': taskMeta.description,
                'type': taskMeta.type,
                'isCompleted': taskMeta.isCompleted,
                'priority': taskMeta.priority,
                'color': taskMeta.colorValue,
                if (taskMeta.folder != null) 'folder': taskMeta.folder,
                'fontSize': taskMeta.fontSize,
                'fontWeight': taskMeta.fontWeight,
                'createdAt': taskMeta.createdAt.toIso8601String(),
                if (taskMeta.dueDate != null)
                  'dueDate': taskMeta.dueDate!.toIso8601String(),
                'tags': taskMeta.tags,
              },
            )
            .toList();

        await prefs.setString(tasksKey, json.encode(tasksJson));
        BackupLogger.info(
          'Restored ${cloudData.tasks.length} tasks to SharedPreferences',
        );

        // Also restore folders
        final folders = cloudData.tasks
            .where((t) => t.folder != null)
            .map((t) => t.folder!)
            .toSet()
            .toList();

        if (folders.isNotEmpty) {
          final foldersKey = 'folders_storage_$_userId';
          await prefs.setString(foldersKey, json.encode(folders));
          BackupLogger.info('Restored ${folders.length} task folders');
        }
      }

      onProgress(
        ProgressInfo(
          operation: 'restore',
          current: 10,
          total: 10,
          currentItem: 'Complete',
        ),
      );

      final duration = DateTime.now().difference(startTime);
      BackupLogger.info(
        'Restore completed successfully in ${duration.inSeconds}s',
      );
      return RestoreResult.success(
        projectsRestored: cloudData.projects.length,
        tasksRestored: cloudData.tasks.length,
        photosRestored: downloadedPhotos.length,
        annotationsRestored: cloudData.annotations.length,
        duration: duration,
      );
    } catch (e, stackTrace) {
      final duration = DateTime.now().difference(startTime);
      BackupLogger.error('Restore failed', e, stackTrace);

      // Provide more helpful error messages
      String errorMessage = e.toString();
      if (errorMessage.contains('Cloud Firestore API has not been used')) {
        errorMessage =
            'Firebase Firestore API aktif değil. Lütfen Firebase Console\'dan Firestore\'u aktifleştirin.\n\nAdımlar:\n1. https://console.firebase.google.com/ adresine gidin\n2. Projenizi seçin\n3. Firestore Database\'i aktifleştirin\n\nDetaylı bilgi için FIREBASE_SETUP_INSTRUCTIONS.md dosyasına bakın.';
      } else if (errorMessage.contains('storage') ||
          errorMessage.contains('Storage')) {
        errorMessage =
            'Firebase Storage aktif değil. Lütfen Firebase Console\'dan Storage\'ı aktifleştirin.\n\nDetaylı bilgi için FIREBASE_SETUP_INSTRUCTIONS.md dosyasına bakın.';
      } else if (errorMessage.contains('permission') ||
          errorMessage.contains('Permission')) {
        errorMessage =
            'Yetki hatası. Firebase Security Rules\'ların doğru yapılandırıldığından emin olun.\n\nDetaylı bilgi için FIREBASE_SECURITY_RULES_DEPLOYMENT.md dosyasına bakın.';
      }

      return RestoreResult.failure(errorMessage, duration);
    }
  }

  /// Restore selective data types
  Future<RestoreResult> restoreSelective({
    required Set<DataType> dataTypes,
    required ProgressCallback onProgress,
  }) async {
    // For MVP, just do full restore
    return await restoreAll(onProgress: onProgress);
  }
}
