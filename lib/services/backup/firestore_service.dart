import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/models/backup/project_metadata.dart';
import 'package:sunshine_life_hub/models/backup/task_metadata.dart';
import 'package:sunshine_life_hub/models/backup/annotation_metadata.dart';
import 'package:sunshine_life_hub/models/backup/user_preferences.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/services/backup/retry_handler.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';

class CloudBackupData {
  final List<ProjectMetadata> projects;
  final List<TaskMetadata> tasks;
  final List<String> taskFolders;
  final DateTime? taskFoldersUpdatedAt;
  final List<AnnotationMetadata> annotations;
  final UserPreferences? preferences;
  final BackupMetadata? metadata;

  const CloudBackupData({
    required this.projects,
    required this.tasks,
    this.taskFolders = const [],
    this.taskFoldersUpdatedAt,
    required this.annotations,
    this.preferences,
    this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'projects': projects.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'taskFolders': taskFolders,
        if (taskFoldersUpdatedAt != null)
          'taskFoldersUpdatedAt': taskFoldersUpdatedAt!.toIso8601String(),
        'annotations': annotations.map((e) => e.toJson()).toList(),
        if (preferences != null) 'preferences': preferences!.toJson(),
        if (metadata != null) 'metadata': metadata!.toJson(),
      };

  factory CloudBackupData.fromJson(Map<String, dynamic> json) => CloudBackupData(
        projects: (json['projects'] as List<dynamic>?)
                ?.map((e) => ProjectMetadata.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        tasks: (json['tasks'] as List<dynamic>?)
                ?.map((e) => TaskMetadata.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        taskFolders: (json['taskFolders'] as List<dynamic>?)?.cast<String>() ?? [],
        taskFoldersUpdatedAt: json['taskFoldersUpdatedAt'] is String
            ? DateTime.tryParse(json['taskFoldersUpdatedAt'] as String)
            : null,
        annotations: (json['annotations'] as List<dynamic>?)
                ?.map((e) => AnnotationMetadata.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        preferences: json['preferences'] != null
            ? UserPreferences.fromJson(json['preferences'] as Map<String, dynamic>)
            : null,
        metadata: json['metadata'] != null
            ? BackupMetadata.fromJson(json['metadata'] as Map<String, dynamic>)
            : null,
      );
}

class FirestoreService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final RetryHandler _retryHandler;

  FirestoreService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RetryHandler? retryHandler,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _retryHandler = retryHandler ?? RetryHandler();

  String? get _userId => _auth.currentUser?.uid;

  /// Save projects metadata
  Future<void> saveProjects(List<ProjectMetadata> projects) async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Saving ${projects.length} projects to Firestore');
    return await _retryHandler.execute(
      operation: () async {
        final batch = _firestore.batch();
        final collectionRef = _firestore.collection('user_backups').doc(_userId).collection('projects');

        for (final project in projects) {
          final docRef = collectionRef.doc(project.id);
          batch.set(docRef, project.toJson());
        }

        await batch.commit();
        BackupLogger.info('Projects saved successfully');
      },
      operationName: 'saveProjects',
    );
  }

  /// Save tasks metadata
  Future<void> saveTasks(List<TaskMetadata> tasks) async {
    if (_userId == null) throw Exception('User not authenticated');

    return await _retryHandler.execute(
      operation: () async {
        // Split into batches of 500 (Firestore limit)
        const batchSize = 500;
        final batches = <List<TaskMetadata>>[];

        for (var i = 0; i < tasks.length; i += batchSize) {
          batches.add(tasks.sublist(i, i + batchSize > tasks.length ? tasks.length : i + batchSize));
        }

        for (final taskBatch in batches) {
          final batch = _firestore.batch();
          final collectionRef = _firestore.collection('user_backups').doc(_userId).collection('tasks');

          for (final task in taskBatch) {
            final docRef = collectionRef.doc(task.id);
            batch.set(docRef, task.toJson());
          }

          await batch.commit();
        }
      },
      operationName: 'saveTasks',
    );
  }

  /// Save annotations metadata
  Future<void> saveAnnotations(List<AnnotationMetadata> annotations) async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Saving ${annotations.length} annotations to Firestore');
    return await _retryHandler.execute(
      operation: () async {
        // Group by project
        final annotationsByProject = <String, List<AnnotationMetadata>>{};
        for (final annotation in annotations) {
          annotationsByProject.putIfAbsent(annotation.projectId, () => []).add(annotation);
        }

        // Save each project's annotations
        for (final entry in annotationsByProject.entries) {
          final projectId = entry.key;
          final projectAnnotations = entry.value;

          final batch = _firestore.batch();
          final collectionRef = _firestore
              .collection('user_backups')
              .doc(_userId)
              .collection('projects')
              .doc(projectId)
              .collection('annotations');

          for (final annotation in projectAnnotations) {
            final docRef = collectionRef.doc(annotation.id);
            batch.set(docRef, annotation.toJson());
          }

          await batch.commit();
        }
        BackupLogger.info('Annotations saved successfully');
      },
      operationName: 'saveAnnotations',
    );
  }

  /// Save user preferences
  Future<void> saveUserPreferences(UserPreferences preferences) async {
    if (_userId == null) throw Exception('User not authenticated');

    return await _retryHandler.execute(
      operation: () async {
        await _firestore.collection('user_backups').doc(_userId).collection('preferences').doc('current').set(
              preferences.toJson(),
            );
      },
      operationName: 'saveUserPreferences',
    );
  }

  /// Save backup metadata
  Future<void> saveBackupMetadata(
    BackupMetadata metadata, {
    List<String>? taskFolders,
    DateTime? taskFoldersUpdatedAt,
  }) async {
    if (_userId == null) throw Exception('User not authenticated');

    return await _retryHandler.execute(
      operation: () async {
        final payload = <String, dynamic>{...metadata.toJson()};
        if (taskFolders != null) {
          payload['taskFolders'] = taskFolders;
          if (taskFoldersUpdatedAt != null) {
            payload['taskFoldersUpdatedAt'] =
                taskFoldersUpdatedAt.toIso8601String();
          }
        }
        await _firestore.collection('user_backups').doc(_userId).set(
              payload,
              SetOptions(merge: true),
            );
      },
      operationName: 'saveBackupMetadata',
    );
  }

  /// Fetch all metadata from cloud
  Future<CloudBackupData> fetchAllMetadata() async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Fetching all metadata from Firestore');
    return await _retryHandler.execute(
      operation: () async {
        // Fetch backup metadata
        final backupDoc = await _firestore.collection('user_backups').doc(_userId).get();
        BackupMetadata? backupMetadata;
        List<String> taskFolders = [];
        DateTime? taskFoldersUpdatedAt;
        if (backupDoc.exists) {
          final raw = Map<String, dynamic>.from(backupDoc.data()!);
          taskFolders =
              (raw.remove('taskFolders') as List<dynamic>?)?.cast<String>() ??
                  [];
          final folderUpdatedRaw = raw.remove('taskFoldersUpdatedAt');
          if (folderUpdatedRaw is String) {
            taskFoldersUpdatedAt = DateTime.tryParse(folderUpdatedRaw);
          }
          backupMetadata = BackupMetadata.fromJson(raw);
        }

        // Fetch projects
        final projectsSnapshot = await _firestore.collection('user_backups').doc(_userId).collection('projects').get();
        final projects = projectsSnapshot.docs.map((doc) => ProjectMetadata.fromJson(doc.data())).toList();
        BackupLogger.info('Fetched ${projects.length} projects');

        // Fetch tasks (skip corrupt docs instead of failing entire restore)
        final tasksSnapshot = await _firestore
            .collection('user_backups')
            .doc(_userId)
            .collection('tasks')
            .get();
        final tasks = <TaskMetadata>[];
        var skippedTasks = 0;
        for (final doc in tasksSnapshot.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            data.putIfAbsent('id', () => doc.id);
            tasks.add(TaskMetadata.fromJson(data));
          } catch (e, st) {
            skippedTasks++;
            BackupLogger.error(
              'Skipping corrupt task doc ${doc.id}',
              e,
              st,
              false,
            );
          }
        }
        BackupLogger.info(
          'Fetched ${tasks.length} tasks'
          '${skippedTasks > 0 ? ' ($skippedTasks skipped)' : ''}',
        );

        // Fetch annotations for all projects
        final annotations = <AnnotationMetadata>[];
        for (final project in projects) {
          final annotationsSnapshot = await _firestore
              .collection('user_backups')
              .doc(_userId)
              .collection('projects')
              .doc(project.id)
              .collection('annotations')
              .get();

          annotations.addAll(annotationsSnapshot.docs.map((doc) => AnnotationMetadata.fromJson(doc.data())));
        }
        BackupLogger.info('Fetched ${annotations.length} annotations');

        // Fetch preferences
        final prefsDoc =
            await _firestore.collection('user_backups').doc(_userId).collection('preferences').doc('current').get();
        final preferences = prefsDoc.exists ? UserPreferences.fromJson(prefsDoc.data()!) : null;

        BackupLogger.info('Metadata fetch completed successfully');
        return CloudBackupData(
          projects: projects,
          tasks: tasks,
          taskFolders: taskFolders,
          taskFoldersUpdatedAt: taskFoldersUpdatedAt,
          annotations: annotations,
          preferences: preferences,
          metadata: backupMetadata,
        );
      },
      operationName: 'fetchAllMetadata',
    );
  }

  /// Delete a single project and its annotations from cloud
  Future<void> deleteProject(String projectId) async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Deleting project $projectId from Firestore');
    return await _retryHandler.execute(
      operation: () async {
        final projectRef = _firestore
            .collection('user_backups')
            .doc(_userId)
            .collection('projects')
            .doc(projectId);

        // Delete annotations subcollection first
        final annotationsSnapshot =
            await projectRef.collection('annotations').get();
        final batch = _firestore.batch();
        for (final doc in annotationsSnapshot.docs) {
          batch.delete(doc.reference);
        }
        batch.delete(projectRef);
        await batch.commit();
        BackupLogger.info('Project $projectId deleted from Firestore');
      },
      operationName: 'deleteProject',
    );
  }

  /// Delete all user data from cloud
  Future<void> deleteAllData() async {
    if (_userId == null) throw Exception('User not authenticated');

    BackupLogger.info('Deleting all Firestore data for user: $_userId');
    return await _retryHandler.execute(
      operation: () async {
        final batch = _firestore.batch();

        // Delete projects and their annotations
        final projectsSnapshot = await _firestore.collection('user_backups').doc(_userId).collection('projects').get();
        for (final projectDoc in projectsSnapshot.docs) {
          // Delete annotations subcollection
          final annotationsSnapshot = await projectDoc.reference.collection('annotations').get();
          for (final annotationDoc in annotationsSnapshot.docs) {
            batch.delete(annotationDoc.reference);
          }
          batch.delete(projectDoc.reference);
        }

        // Delete tasks
        final tasksSnapshot = await _firestore.collection('user_backups').doc(_userId).collection('tasks').get();
        for (final taskDoc in tasksSnapshot.docs) {
          batch.delete(taskDoc.reference);
        }

        // Delete preferences
        final prefsDoc =
            await _firestore.collection('user_backups').doc(_userId).collection('preferences').doc('current').get();
        if (prefsDoc.exists) {
          batch.delete(prefsDoc.reference);
        }

        // Delete main backup document
        batch.delete(_firestore.collection('user_backups').doc(_userId!));

        await batch.commit();
        BackupLogger.info('Firestore data deleted successfully');
      },
      operationName: 'deleteAllData',
    );
  }
}
