import 'dart:io';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/models/backup/backup_result.dart';
import 'package:sunshine_life_hub/models/backup/project_metadata.dart';
import 'package:sunshine_life_hub/models/backup/task_metadata.dart';
import 'package:sunshine_life_hub/models/backup/annotation_metadata.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/models/backup/offline_operation.dart';
import 'package:sunshine_life_hub/services/backup/firestore_service.dart';
import 'package:sunshine_life_hub/services/backup/storage_service.dart';
import 'package:sunshine_life_hub/services/backup/delta_sync_manager.dart';
import 'package:sunshine_life_hub/services/backup/debounce_timer.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';
import 'package:sunshine_life_hub/services/backup/backup_preferences.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/services/backup/backup_run_tracker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

class BackupService {
  final FirestoreService _firestoreService;
  final StorageService _storageService;
  final AnnotationStorageService _localStorage;
  final DeltaSyncManager _deltaSyncManager;
  final DebounceTimer _debounceTimer;
  final OfflineQueueManager _offlineQueue;
  final FirebaseAuth _auth;
  final Connectivity _connectivity;
  final Uuid _uuid = const Uuid();
  bool _isBackupRunning = false;

  static BackupService? _instance;

  BackupService._({
    required FirestoreService firestoreService,
    required StorageService storageService,
    required AnnotationStorageService localStorage,
    required DeltaSyncManager deltaSyncManager,
    required DebounceTimer debounceTimer,
    required OfflineQueueManager offlineQueue,
    required FirebaseAuth auth,
    Connectivity? connectivity,
  })  : _firestoreService = firestoreService,
        _storageService = storageService,
        _localStorage = localStorage,
        _deltaSyncManager = deltaSyncManager,
        _debounceTimer = debounceTimer,
        _offlineQueue = offlineQueue,
        _auth = auth,
        _connectivity = connectivity ?? Connectivity();

  static Future<BackupService> getInstance({
    FirestoreService? firestoreService,
    StorageService? storageService,
    AnnotationStorageService? localStorage,
    DeltaSyncManager? deltaSyncManager,
    DebounceTimer? debounceTimer,
    OfflineQueueManager? offlineQueue,
    FirebaseAuth? auth,
  }) async {
    if (_instance == null) {
      // Import SharedPreferences at the top of the file
      final prefs = await SharedPreferences.getInstance();
      
      final service = BackupService._(
        firestoreService: firestoreService ?? FirestoreService(),
        storageService: storageService ?? StorageService(),
        localStorage: localStorage ?? AnnotationStorageService(),
        deltaSyncManager: deltaSyncManager ?? DeltaSyncManager(prefs),
        debounceTimer: debounceTimer ?? DebounceTimer(),
        offlineQueue: offlineQueue ?? OfflineQueueManager(prefs),
        auth: auth ?? FirebaseAuth.instance,
      );
      _instance = service;
    }
    return _instance!;
  }

  String? get _userId => _auth.currentUser?.uid;

  /// Maps a folder item type to the project type persisted in the backup.
  /// PDF projects were previously stored as [ProjectType.canvas], which caused
  /// their rendered page to be skipped on restore (only the name survived).
  static ProjectType _projectTypeFor(FolderItemType type) {
    switch (type) {
      case FolderItemType.image:
        return ProjectType.image;
      case FolderItemType.pdf:
        return ProjectType.pdf;
      case FolderItemType.canvas:
      case FolderItemType.folder:
        return ProjectType.canvas;
    }
  }

  /// Immediately runs a delta backup if there are pending local changes.
  ///
  /// Used when the app goes to the background/exits so a change made in the last
  /// debounce window is not lost. Bypasses the debounce timer but still honours
  /// auth, connectivity and the "already running" guard.
  Future<void> flushPendingBackup() async {
    if (_userId == null) return;
    if (_isBackupRunning) {
      BackupLogger.info('Flush skipped: a backup is already running');
      return;
    }

    try {
      final autoEnabled = await BackupPreferences.isAutoBackupEnabled();
      if (!autoEnabled) return;

      final changedItems = await _deltaSyncManager.getChangedItems();
      if (changedItems.isEmpty) {
        BackupLogger.info('Flush skipped: no pending changes');
        return;
      }

      final connectivityResult = await _connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((result) =>
          result == ConnectivityResult.mobile ||
          result == ConnectivityResult.wifi ||
          result == ConnectivityResult.ethernet);
      if (!isOnline) {
        BackupLogger.warning('Flush deferred: device offline, queueing backup');
        await _addToOfflineQueue(BackupType.delta);
        return;
      }

      final wifiOnly = await BackupPreferences.getWifiOnly();
      if (wifiOnly) {
        final onWifi = connectivityResult.any((result) =>
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.ethernet);
        if (!onWifi) {
          BackupLogger.warning('Flush deferred: WiFi-only mode, queueing backup');
          await _addToOfflineQueue(BackupType.delta);
          return;
        }
      }

      _isBackupRunning = true;
      _debounceTimer.cancel();
      BackupLogger.info('Flushing pending delta backup (app leaving foreground)');
      await backupDelta(onProgress: (_) {});
    } catch (e, stackTrace) {
      BackupLogger.error('Flush backup failed', e, stackTrace);
    } finally {
      _isBackupRunning = false;
    }
  }

