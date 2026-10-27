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
import 'package:sunshine_life_hub/services/backup/restore_signal.dart';
import 'package:sunshine_life_hub/services/backup/storage_error_utils.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';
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
      BackupLogger.error('Failed to download snapshot (${ref.fullPath})', e, st);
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
      var cloudData = snapshotData ?? await _firestoreService.fetchAllMetadata();
      BackupLogger.info(
        'Fetched ${cloudData.projects.length} projects, ${cloudData.tasks.length} tasks, ${cloudData.annotations.length} annotations',
      );

      // Firestore'da görev yoksa JSON snapshot'tan tamamla
      if (cloudData.tasks.isEmpty && snapshotData == null) {
        cloudData = await _mergeTasksFromLatestSnapshot(cloudData);
      }

      if (cloudData.tasks.isEmpty) {
        final expected = cloudData.metadata?.taskCount ?? 0;
        final reason = expected > 0
            ? 'Bulutta $expected görev görünüyor ama görev koleksiyonu/snapshot boş veya okunamadı. Yeni bir tam yedek alın.'
            : 'Yedekte görev/not kaydı yok (hiç yedeklenmemiş veya eski yedek). Görev ekleyip tam yedek alın.';
        BackupLogger.info('Restore tasks empty: $reason');
        AppErrorReporter.record(
          source: 'restore_tasks',
          message: 'Görevler/notlar geri yüklenemedi: $reason',
          fatal: false,
        );
      }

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
        if (project.folderItemType == FolderItemType.folder) continue;
        // Image and PDF projects both restore a rendered page image. Older PDF
        // backups saved type=canvas, so also honour folderItemType == pdf.
        final isVisual = project.type == ProjectType.image ||
            project.type == ProjectType.pdf ||
            project.folderItemType == FolderItemType.pdf ||
            project.folderItemType == FolderItemType.image;
        if (!isVisual) continue;

        String? storageUrl = project.photoStorageUrl;
        String? storagePath;
        String localPath = '${photosDir.path}/${project.id}.jpg';

        if (storageUrl != null && storageUrl.isNotEmpty) {
          final extension = storageUrl
              .split('.')
              .last
              .split('?')
              .first;
          localPath = '${photosDir.path}/${project.id}.$extension';
        } else {
          // Try common extensions via direct Storage path (more reliable than URL)
          for (final ext in ['jpg', 'jpeg', 'png']) {
            storagePath = 'users/$_userId/photos/${project.id}.$ext';
            localPath = '${photosDir.path}/${project.id}.$ext';
            break; // first candidate; downloadPhotoResilient tries path then URL
          }
        }

        photoTasks.add(
          PhotoDownloadTask(
            projectId: project.id,
            storageUrl: storageUrl,
            storagePath: storagePath,
            localPath: localPath,
          ),
        );
      }

      BackupLogger.info('Downloading ${photoTasks.length} photos');
      for (final project in cloudData.projects) {
        BackupLogger.info(
          'Project ${project.id} (${project.name}): photoStorageUrl=${project.photoStorageUrl}',
        );
      }

      Map<String, File> downloadedPhotoMap = {};
      try {
        downloadedPhotoMap = await _storageService.downloadPhotos(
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
      } catch (e, st) {
        if (!isBenignStorageError(e)) {
          BackupLogger.warning(
            'Photo download batch issue (continuing restore): $e',
            report: false,
          );
        }
      }

      BackupLogger.info('Downloaded ${downloadedPhotoMap.length} photos');
      for (final entry in downloadedPhotoMap.entries) {
        BackupLogger.info('Downloaded photo ${entry.key}: ${entry.value.path}');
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
      for (final entry in downloadedPhotoMap.entries) {
        photoPathMap[entry.key] = entry.value.path;
        BackupLogger.info('Photo path mapped: ${entry.key} → ${entry.value.path}');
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
        try {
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

        // Correct the project type from folderItemType when available so PDF
        // pages (and images) render after restore, including older backups that
        // stored PDFs as canvas.
        final restoredType = switch (projectMeta.folderItemType) {
          FolderItemType.pdf => ProjectType.pdf,
          FolderItemType.image => ProjectType.image,
          _ => projectMeta.type,
        };

        // Restore the raw (uncompressed) source PDF when available.
        String? restoredPdfPath;
        if (restoredType == ProjectType.pdf) {
          final pdfDir = Directory(
            '${appDir.path}/sunshine_annotations/pdf_sources',
          );
          if (!await pdfDir.exists()) {
            await pdfDir.create(recursive: true);
          }
          try {
            final pdfFile = await _storageService.downloadPdfResilient(
              projectId: projectMeta.id,
              localPath: '${pdfDir.path}/${projectMeta.id}.pdf',
              storageUrl: projectMeta.pdfStorageUrl,
            );
            restoredPdfPath = pdfFile?.path;
          } catch (e) {
            if (!isBenignStorageError(e)) {
              BackupLogger.warning(
                'PDF download failed for ${projectMeta.id}: $e',
                report: false,
              );
            }
          }
        }

        final project = ProjectItem(
          id: projectMeta.id,
          name: sanitizeDisplayText(projectMeta.name),
          type: restoredType,
          imagePath: photoPathMap[projectMeta.id],
          createdAt: projectMeta.createdAt,
          pdfPath: restoredPdfPath,
          pdfPageIndex: projectMeta.pdfPageIndex,
          pdfPageCount: projectMeta.pdfPageCount,
          pdfPages: projectMeta.pdfPages,
        );

        final annotations = projectAnnotations
            .map((a) => Annotation.fromJson(a.data))
            .toList();

        // Save annotations to AnnotationStorageService
        BackupLogger.info(
          'Saving project ${projectMeta.id} with ${annotations.length} annotations',
        );
        await _localStorage.saveProject(
          project,
          annotations,
          editLocked: projectMeta.editLocked,
        );

        // Sync lock pref so annotate screen picks it up immediately.
        if (projectMeta.editLocked) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('edit_locked_${projectMeta.id}', true);
        }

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
        } catch (e, st) {
          if (!isBenignStorageError(e)) {
            BackupLogger.error(
              'Failed to restore project ${projectMeta.id} (${projectMeta.name})',
              e,
              st,
              false,
            );
          }
        }
      }

      // Save ALL folder items in one shot — avoids race conditions
      await _folderStorage.saveAll(restoredFolderItems, schedule: false);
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

      var tasksRestoredCount = 0;
      if (cloudData.tasks.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        // Ensure latest values are visible across isolates/caches
        await prefs.reload();
        final tasksKey = 'tasks_storage_$_userId';

        final tasksJson = <Map<String, dynamic>>[];
        var parseFailed = 0;
        for (final taskMeta in cloudData.tasks) {
          try {
            tasksJson.add(taskMeta.toTaskItemJson());
          } catch (e, st) {
            parseFailed++;
            BackupLogger.error('Task convert failed ${taskMeta.id}', e, st, false);
          }
        }

        await prefs.setString(tasksKey, json.encode(tasksJson));
        // Verify write
        final verify = prefs.getString(tasksKey);
        if (verify == null || verify.isEmpty) {
          AppErrorReporter.record(
            source: 'restore_tasks',
            message:
                'Görevler SharedPreferences\'a yazılamadı (uid=$_userId). Depolama izni veya disk hatası olabilir.',
            fatal: true,
          );
        } else {
          tasksRestoredCount = tasksJson.length;
          BackupLogger.info(
            'Restored $tasksRestoredCount tasks to SharedPreferences ($tasksKey)',
          );
          if (parseFailed > 0) {
            AppErrorReporter.record(
              source: 'restore_tasks',
              message:
                  '$parseFailed görev dönüştürülemedi; $tasksRestoredCount görev yazıldı.',
              fatal: false,
            );
          }
        }

        final folders = cloudData.taskFolders.isNotEmpty
            ? cloudData.taskFolders
            : cloudData.tasks
                .where((t) => t.folder != null)
                .map((t) => t.folder!)
                .toSet()
                .toList();

        if (folders.isNotEmpty) {
          final foldersKey = 'folders_storage_$_userId';
          await prefs.setString(foldersKey, json.encode(folders));
          BackupLogger.info('Restored ${folders.length} task folders');
        }
      } else if (cloudData.taskFolders.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final foldersKey = 'folders_storage_$_userId';
        await prefs.setString(
          foldersKey,
          json.encode(cloudData.taskFolders),
        );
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
      RestoreSignal.notifyDataRestored();
      return RestoreResult.success(
        projectsRestored: cloudData.projects.length,
        tasksRestored: tasksRestoredCount,
        photosRestored: downloadedPhotoMap.length,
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
          errorMessage.contains('Storage') ||
          errorMessage.contains('firebase_storage')) {
        errorMessage =
            'Fotoğraf indirme hatası. Projeler ve görevler yine de geri yüklenebilir — tekrar deneyin. Storage kurallarının yayınlandığından emin olun (firebase deploy --only storage).';
      } else if (errorMessage.contains('permission') ||
          errorMessage.contains('Permission')) {
        errorMessage =
            'Yetki hatası. Firebase Security Rules\'ların doğru yapılandırıldığından emin olun.\n\nDetaylı bilgi için FIREBASE_SECURITY_RULES_DEPLOYMENT.md dosyasına bakın.';
      }

      return RestoreResult.failure(errorMessage, duration);
    }
  }

  /// Firestore görevleri boşsa en son JSON snapshot'tan görevleri birleştir.
  Future<CloudBackupData> _mergeTasksFromLatestSnapshot(
    CloudBackupData cloudData,
  ) async {
    try {
      final snapshots = await getAvailableSnapshots();
      if (snapshots.isEmpty) {
        AppErrorReporter.record(
          source: 'restore_tasks',
          message:
              'Firestore\'da görev yok ve Storage\'da JSON snapshot bulunamadı. Görevler yedeklenmemiş olabilir — tam yedek alın.',
          fatal: false,
        );
        return cloudData;
      }

      // En yeni snapshot genelde listenin başında / sonunda — hepsini dene
      for (final ref in snapshots) {
        final snap = await downloadSnapshot(ref);
        if (snap == null || snap.tasks.isEmpty) continue;

        BackupLogger.info(
          'Merged ${snap.tasks.length} tasks from snapshot ${ref.name}',
        );
        AppErrorReporter.record(
          source: 'restore_tasks',
          message:
              'Firestore görevleri boştu; ${snap.tasks.length} görev snapshot (${ref.name}) üzerinden alındı.',
          fatal: false,
        );
        return CloudBackupData(
          projects: cloudData.projects.isNotEmpty
              ? cloudData.projects
              : snap.projects,
          tasks: snap.tasks,
          taskFolders: cloudData.taskFolders.isNotEmpty
              ? cloudData.taskFolders
              : snap.taskFolders,
          annotations: cloudData.annotations.isNotEmpty
              ? cloudData.annotations
              : snap.annotations,
          preferences: cloudData.preferences ?? snap.preferences,
          metadata: cloudData.metadata ?? snap.metadata,
        );
      }

      AppErrorReporter.record(
        source: 'restore_tasks',
        message:
            'Snapshot\'larda da görev bulunamadı. Uygulamada görev ekleyip Ayarlar → Yedek → Tam yedek alın.',
        fatal: false,
      );
    } catch (e, st) {
      BackupLogger.error('Snapshot task merge failed', e, st, false);
      AppErrorReporter.record(
        source: 'restore_tasks',
        message: 'Snapshot\'tan görev birleştirme başarısız: $e',
        error: e,
        stackTrace: st,
        fatal: false,
      );
    }
    return cloudData;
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
