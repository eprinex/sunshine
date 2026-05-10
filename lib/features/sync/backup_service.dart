import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Unified Backup Service
///
/// Handles backup operations for:
/// - Images (Firebase Storage)
/// - Projects & Annotations (Firestore)
/// - Tasks & Notes (Firestore)
/// - Measurements (Firestore)
/// - Drawings & Sketches (Firebase Storage)
/// - Documents & Files (Firebase Storage)
/// - App Settings & Preferences (Firestore)
/// - User Profile Information (Firestore)
/// - Theme & Appearance Settings (Firestore)
///
/// Supports both Android and iOS
class BackupService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get current user ID
  String? get _userId => _auth.currentUser?.uid;

  /// Check if user is authenticated
  bool get isAuthenticated => _auth.currentUser != null;

  // ========================
  // COMPREHENSIVE BACKUP OPERATIONS
  // ========================

  /// Upload any file to Firebase Storage
  Future<String?> uploadFile(String localPath, String fileName, String category) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final file = File(localPath);
      if (!await file.exists()) {
        throw BackupException('File not found: $localPath');
      }

      final ref = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child(category)
          .child(fileName);

      final uploadTask = await ref.putFile(file);
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      throw BackupException('Failed to upload file: $e');
    }
  }

  /// Download any file from Firebase Storage
  Future<Uint8List?> downloadFile(String fileName, String category) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final ref = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child(category)
          .child(fileName);

      return await ref.getData();
    } catch (e) {
      return null;
    }
  }

  /// Backup user profile information
  Future<void> backupUserProfile(Map<String, dynamic> profileData) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('profile')
          .doc('user_info')
          .set({
            ...profileData,
            'updatedAt': FieldValue.serverTimestamp(),
            'syncedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (e) {
      throw BackupException('Failed to backup user profile: $e');
    }
  }

  /// Restore user profile information
  Future<Map<String, dynamic>?> restoreUserProfile() async {
    if (!isAuthenticated || _userId == null) return null;

    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('profile')
          .doc('user_info')
          .get();

      return doc.data();
    } catch (e) {
      return null;
    }
  }

  /// Backup app settings and preferences
  Future<void> backupAppSettings(Map<String, dynamic> settingsData) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('settings')
          .doc('app_preferences')
          .set({
            ...settingsData,
            'updatedAt': FieldValue.serverTimestamp(),
            'syncedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (e) {
      throw BackupException('Failed to backup app settings: $e');
    }
  }

  /// Restore app settings and preferences
  Future<Map<String, dynamic>?> restoreAppSettings() async {
    if (!isAuthenticated || _userId == null) return null;

    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('settings')
          .doc('app_preferences')
          .get();

      return doc.data();
    } catch (e) {
      return null;
    }
  }

  /// Backup measurements data
  Future<void> backupMeasurements(List<Map<String, dynamic>> measurements) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final batch = _firestore.batch();

      for (final measurement in measurements) {
        final measurementId = measurement['id'] as String;
        final ref = _firestore
            .collection('users')
            .doc(_userId!)
            .collection('measurements')
            .doc(measurementId);

        batch.set(ref, {
          ...measurement,
          'syncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw BackupException('Failed to backup measurements: $e');
    }
  }

  /// Restore measurements data
  Future<List<Map<String, dynamic>>> restoreMeasurements() async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('measurements')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      return [];
    }
  }

  /// Get list of all backed up files in a category
  Future<List<String>> listBackedUpFiles(String category) async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final ref = _storage.ref().child('users').child(_userId!).child(category);
      final result = await ref.listAll();
      return result.items.map((item) => item.name).toList();
    } catch (e) {
      return [];
    }
  }

  // ========================
  // IMAGE BACKUP OPERATIONS (Legacy Support)
  // ========================/ Upload image to Firebase Storage
  Future<String?> uploadImage(String localPath, String imageId) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final file = File(localPath);
      if (!await file.exists()) {
        throw BackupException('Image file not found: $localPath');
      }

      final ref = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child('images')
          .child('$imageId.jpg');

      final uploadTask = await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      throw BackupException('Failed to upload image: $e');
    }
  }

  /// Download image from Firebase Storage
  Future<Uint8List?> downloadImage(String imageId) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final ref = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child('images')
          .child('$imageId.jpg');

      return await ref.getData();
    } catch (e) {
      // Image might not exist
      return null;
    }
  }

  /// Delete image from Firebase Storage
  Future<void> deleteImage(String imageId) async {
    if (!isAuthenticated || _userId == null) return;

    try {
      final ref = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child('images')
          .child('$imageId.jpg');

      await ref.delete();
    } catch (e) {
      // Ignore if file doesn't exist
    }
  }

  /// Get list of all backed up images
  Future<List<String>> listBackedUpImages() async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final ref = _storage.ref().child('users').child(_userId!).child('images');

      final result = await ref.listAll();
      return result.items
          .map((item) => item.name.replaceAll('.jpg', ''))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ========================
  // PROJECT BACKUP
  // ========================

  /// Backup project data to Firestore
  Future<void> backupProject(Map<String, dynamic> projectData) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final projectId = projectData['id'] as String;

      await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('projects')
          .doc(projectId)
          .set({
            ...projectData,
            'updatedAt': FieldValue.serverTimestamp(),
            'syncedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (e) {
      throw BackupException('Failed to backup project: $e');
    }
  }

  /// Restore project from Firestore
  Future<Map<String, dynamic>?> restoreProject(String projectId) async {
    if (!isAuthenticated || _userId == null) return null;

    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('projects')
          .doc(projectId)
          .get();

      return doc.data();
    } catch (e) {
      return null;
    }
  }

  /// Get all projects from Firestore
  Future<List<Map<String, dynamic>>> getAllProjects() async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('projects')
          .orderBy('updatedAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      return [];
    }
  }

  // ========================
  // ANNOTATION/MEASUREMENT BACKUP
  // ========================

  /// Backup annotations for a project
  Future<void> backupAnnotations(
    String projectId,
    List<Map<String, dynamic>> annotations,
  ) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final batch = _firestore.batch();

      for (final annotation in annotations) {
        final annotationId = annotation['id'] as String;
        final ref = _firestore
            .collection('users')
            .doc(_userId!)
            .collection('projects')
            .doc(projectId)
            .collection('annotations')
            .doc(annotationId);

        batch.set(ref, {
          ...annotation,
          'syncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw BackupException('Failed to backup annotations: $e');
    }
  }

  /// Restore annotations for a project
  Future<List<Map<String, dynamic>>> restoreAnnotations(
    String projectId,
  ) async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('projects')
          .doc(projectId)
          .collection('annotations')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      return [];
    }
  }

  // ========================
  // TASK & NOTE BACKUP
  // ========================

  /// Backup all tasks
  Future<void> backupTasks(List<Map<String, dynamic>> tasks) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    try {
      final batch = _firestore.batch();

      for (final task in tasks) {
        final taskId = task['id'] as String;
        final ref = _firestore
            .collection('users')
            .doc(_userId!)
            .collection('tasks')
            .doc(taskId);

        batch.set(ref, {
          ...task,
          'syncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw BackupException('Failed to backup tasks: $e');
    }
  }

  /// Restore all tasks
  Future<List<Map<String, dynamic>>> restoreTasks() async {
    if (!isAuthenticated || _userId == null) return [];

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('tasks')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      return [];
    }
  }

  // ========================
  // FULL BACKUP & RESTORE
  // ========================

  /// Download all user data from cloud (COMPREHENSIVE)
  Future<RestoreResult> downloadAllUserData({
    void Function(double progress, String message)? onProgress,
    int maxRetries = 3,
  }) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    int totalSteps = 7; // projects, tasks, images, profile, settings, measurements, documents
    int currentStep = 0;
    List<String> errors = [];
    
    try {
      // Step 1: Download projects
      onProgress?.call(currentStep / totalSteps, 'Projeler indiriliyor...');
      final projects = await _retryOperation(
        () => getAllProjects(),
        maxRetries,
        'projects',
      );
      currentStep++;

      // Step 2: Download tasks
      onProgress?.call(currentStep / totalSteps, 'Görevler indiriliyor...');
      final tasks = await _retryOperation(
        () => restoreTasks(),
        maxRetries,
        'tasks',
      );
      currentStep++;

      // Step 3: Get image list
      onProgress?.call(currentStep / totalSteps, 'Resimler indiriliyor...');
      final imageIds = await _retryOperation(
        () => listBackedUpImages(),
        maxRetries,
        'image list',
      );
      currentStep++;

      // Step 4: Download user profile
      onProgress?.call(currentStep / totalSteps, 'Profil bilgileri indiriliyor...');
      final userProfile = await _retryOperation(
        () => restoreUserProfile(),
        maxRetries,
        'user profile',
      );
      currentStep++;

      // Step 5: Download app settings
      onProgress?.call(currentStep / totalSteps, 'Uygulama ayarları indiriliyor...');
      final appSettings = await _retryOperation(
        () => restoreAppSettings(),
        maxRetries,
        'app settings',
      );
      currentStep++;

      // Step 6: Download measurements
      onProgress?.call(currentStep / totalSteps, 'Ölçümler indiriliyor...');
      final measurements = await _retryOperation(
        () => restoreMeasurements(),
        maxRetries,
        'measurements',
      );
      currentStep++;

      // Step 7: Get document files list
      onProgress?.call(currentStep / totalSteps, 'Belgeler indiriliyor...');
      final documentIds = await _retryOperation(
        () => listBackedUpFiles('documents'),
        maxRetries,
        'documents list',
      );
      currentStep++;

      onProgress?.call(1.0, 'İndirme tamamlandı');

      return RestoreResult(
        success: true,
        projects: projects,
        tasks: tasks,
        imageIds: imageIds,
        errors: errors,
        timestamp: DateTime.now(),
        userProfile: userProfile,
        appSettings: appSettings,
        measurements: measurements,
        documentIds: documentIds,
      );
    } catch (e) {
      errors.add('Download failed: $e');
      return RestoreResult(
        success: false,
        projects: [],
        tasks: [],
        imageIds: [],
        errors: errors,
        timestamp: DateTime.now(),
      );
    }
  }

  /// Restore projects with progress callback
  Future<RestoreResult> restoreProjects(
    List<Map<String, dynamic>> projectsData, {
    void Function(double progress, String message)? onProgress,
    int maxRetries = 3,
  }) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    int totalProjects = projectsData.length;
    int processedProjects = 0;
    int successCount = 0;
    List<String> errors = [];

    for (final projectData in projectsData) {
      try {
        final projectId = projectData['id'] as String;
        
        // Restore project annotations
        onProgress?.call(
          processedProjects / totalProjects,
          'Proje ${projectData['name']} geri yükleniyor...',
        );

        await _retryOperation(
          () => restoreAnnotations(projectId),
          maxRetries,
          'annotations for project $projectId',
        );

        // Here you would typically save to local storage
        // This depends on your local storage implementation
        
        successCount++;
      } catch (e) {
        errors.add('Project ${projectData['id']}: $e');
      }
      
      processedProjects++;
    }

    onProgress?.call(1.0, 'Projeler geri yüklendi');

    return RestoreResult(
      success: errors.isEmpty,
      projects: projectsData,
      tasks: [],
      imageIds: [],
      errors: errors,
      timestamp: DateTime.now(),
      successCount: successCount,
    );
  }

  /// Restore tasks with progress callback
  Future<RestoreResult> restoreTasksWithProgress({
    void Function(double progress, String message)? onProgress,
    int maxRetries = 3,
  }) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    List<String> errors = [];

    try {
      onProgress?.call(0.5, 'Görevler geri yükleniyor...');
      
      final tasks = await _retryOperation(
        () => restoreTasks(),
        maxRetries,
        'tasks',
      );

      onProgress?.call(1.0, 'Görevler geri yüklendi');

      return RestoreResult(
        success: true,
        projects: [],
        tasks: tasks,
        imageIds: [],
        errors: errors,
        timestamp: DateTime.now(),
      );
    } catch (e) {
      errors.add('Tasks restore failed: $e');
      return RestoreResult(
        success: false,
        projects: [],
        tasks: [],
        imageIds: [],
        errors: errors,
        timestamp: DateTime.now(),
      );
    }
  }

  /// Retry operation with exponential backoff
  Future<T> _retryOperation<T>(
    Future<T> Function() operation,
    int maxRetries,
    String operationName,
  ) async {
    int attempt = 0;
    Duration delay = const Duration(seconds: 1);

    while (attempt < maxRetries) {
      try {
        return await operation();
      } catch (e) {
        attempt++;
        if (attempt >= maxRetries) {
          throw BackupException('$operationName failed after $maxRetries attempts: $e');
        }
        
        // Exponential backoff
        await Future.delayed(delay);
        delay = Duration(seconds: delay.inSeconds * 2);
      }
    }
    
    throw BackupException('$operationName failed after $maxRetries attempts');
  }

  /// Perform comprehensive full backup
  Future<BackupResult> fullBackup({
    List<Map<String, dynamic>>? projects,
    List<Map<String, dynamic>>? tasks,
    List<String>? imagePaths,
    Map<String, dynamic>? userProfile,
    Map<String, dynamic>? appSettings,
    List<Map<String, dynamic>>? measurements,
    List<String>? documentPaths,
    List<String>? drawingPaths,
    void Function(double progress, String message)? onProgress,
  }) async {
    if (!isAuthenticated || _userId == null) {
      throw BackupException('User not authenticated');
    }

    int totalItems =
        (projects?.length ?? 0) +
        (tasks?.length ?? 0) +
        (imagePaths?.length ?? 0) +
        (userProfile != null ? 1 : 0) +
        (appSettings != null ? 1 : 0) +
        (measurements?.length ?? 0) +
        (documentPaths?.length ?? 0) +
        (drawingPaths?.length ?? 0);
    
    int processedItems = 0;
    int successCount = 0;
    int failCount = 0;
    List<String> errors = [];

    // Backup projects
    if (projects != null) {
      for (final project in projects) {
        try {
          await backupProject(project);
          successCount++;
        } catch (e) {
          failCount++;
          errors.add('Project ${project['id']}: $e');
        }
        processedItems++;
        onProgress?.call(
          processedItems / totalItems,
          'Projeler yedekleniyor...',
        );
      }
    }

    // Backup tasks
    if (tasks != null && tasks.isNotEmpty) {
      try {
        await backupTasks(tasks);
        successCount += tasks.length;
      } catch (e) {
        failCount += tasks.length;
        errors.add('Tasks: $e');
      }
      processedItems += tasks.length;
      onProgress?.call(processedItems / totalItems, 'Görevler yedekleniyor...');
    }

    // Backup images
    if (imagePaths != null) {
      for (final path in imagePaths) {
        try {
          final imageId = path
              .split('/')
              .last
              .replaceAll('.jpg', '')
              .replaceAll('.png', '');
          await uploadImage(path, imageId);
          successCount++;
        } catch (e) {
          failCount++;
          errors.add('Image $path: $e');
        }
        processedItems++;
        onProgress?.call(
          processedItems / totalItems,
          'Resimler yedekleniyor...',
        );
      }
    }

    // Backup user profile
    if (userProfile != null) {
      try {
        await backupUserProfile(userProfile);
        successCount++;
      } catch (e) {
        failCount++;
        errors.add('User profile: $e');
      }
      processedItems++;
      onProgress?.call(processedItems / totalItems, 'Profil bilgileri yedekleniyor...');
    }

    // Backup app settings
    if (appSettings != null) {
      try {
        await backupAppSettings(appSettings);
        successCount++;
      } catch (e) {
        failCount++;
        errors.add('App settings: $e');
      }
      processedItems++;
      onProgress?.call(processedItems / totalItems, 'Uygulama ayarları yedekleniyor...');
    }

    // Backup measurements
    if (measurements != null && measurements.isNotEmpty) {
      try {
        await backupMeasurements(measurements);
        successCount += measurements.length;
      } catch (e) {
        failCount += measurements.length;
        errors.add('Measurements: $e');
      }
      processedItems += measurements.length;
      onProgress?.call(processedItems / totalItems, 'Ölçümler yedekleniyor...');
    }

    // Backup documents
    if (documentPaths != null) {
      for (final path in documentPaths) {
        try {
          final fileName = path.split('/').last;
          await uploadFile(path, fileName, 'documents');
          successCount++;
        } catch (e) {
          failCount++;
          errors.add('Document $path: $e');
        }
        processedItems++;
        onProgress?.call(
          processedItems / totalItems,
          'Belgeler yedekleniyor...',
        );
      }
    }

    // Backup drawings
    if (drawingPaths != null) {
      for (final path in drawingPaths) {
        try {
          final fileName = path.split('/').last;
          await uploadFile(path, fileName, 'drawings');
          successCount++;
        } catch (e) {
          failCount++;
          errors.add('Drawing $path: $e');
        }
        processedItems++;
        onProgress?.call(
          processedItems / totalItems,
          'Çizimler yedekleniyor...',
        );
      }
    }

    // Update last backup time
    await _firestore.collection('users').doc(_userId!).set({
      'lastBackupAt': FieldValue.serverTimestamp(),
      'backupCount': FieldValue.increment(1),
    }, SetOptions(merge: true));

    return BackupResult(
      success: failCount == 0,
      totalItems: totalItems,
      successCount: successCount,
      failCount: failCount,
      errors: errors,
      timestamp: DateTime.now(),
    );
  }

  /// Get last backup info
  Future<DateTime?> getLastBackupTime() async {
    if (!isAuthenticated || _userId == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(_userId!).get();
      final data = doc.data();
      if (data != null && data['lastBackupAt'] != null) {
        return (data['lastBackupAt'] as Timestamp).toDate();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Delete all user data from cloud
  Future<void> deleteAllCloudData() async {
    if (!isAuthenticated || _userId == null) return;

    // Delete from Firestore
    final projectsSnapshot = await _firestore
        .collection('users')
        .doc(_userId!)
        .collection('projects')
        .get();

    final batch = _firestore.batch();
    for (final doc in projectsSnapshot.docs) {
      batch.delete(doc.reference);
    }

    final tasksSnapshot = await _firestore
        .collection('users')
        .doc(_userId!)
        .collection('tasks')
        .get();

    for (final doc in tasksSnapshot.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();

    // Delete from Storage
    try {
      final imagesRef = _storage
          .ref()
          .child('users')
          .child(_userId!)
          .child('images');

      final listResult = await imagesRef.listAll();
      for (final item in listResult.items) {
        await item.delete();
      }
    } catch (e) {
      // Ignore storage errors
    }
  }
}

/// Backup result model
class BackupResult {
  final bool success;
  final int totalItems;
  final int successCount;
  final int failCount;
  final List<String> errors;
  final DateTime timestamp;

  BackupResult({
    required this.success,
    required this.totalItems,
    required this.successCount,
    required this.failCount,
    required this.errors,
    required this.timestamp,
  });
}

/// Restore result model
class RestoreResult {
  final bool success;
  final List<Map<String, dynamic>> projects;
  final List<Map<String, dynamic>> tasks;
  final List<String> imageIds;
  final List<String> errors;
  final DateTime timestamp;
  final int? successCount;
  final Map<String, dynamic>? userProfile;
  final Map<String, dynamic>? appSettings;
  final List<Map<String, dynamic>>? measurements;
  final List<String>? documentIds;

  RestoreResult({
    required this.success,
    required this.projects,
    required this.tasks,
    required this.imageIds,
    required this.errors,
    required this.timestamp,
    this.successCount,
    this.userProfile,
    this.appSettings,
    this.measurements,
    this.documentIds,
  });
}

/// Backup exception
class BackupException implements Exception {
  final String message;

  BackupException(this.message);

  @override
  String toString() => 'BackupException: $message';
}