  /// Schedule automatic backup with debounce (sıklık ayarlarından okunur).
  Future<void> scheduleBackup({
    required BackupType type,
    Duration? debounceDelay,
  }) async {
    if (_userId == null) {
      return;
    }

    final autoEnabled = await BackupPreferences.isAutoBackupEnabled();
    if (!autoEnabled) {
      BackupLogger.info('Otomatik yedekleme kapalı (manuel mod)');
      return;
    }

    final delay = debounceDelay ?? await BackupPreferences.getDebounceDelay();
    if (delay == null) {
      return;
    }

    BackupLogger.info(
      'Scheduling backup: type=$type (debounce: ${delay.inSeconds}s)',
    );
    _debounceTimer.schedule(() async {
      if (_isBackupRunning) {
        BackupLogger.info('Backup already running, skipping scheduled run');
        return;
      }

      try {
        _isBackupRunning = true;
        final connectivityResult = await _connectivity.checkConnectivity();
        final isOnline = connectivityResult.any((result) =>
            result == ConnectivityResult.mobile ||
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.ethernet);

        if (!isOnline) {
          BackupLogger.warning('Device offline, adding backup to queue');
          await _addToOfflineQueue(type);
          return;
        }

        final wifiOnly = await BackupPreferences.getWifiOnly();
        if (wifiOnly) {
          final onWifi = connectivityResult.any((result) =>
              result == ConnectivityResult.wifi ||
              result == ConnectivityResult.ethernet);
          if (!onWifi) {
            BackupLogger.warning(
              'WiFi-only modu aktif; mobil veride yedekleme ertelendi',
            );
            await _addToOfflineQueue(type);
            return;
          }
        }

        BackupLogger.info('Starting scheduled backup: type=$type');
        if (type == BackupType.delta) {
          await backupDelta(onProgress: (_) {});
        } else {
          await backupAll(onProgress: (_) {});
        }
        BackupLogger.info('Scheduled backup completed successfully');
      } catch (e, stackTrace) {
        BackupLogger.error('Scheduled backup failed', e, stackTrace);
      } finally {
        _isBackupRunning = false;
      }
    }, delay: delay);
  }

  /// Add backup operation to offline queue
  Future<void> _addToOfflineQueue(BackupType type) async {
    try {
      BackupLogger.info('Adding backup to offline queue: type=$type');
      final operation = OfflineOperation(
        id: _uuid.v4(),
        type: OperationType.backup,
        dataType: DataType.project, // Generic for now
        data: {
          'backupType': type.name,
          'timestamp': DateTime.now().toIso8601String(),
        },
        timestamp: DateTime.now(),
      );

      await _offlineQueue.enqueue(operation);
      BackupLogger.info('Backup added to offline queue successfully');
    } catch (e, stackTrace) {
      BackupLogger.error('Failed to add backup to offline queue', e, stackTrace);
    }
  }

  /// Full backup of all data.
  /// [notifyUser] true ise ilerleme + tamamlandı yerel bildirimi gösterilir.
  Future<BackupResult> backupAll({
    required ProgressCallback onProgress,
    bool notifyUser = false,
  }) async {
    if (_userId == null) {
      BackupLogger.error('Backup failed: User not authenticated');
      return BackupResult.failure('User not authenticated', Duration.zero);
    }

    BackupLogger.info('Starting full backup for user: $_userId');
    final startTime = DateTime.now();
    if (notifyUser) {
      await BackupRunTracker.instance.begin();
    }

    try {
      // 1. Load all local data
      BackupLogger.info('Loading local projects');
      onProgress(ProgressInfo(operation: 'backup', current: 1, total: 10, currentItem: 'Loading projects'));
      if (notifyUser) {
        await BackupRunTracker.instance.updatePhase('Projeler hazırlanıyor…');
      }
      
      // Load from FolderStorageService (primary storage used by UI)
      final folderService = FolderStorageService();
      final folderItems = await folderService.loadAll();
      
      // Convert ALL folder items to ProjectMetadata (including pure folders)
      final projects = <ProjectMetadata>[];
      final deletedProjectIds = <String>[]; // Track deleted items for cloud cleanup

      for (final item in folderItems.values) {
        if (item.deletedAt != null) {
          // Collect deleted project IDs for Firestore cleanup
          if (item.projectId != null) {
            deletedProjectIds.add(item.projectId!);
          }
          continue; // skip trashed items from backup
        }

        if (item.type == FolderItemType.folder) {
          // Pure folder â€” no projectId, but we still need to back up hierarchy
          projects.add(ProjectMetadata(
            id: item.id, // use folderItem.id as the backup key
            name: item.name,
            type: ProjectType.canvas, // placeholder type for folders
            createdAt: item.createdAt,
            annotationCount: 0,
            folderItemId: item.id,
            parentId: item.parentId,
            childIds: item.childIds,
            colorValue: item.colorValue,
            folderItemType: FolderItemType.folder,
          ));
        } else if (item.projectId != null) {
          // Image, PDF or canvas project
          projects.add(ProjectMetadata(
            id: item.projectId!,
            name: item.name,
            type: _projectTypeFor(item.type),
            createdAt: item.createdAt,
            annotationCount: 0, // filled below
            folderItemId: item.id,
            parentId: item.parentId,
            childIds: item.childIds,
            colorValue: item.colorValue,
            folderItemType: item.type,
          ));
        }
      }

      BackupLogger.info('Loading local annotations');
      onProgress(ProgressInfo(operation: 'backup', current: 2, total: 12, currentItem: 'Loading annotations'));
      
      // Load annotations per project and track which project they belong to
      final allAnnotations = <Annotation>[];
      final annotationProjectMap = <String, String>{}; // annotationId -> projectId
      final editLockedByProject = <String, bool>{};
      
      for (final project in projects) {
        if (project.folderItemType == FolderItemType.folder) continue; // folders have no annotations
        final projectData = await _localStorage.loadProject(project.id);
        if (projectData != null) {
          editLockedByProject[project.id] = projectData.editLocked;
          for (final annotation in projectData.annotations) {
            allAnnotations.add(annotation);
            annotationProjectMap[annotation.id] = project.id;
          }
        }
      }

      // Load tasks and notes from SharedPreferences
      BackupLogger.info('Loading local tasks and notes');
      onProgress(ProgressInfo(operation: 'backup', current: 3, total: 12, currentItem: 'Loading tasks'));
      final taskMetadataList = await _loadLocalTasks();
      final taskFolders = await _loadLocalTaskFolders();
      BackupLogger.info('Loaded ${taskMetadataList.length} tasks/notes from local storage');

      // 2. Convert to metadata — update annotation counts
      BackupLogger.info('Preparing metadata: ${projects.length} items, ${allAnnotations.length} annotations, ${taskMetadataList.length} tasks');
      onProgress(ProgressInfo(operation: 'backup', current: 4, total: 12, currentItem: 'Preparing metadata'));      // 2. Convert to metadata â€” update annotation counts
      BackupLogger.info('Preparing metadata: ${projects.length} items, ${allAnnotations.length} annotations');
      onProgress(ProgressInfo(operation: 'backup', current: 3, total: 10, currentItem: 'Preparing metadata'));
      final projectMetadata = projects.map((p) => ProjectMetadata(
            id: p.id,
            name: p.name,
            type: p.type,
            photoStorageUrl: null, // Will be updated after upload
            createdAt: p.createdAt,
            lastModified: null,
            annotationCount: allAnnotations.where((a) => annotationProjectMap[a.id] == p.id).length,
            editLocked: editLockedByProject[p.id] ?? false,
            folderItemId: p.folderItemId,
            parentId: p.parentId,
            childIds: p.childIds,
            colorValue: p.colorValue,
            folderItemType: p.folderItemType,
          )).toList();

      final annotationMetadata = allAnnotations.map((a) => AnnotationMetadata(
            id: a.id,
            projectId: annotationProjectMap[a.id] ?? '', // Use tracked project ID
            type: a.type.name,
            data: a.toJson(),
            createdAt: DateTime.now(),
          )).where((a) => a.projectId.isNotEmpty).toList();

      // 3. Upload photos
      BackupLogger.info('Uploading photos');
      onProgress(ProgressInfo(operation: 'backup', current: 5, total: 12, currentItem: 'Uploading photos'));
      final photoTasks = <PhotoUploadTask>[];
      for (final project in projectMetadata) {
        // Image and PDF projects carry a rendered image; folders/canvas don't.
        if (project.folderItemType != FolderItemType.image &&
            project.folderItemType != FolderItemType.pdf) {
          continue;
        }
        // Get imagePath from the original folderItem
        final folderItem = folderItems.values.firstWhere(
          (item) => item.projectId == project.id,
          orElse: () => FolderItem(id: '', name: '', type: FolderItemType.image, createdAt: DateTime.now()),
        );
        if (folderItem.imagePath != null) {
          final file = File(folderItem.imagePath!);
          if (await file.exists()) {
            photoTasks.add(PhotoUploadTask(file: file, projectId: project.id));
          }
        }
      }

      BackupLogger.info('Uploading ${photoTasks.length} photos');
      final photoUrlMap = await _storageService.uploadPhotos(
        tasks: photoTasks,
        onProgress: (info) {
          onProgress(ProgressInfo(
            operation: 'backup',
            current: 5 + (info.current * 2 ~/ info.total),
            total: 12,
            currentItem: 'Uploading photo ${info.current}/${info.total}',
          ));
        },
      );

      if (photoTasks.isNotEmpty && photoUrlMap.isEmpty) {
        BackupLogger.warning(
          'Hiçbir fotoğraf Storage\'a yüklenemedi. Firebase Storage kurallarını ve '
          'Storage\'ın aktif olduğunu kontrol edin.',
        );
      }

      // Update project metadata with photo URLs
      for (final task in photoTasks) {
        final projectId = task.projectId;
        final photoUrl = photoUrlMap[projectId];
        if (photoUrl == null) continue;
        BackupLogger.info('Setting photoStorageUrl for project $projectId: $photoUrl');
        final index = projectMetadata.indexWhere((p) => p.id == projectId);
        if (index != -1) {
          final existing = projectMetadata[index];
          projectMetadata[index] = ProjectMetadata(
            id: existing.id,
            name: existing.name,
            type: existing.type,
            photoStorageUrl: photoUrl,
            createdAt: existing.createdAt,
            lastModified: DateTime.now(),
            annotationCount: existing.annotationCount,
            folderItemId: existing.folderItemId,
            parentId: existing.parentId,
            childIds: existing.childIds,
            colorValue: existing.colorValue,
            folderItemType: existing.folderItemType,
          );
          BackupLogger.info('Updated projectMetadata[$index] with photoStorageUrl (parent=${existing.parentId})');
        } else {
          BackupLogger.warning('Could not find project $projectId in metadata list');
        }
      }

      // 3b. Upload raw (uncompressed) source PDFs for PDF projects
      BackupLogger.info('Uploading raw PDF sources');
      for (var i = 0; i < projectMetadata.length; i++) {
        final p = projectMetadata[i];
        if (p.folderItemType != FolderItemType.pdf) continue;
        final data = await _localStorage.loadProject(p.id);
        final pdfPath = data?.project.pdfPath;
        final pageIndex = data?.project.pdfPageIndex;
        final pageCount = data?.project.pdfPageCount;
        final pdfPages = data?.project.pdfPages;
        String? pdfUrl;
        if (pdfPath != null) {
          final pdfFile = File(pdfPath);
          if (await pdfFile.exists()) {
            try {
              pdfUrl = await _storageService.uploadPdf(
                file: pdfFile,
                projectId: p.id,
                onProgress: (_) {},
              );
            } catch (e) {
              BackupLogger.warning('Raw PDF upload failed for ${p.id}: $e');
            }
          }
        }
        projectMetadata[i] = p.copyWith(
          pdfStorageUrl: pdfUrl,
          pdfPageIndex: pageIndex,
          pdfPageCount: pageCount,
          pdfPages: pdfPages,
        );
      }

      // 4. Save to Firestore
      BackupLogger.info('Saving projects to Firestore');
      onProgress(ProgressInfo(operation: 'backup', current: 8, total: 12, currentItem: 'Saving projects'));
      await _firestoreService.saveProjects(projectMetadata);

      // Delete trashed items from Firestore
      if (deletedProjectIds.isNotEmpty) {
        BackupLogger.info('Deleting ${deletedProjectIds.length} trashed projects from Firestore');
        for (final projectId in deletedProjectIds) {
          try {
            await _firestoreService.deleteProject(projectId);
          } catch (e) {
            BackupLogger.warning('Could not delete trashed project $projectId from Firestore: $e');
          }
        }
      }

      BackupLogger.info('Saving annotations to Firestore');
      onProgress(ProgressInfo(operation: 'backup', current: 9, total: 12, currentItem: 'Saving annotations'));
      await _firestoreService.saveAnnotations(annotationMetadata);

      BackupLogger.info('Saving tasks to Firestore');
      onProgress(ProgressInfo(operation: 'backup', current: 10, total: 12, currentItem: 'Saving tasks'));
      await _firestoreService.saveTasks(taskMetadataList);

      // 5. Save backup metadata
      BackupLogger.info('Saving backup metadata');
      onProgress(ProgressInfo(operation: 'backup', current: 11, total: 12, currentItem: 'Saving metadata'));
      final metadata = BackupMetadata(
        userId: _userId!,
        timestamp: DateTime.now(),
        version: '1.0',
        projectCount: projectMetadata.length,
        taskCount: taskMetadataList.length,
        photoCount: photoTasks.length,
        annotationCount: annotationMetadata.length,
        totalSizeBytes: 0,
        type: BackupType.full,
      );

      await _firestoreService.saveBackupMetadata(
        metadata,
        taskFolders: taskFolders,
      );

      await _persistJsonSnapshot(
        projects: projectMetadata,
        tasks: taskMetadataList,
        taskFolders: taskFolders,
        annotations: annotationMetadata,
        metadata: metadata,
      );

      // 6. Update sync time
      await _deltaSyncManager.updateLastSyncTime(DateTime.now());
      await _deltaSyncManager.clearChanges();

      onProgress(ProgressInfo(operation: 'backup', current: 12, total: 12, currentItem: 'Complete'));

      final duration = DateTime.now().difference(startTime);
      BackupLogger.info('Full backup completed successfully in ${duration.inSeconds}s');
      if (notifyUser) {
        await BackupRunTracker.instance.completeSuccess(
          projectCount: metadata.projectCount,
          photoCount: metadata.photoCount,
        );
      }
      return BackupResult.success(metadata, duration);
    } catch (e, stackTrace) {
      final duration = DateTime.now().difference(startTime);
      BackupLogger.error('Full backup failed', e, stackTrace);
      
      // Provide more helpful error messages
      String errorMessage = e.toString();
      if (errorMessage.contains('Cloud Firestore API has not been used')) {
        errorMessage = 'Firebase Firestore API aktif deÄŸil. LÃ¼tfen Firebase Console\'dan Firestore\'u aktifleÅŸtirin.\n\nAdÄ±mlar:\n1. https://console.firebase.google.com/ adresine gidin\n2. Projenizi seÃ§in\n3. Firestore Database\'i aktifleÅŸtirin\n\nDetaylÄ± bilgi iÃ§in FIREBASE_SETUP_INSTRUCTIONS.md dosyasÄ±na bakÄ±n.';
      } else if (errorMessage.contains('storage') || errorMessage.contains('Storage')) {
        errorMessage = 'Firebase Storage aktif deÄŸil. LÃ¼tfen Firebase Console\'dan Storage\'Ä± aktifleÅŸtirin.\n\nDetaylÄ± bilgi iÃ§in FIREBASE_SETUP_INSTRUCTIONS.md dosyasÄ±na bakÄ±n.';
      } else if (errorMessage.contains('permission') || errorMessage.contains('Permission')) {
        errorMessage = 'Yetki hatasÄ±. Firebase Security Rules\'larÄ±n doÄŸru yapÄ±landÄ±rÄ±ldÄ±ÄŸÄ±ndan emin olun.\n\nDetaylÄ± bilgi iÃ§in FIREBASE_SECURITY_RULES_DEPLOYMENT.md dosyasÄ±na bakÄ±n.';
      }

      if (notifyUser) {
        await BackupRunTracker.instance.completeFailure(errorMessage);
      }
      
      return BackupResult.failure(errorMessage, duration);
    }
  }

  /// Delta backup — only uploads data for projects that actually changed.
  /// Preserves existing storage URLs for unchanged projects.
  Future<BackupResult> backupDelta({
    required ProgressCallback onProgress,
  }) async {
    if (_userId == null) {
      BackupLogger.error('Delta backup failed: User not authenticated');
      return BackupResult.failure('User not authenticated', Duration.zero);
    }

    BackupLogger.info('Starting delta backup for user: $_userId');
    final startTime = DateTime.now();

    try {
      // 1. Determine which items changed
      final changedItems = await _deltaSyncManager.getChangedItems();
      BackupLogger.info('Found ${changedItems.length} changed items');

      if (changedItems.isEmpty) {
        BackupLogger.info('No changes to backup');
        return BackupResult.success(null, Duration.zero);
      }

      final changedProjectIds = changedItems
          .where((item) => item.dataType == DataType.project)
          .map((item) => item.itemId)
          .toSet();

      BackupLogger.info('Changed project IDs: $changedProjectIds');

      // 2. Load full folder hierarchy
      onProgress(ProgressInfo(operation: 'delta', current: 1, total: 6, currentItem: 'Loading projects'));
      final folderService = FolderStorageService();
      final folderItems = await folderService.loadAll();

      final projects = <ProjectMetadata>[];
      final deletedProjectIds = <String>[];

      for (final item in folderItems.values) {
        if (item.deletedAt != null) {
          if (item.projectId != null) deletedProjectIds.add(item.projectId!);
          continue;
        }
        if (item.type == FolderItemType.folder) {
          projects.add(ProjectMetadata(
            id: item.id,
            name: item.name,
            type: ProjectType.canvas,
            createdAt: item.createdAt,
            annotationCount: 0,
            folderItemId: item.id,
            parentId: item.parentId,
            childIds: item.childIds,
            colorValue: item.colorValue,
            folderItemType: FolderItemType.folder,
          ));
        } else if (item.projectId != null) {
          projects.add(ProjectMetadata(
            id: item.projectId!,
            name: item.name,
            type: _projectTypeFor(item.type),
            createdAt: item.createdAt,
            annotationCount: 0,
            folderItemId: item.id,
            parentId: item.parentId,
            childIds: item.childIds,
            colorValue: item.colorValue,
            folderItemType: item.type,
          ));
        }
      }

      // 3. Load annotations only for changed projects
      onProgress(ProgressInfo(operation: 'delta', current: 2, total: 6, currentItem: 'Loading annotations'));
      final allAnnotations = <Annotation>[];
      final annotationProjectMap = <String, String>{};

      for (final project in projects) {
        if (project.folderItemType == FolderItemType.folder) continue;
        if (!changedProjectIds.contains(project.id)) continue;
        final projectData = await _localStorage.loadProject(project.id);
        if (projectData != null) {
          for (final annotation in projectData.annotations) {
            allAnnotations.add(annotation);
            annotationProjectMap[annotation.id] = project.id;
          }
        }
      }

      // 4. Fetch existing cloud URLs so unchanged projects keep their photos
      onProgress(ProgressInfo(operation: 'delta', current: 3, total: 6, currentItem: 'Fetching cloud metadata'));
      final existingPhotoUrls = <String, String?>{};
      final existingPdfUrls = <String, String?>{};
      final existingPdfPageIndex = <String, int?>{};
      final existingPdfPageCount = <String, int?>{};
      final existingPdfPages = <String, List<int>?>{};
      try {
        final cloudData = await _firestoreService.fetchAllMetadata();
        for (final p in cloudData.projects) {
          existingPhotoUrls[p.id] = p.photoStorageUrl;
          existingPdfUrls[p.id] = p.pdfStorageUrl;
          existingPdfPageIndex[p.id] = p.pdfPageIndex;
          existingPdfPageCount[p.id] = p.pdfPageCount;
          existingPdfPages[p.id] = p.pdfPages;
        }
        BackupLogger.info('Fetched ${existingPhotoUrls.length} existing photo URLs from cloud');
      } catch (e) {
        BackupLogger.warning('Could not fetch existing cloud metadata: $e');
      }

      // 5. Build metadata — upload ONLY changed image/PDF projects
      onProgress(ProgressInfo(operation: 'delta', current: 4, total: 6, currentItem: 'Uploading changed photos'));
      final projectMetadata = <ProjectMetadata>[];
      // Changed image/PDF projects whose photo could not be uploaded this run.
      // Their change marker must survive clearChanges() so the next backup retries.
      final unresolvedProjectIds = <String>{};

      for (final project in projects) {
        final isChanged = changedProjectIds.contains(project.id);
        String? photoUrl = existingPhotoUrls[project.id];
        // Preserve the raw PDF already in the cloud for unchanged projects.
        String? pdfUrl = existingPdfUrls[project.id];
        int? pdfPageIndex = existingPdfPageIndex[project.id];
        int? pdfPageCount = existingPdfPageCount[project.id];
        List<int>? pdfPages = existingPdfPages[project.id];

        final isPdf = project.folderItemType == FolderItemType.pdf;
        final carriesPhoto =
            project.folderItemType == FolderItemType.image || isPdf;

        if (isChanged && carriesPhoto) {
          final folderItem = folderItems.values.firstWhere(
            (item) => item.projectId == project.id,
            orElse: () => FolderItem(id: '', name: '', type: FolderItemType.image, createdAt: DateTime.now()),
          );
          var uploaded = false;
          if (folderItem.imagePath != null) {
            final file = File(folderItem.imagePath!);
            if (await file.exists()) {
              try {
                BackupLogger.info('Delta: uploading photo for changed project ${project.id}');
                photoUrl = await _storageService.uploadPhoto(
                  file: file,
                  projectId: project.id,
                  onProgress: (_) {},
                );
                uploaded = photoUrl.isNotEmpty;
              } catch (e) {
                BackupLogger.warning('Delta: photo upload failed for ${project.id}: $e');
              }
            }
          }

          // For changed PDF projects also upload the raw (uncompressed) source.
          if (isPdf) {
            final data = await _localStorage.loadProject(project.id);
            pdfPageIndex = data?.project.pdfPageIndex;
            pdfPageCount = data?.project.pdfPageCount;
            pdfPages = data?.project.pdfPages;
            final pdfPath = data?.project.pdfPath;
            var pdfUploaded = false;
            if (pdfPath != null) {
              final pdfFile = File(pdfPath);
              if (await pdfFile.exists()) {
                try {
                  BackupLogger.info('Delta: uploading raw PDF for changed project ${project.id}');
                  pdfUrl = await _storageService.uploadPdf(
                    file: pdfFile,
                    projectId: project.id,
                    onProgress: (_) {},
                  );
                  pdfUploaded = pdfUrl.isNotEmpty;
                } catch (e) {
                  BackupLogger.warning('Delta: raw PDF upload failed for ${project.id}: $e');
                }
              }
            }
            if (!pdfUploaded && (pdfUrl == null || pdfUrl.isEmpty)) {
              unresolvedProjectIds.add(project.id);
            }
          }

          // If we still have no usable photo URL for a visual project, keep it
          // marked as changed so the content is retried instead of lost.
          if (!uploaded && (photoUrl == null || photoUrl.isEmpty)) {
            unresolvedProjectIds.add(project.id);
          }
        }

        projectMetadata.add(ProjectMetadata(
          id: project.id,
          name: project.name,
          type: project.type,
          photoStorageUrl: photoUrl,
          createdAt: project.createdAt,
          lastModified: isChanged ? DateTime.now() : null,
          annotationCount: allAnnotations.where((a) => annotationProjectMap[a.id] == project.id).length,
          pdfStorageUrl: pdfUrl,
          pdfPageIndex: pdfPageIndex,
          pdfPageCount: pdfPageCount,
          pdfPages: pdfPages,
          folderItemId: project.folderItemId,
          parentId: project.parentId,
          childIds: project.childIds,
          colorValue: project.colorValue,
          folderItemType: project.folderItemType,
        ));
      }

      // 6. Save to Firestore
      onProgress(ProgressInfo(operation: 'delta', current: 5, total: 6, currentItem: 'Saving to cloud'));
      await _firestoreService.saveProjects(projectMetadata);

      for (final projectId in deletedProjectIds) {
        try { await _firestoreService.deleteProject(projectId); } catch (_) {}
      }

      if (allAnnotations.isNotEmpty) {
        final annotationMetadata = allAnnotations.map((a) => AnnotationMetadata(
          id: a.id,
          projectId: annotationProjectMap[a.id] ?? '',
          type: a.type.name,
          data: a.toJson(),
          createdAt: DateTime.now(),
        )).where((a) => a.projectId.isNotEmpty).toList();
        await _firestoreService.saveAnnotations(annotationMetadata);
      }

      final taskMetadataList = await _loadLocalTasks();
      final taskFolders = await _loadLocalTaskFolders();
      if (taskMetadataList.isNotEmpty) {
        await _firestoreService.saveTasks(taskMetadataList);
      }

      final snapshotAnnotations =
          await _loadAllAnnotationMetadata(projectMetadata);

      final metadata = BackupMetadata(
        userId: _userId!,
        timestamp: DateTime.now(),
        version: '1.0',
        projectCount: projectMetadata.length,
        taskCount: taskMetadataList.length,
        photoCount: changedProjectIds.length,
        annotationCount: snapshotAnnotations.length,
        totalSizeBytes: 0,
        type: BackupType.delta,
      );
      await _firestoreService.saveBackupMetadata(
        metadata,
        taskFolders: taskFolders,
      );

      await _persistJsonSnapshot(
        projects: projectMetadata,
        tasks: taskMetadataList,
        taskFolders: taskFolders,
        annotations: snapshotAnnotations,
        metadata: metadata,
      );

      await _deltaSyncManager.updateLastSyncTime(DateTime.now());
      await _deltaSyncManager.clearChanges();

      // Re-queue visual projects whose photo could not be uploaded so their
      // content is retried on the next scheduled/exit backup (not just the name).
      if (unresolvedProjectIds.isNotEmpty) {
        BackupLogger.warning(
          'Delta: ${unresolvedProjectIds.length} project(s) had no uploaded photo; re-marking for retry',
          report: false,
        );
        for (final id in unresolvedProjectIds) {
          await _deltaSyncManager.markChanged(
            dataType: DataType.project,
            itemId: id,
          );
        }
      }

      onProgress(ProgressInfo(operation: 'delta', current: 6, total: 6, currentItem: 'Complete'));

      final duration = DateTime.now().difference(startTime);
      BackupLogger.info('Delta backup done in ${duration.inSeconds}s — ${changedProjectIds.length} project(s) updated');
      return BackupResult.success(metadata, duration);
    } catch (e, stackTrace) {
      final duration = DateTime.now().difference(startTime);
      BackupLogger.error('Delta backup failed', e, stackTrace);
      return BackupResult.failure(e.toString(), duration);
    }
  }

  /// Get last backup info
  Future<BackupMetadata?> getLastBackupInfo() async {
    try {
      final data = await _firestoreService.fetchAllMetadata();
      return data.metadata;
    } catch (e) {
      return null;
    }
  }

  /// Delete all cloud data
  Future<void> deleteCloudData() async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Deleting all cloud data for user: $_userId');
    try {
      // Delete Firestore data
      BackupLogger.info('Deleting Firestore data');
      await _firestoreService.deleteAllData();

      // Delete Storage photos
      BackupLogger.info('Deleting Storage photos');
      await _storageService.deleteAllPhotos(_userId!);
      
      BackupLogger.info('Cloud data deleted successfully');
    } catch (e, stackTrace) {
      BackupLogger.error('Failed to delete cloud data', e, stackTrace);
      rethrow;
    }
  }

  Future<List<TaskMetadata>> _loadLocalTasks() async {
    if (_userId == null) return [];

    final prefs = await SharedPreferences.getInstance();
    var tasksKey = 'tasks_storage_$_userId';
    var tasksJson = prefs.getString(tasksKey);

    // Migrate legacy guest-key tasks into Firebase UID key.
    if (tasksJson == null) {
      final guestJson = prefs.getString('tasks_storage_guest');
      if (guestJson != null) {
        await prefs.setString(tasksKey, guestJson);
        tasksJson = guestJson;
      }
    }

    final taskMetadataList = <TaskMetadata>[];
    if (tasksJson == null) return taskMetadataList;

    try {
      final List<dynamic> decoded = json.decode(tasksJson);
      for (final taskJson in decoded) {
        try {
          final taskMap = Map<String, dynamic>.from(taskJson as Map);
          taskMetadataList.add(
            TaskMetadata(
              id: (taskMap['id'] as String?) ?? '',
              userId: _userId!,
              title: (taskMap['title'] as String?) ?? '',
              description: taskMap['description'] as String?,
              type: (taskMap['type'] as String?) ?? 'todo',
              isCompleted: taskMap['isCompleted'] as bool? ?? false,
              priority: taskMap['priority'] as String? ?? 'medium',
              colorValue: (taskMap['color'] as num?)?.toInt() ??
                  (taskMap['colorValue'] as num?)?.toInt() ??
                  0xFF2196F3,
              folder: taskMap['folder'] as String?,
              fontSize: (taskMap['fontSize'] as num?)?.toDouble() ?? 16.0,
              fontWeight: (taskMap['fontWeight'] as num?)?.toInt() ?? 3,
              createdAt: DateTime.tryParse(taskMap['createdAt'] as String? ?? '') ??
                  DateTime.now(),
              dueDate: taskMap['dueDate'] != null
                  ? DateTime.tryParse(taskMap['dueDate'] as String)
                  : null,
              tags: (taskMap['tags'] as List<dynamic>?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  const [],
            ),
          );
        } catch (_) {}
      }
    } catch (e, st) {
      BackupLogger.error('Failed to load local tasks', e, st, false);
    }
    return taskMetadataList;
  }

  Future<List<String>> _loadLocalTaskFolders() async {
    if (_userId == null) return [];

    final prefs = await SharedPreferences.getInstance();
    var foldersKey = 'folders_storage_$_userId';
    var foldersJson = prefs.getString(foldersKey);

    if (foldersJson == null) {
      final guestJson = prefs.getString('folders_storage_guest');
      if (guestJson != null) {
        await prefs.setString(foldersKey, guestJson);
        foldersJson = guestJson;
      }
    }

    if (foldersJson == null) return [];
    return (json.decode(foldersJson) as List<dynamic>).cast<String>();
  }

  Future<List<AnnotationMetadata>> _loadAllAnnotationMetadata(
    List<ProjectMetadata> projects,
  ) async {
    final allAnnotations = <Annotation>[];
    final annotationProjectMap = <String, String>{};

    for (final project in projects) {
      if (project.folderItemType == FolderItemType.folder) continue;
      final projectData = await _localStorage.loadProject(project.id);
      if (projectData == null) continue;
      for (final annotation in projectData.annotations) {
        allAnnotations.add(annotation);
        annotationProjectMap[annotation.id] = project.id;
      }
    }

    return allAnnotations
        .map((a) => AnnotationMetadata(
              id: a.id,
              projectId: annotationProjectMap[a.id] ?? '',
              type: a.type.name,
              data: a.toJson(),
              createdAt: DateTime.now(),
            ))
        .where((a) => a.projectId.isNotEmpty)
        .toList();
  }

  Future<void> _persistJsonSnapshot({
    required List<ProjectMetadata> projects,
    required List<TaskMetadata> tasks,
    List<String> taskFolders = const [],
    required List<AnnotationMetadata> annotations,
    required BackupMetadata metadata,
  }) async {
    try {
      BackupLogger.info('Creating JSON backup snapshot (${metadata.type.name})');
      final cloudData = CloudBackupData(
        projects: projects,
        tasks: tasks,
        taskFolders: taskFolders,
        annotations: annotations,
        metadata: metadata,
      );
      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      final jsonString = jsonEncode(cloudData.toJson());
      final snapshotOk = await _storageService.createJsonSnapshot(jsonString, timestamp);
      if (!snapshotOk) {
        BackupLogger.warning(
          'JSON snapshot skipped — Storage upload failed (Firestore backup is still valid)',
          report: false,
        );
      }

      if (snapshotOk) {
        try {
          final snapshots = await _storageService.listJsonSnapshots();
          if (snapshots.length > 5) {
            BackupLogger.info(
              'Cleaning up old snapshots. Keeping 5 out of ${snapshots.length}',
            );
            for (int i = 5; i < snapshots.length; i++) {
              await _storageService.deleteSnapshot(snapshots[i]);
            }
          }
        } catch (e, st) {
          BackupLogger.warning('Snapshot cleanup failed: $e', report: false);
          BackupLogger.error('Snapshot cleanup detail', e, st, false);
        }
      }
    } catch (e, st) {
      BackupLogger.error('Failed to create JSON snapshot', e, st, false);
    }
  }
}
