import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart' hide Query;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/project_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';

/// Firebase veri yapılarını yöneten ana service
/// Realtime Database, Firestore ve Storage operasyonlarını koordine eder
class FirebaseDataService {
  static final FirebaseDataService _instance = FirebaseDataService._internal();
  factory FirebaseDataService() => _instance;
  FirebaseDataService._internal();

  // Firebase instances
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _realtimeDb = FirebaseDatabase.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Public accessors for controllers
  FirebaseFirestore get firestore => _firestore;
  FirebaseDatabase get realtimeDb => _realtimeDb;
  FirebaseStorage get storage => _storage;
  FirebaseAuth get auth => _auth;

  // Initialization status
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// Firebase veri yapılarını initialize eder
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Firestore settings
      await _initializeFirestore();
      
      // Realtime Database settings
      await _initializeRealtimeDatabase();
      
      // Storage settings
      await _initializeStorage();
      
      // Create initial collections if needed
      await _createInitialCollections();
      
      _isInitialized = true;
      print('Firebase Data Service initialized successfully');

    } catch (e) {
      print('Firebase Data Service initialization failed: $e');
      rethrow;
    }
  }

  /// Firestore'u initialize eder
  Future<void> _initializeFirestore() async {
    try {
      // Cache size settings - use settings property directly
      _firestore.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );

    } catch (e) {
      print('Firestore initialization warning: $e');
      // Continue even if persistence fails (web compatibility)
    }
  }

  /// Realtime Database'i initialize eder
  Future<void> _initializeRealtimeDatabase() async {
    try {
      // Persistence settings
      _realtimeDb.setPersistenceEnabled(true);
      _realtimeDb.setPersistenceCacheSizeBytes(
        CacheConfig.realtimeDbCache['cacheSizeBytes'] as int
      );

      // Keep synced paths for better performance
      final keepSyncedPaths = CacheConfig.realtimeDbCache['keepSynced'] as List<String>;
      for (final path in keepSyncedPaths) {
        _realtimeDb.ref(path).keepSynced(true);
      }

    } catch (e) {
      print('Realtime Database initialization warning: $e');
    }
  }

  /// Storage'ı initialize eder
  Future<void> _initializeStorage() async {
    try {
      // Storage settings are handled automatically by Firebase
      // Custom cache settings can be configured per request
      print('Firebase Storage initialized');
    } catch (e) {
      print('Storage initialization warning: $e');
    }
  }

  /// İlk koleksiyonları oluşturur
  Future<void> _createInitialCollections() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      // Create user document if not exists
      await _createUserDocumentIfNotExists(user);
      
      // Create initial template categories
      await _createInitialTemplateCategories();

    } catch (e) {
      print('Initial collections creation failed: $e');
    }
  }

  // ─── USER MANAGEMENT ────────────────────────────────────────────────────────

  /// Kullanıcı dokümanını oluşturur (yoksa)
  Future<void> _createUserDocumentIfNotExists(User user) async {
    try {
      final userDoc = _firestore.collection(FirestorePaths.users).doc(user.uid);
      final docSnapshot = await userDoc.get();
      
      if (!docSnapshot.exists) {
        final userData = FirestoreStructures.user(
          uid: user.uid,
          displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
          email: user.email ?? '',
          photoUrl: user.photoURL,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        
        await userDoc.set(userData);
        print('User document created for ${user.uid}');
      }
    } catch (e) {
      print('User document creation failed: $e');
    }
  }

  /// Kullanıcı profilini günceller
  Future<void> updateUserProfile(String userId, Map<String, dynamic> updates) async {
    try {
      final userDoc = _firestore.collection(FirestorePaths.users).doc(userId);
      
      final updateData = {
        ...updates,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      await userDoc.update(updateData);
    } catch (e) {
      print('User profile update failed: $e');
      rethrow;
    }
  }

  /// Kullanıcıları arar
  Future<List<UserModel>> searchUsers(String query, {int limit = 20}) async {
    try {
      // Firestore doesn't support full-text search natively
      // This is a simple implementation - consider using Algolia for production
      final usersQuery = await _firestore
          .collection(FirestorePaths.users)
          .where('displayName', isGreaterThanOrEqualTo: query)
          .where('displayName', isLessThan: query + '\uf8ff')
          .limit(limit)
          .get();

      return usersQuery.docs.map((doc) {
        return UserModel.fromFirestore(doc);
      }).toList();
    } catch (e) {
      print('User search failed: $e');
      return [];
    }
  }

  // ─── TEAM MANAGEMENT ────────────────────────────────────────────────────────

  /// Takım oluşturur
  Future<TeamModel> createTeam(TeamModel team) async {
    try {
      final teamDoc = _firestore.collection(FirestorePaths.teams).doc();
      
      final teamData = FirestoreStructures.team(
        id: teamDoc.id,
        name: team.name,
        department: team.department,
        teamCaptainId: team.teamCaptainId,
        adminIds: team.adminIds,
        memberIds: team.memberIds,
        description: team.description,
        settings: team.settings,
        metadata: team.metadata,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      await teamDoc.set(teamData);
      
      // Create team active members tracking in Realtime DB
      await _createTeamRealtimeStructure(teamDoc.id);
      
      return team.copyWith(id: teamDoc.id);
    } catch (e) {
      print('Team creation failed: $e');
      rethrow;
    }
  }

  /// Takım için Realtime DB yapısını oluşturur
  Future<void> _createTeamRealtimeStructure(String teamId) async {
    try {
      final teamRef = _realtimeDb.ref(RealtimeDbPaths.teamActiveMembers(teamId));
      
      // Initialize empty structure
      await teamRef.set({
        'initialized': ServerValue.timestamp,
      });
      
      // Remove initialization marker
      await teamRef.child('initialized').remove();
    } catch (e) {
      print('Team realtime structure creation failed: $e');
    }
  }

  /// Kullanıcının takımlarını getirir
  Future<List<TeamModel>> getUserTeams(String userId) async {
    try {
      // Get teams where user is captain, admin, or member
      final teamsQuery = await _firestore
          .collection(FirestorePaths.teams)
          .where(Filter.or(
            Filter('teamCaptainId', isEqualTo: userId),
            Filter('adminIds', arrayContains: userId),
            Filter('memberIds', arrayContains: userId),
          ))
          .orderBy('updatedAt', descending: true)
          .get();

      return teamsQuery.docs.map((doc) {
        final data = doc.data();
        return TeamModel.fromFirestoreMap(doc.id, data);
      }).toList();
    } catch (e) {
      print('Get user teams failed: $e');
      return [];
    }
  }

  // ─── PROJECT MANAGEMENT ─────────────────────────────────────────────────────

  /// Proje oluşturur
  Future<ProjectModel> createProject(ProjectModel project) async {
    try {
      final projectDoc = _firestore.collection(FirestorePaths.projects).doc();
      
      final projectData = FirestoreStructures.project(
        id: projectDoc.id,
        name: project.name,
        teamId: project.teamId,
        createdBy: project.createdBy,
        description: project.description,
        status: project.status.name,
        startDate: project.startDate,
        endDate: project.endDate,
        tags: project.tags,
        settings: project.settings,
        metadata: project.metadata,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      await projectDoc.set(projectData);
      
      // Create project realtime structure
      await _createProjectRealtimeStructure(projectDoc.id);
      
      return project.copyWith(id: projectDoc.id);
    } catch (e) {
      print('Project creation failed: $e');
      rethrow;
    }
  }

  /// Proje için Realtime DB yapısını oluşturur
  Future<void> _createProjectRealtimeStructure(String projectId) async {
    try {
      final projectRef = _realtimeDb.ref(RealtimeDbPaths.projectActiveUsers(projectId));
      
      // Initialize empty structure
      await projectRef.set({
        'initialized': ServerValue.timestamp,
      });
      
      // Remove initialization marker
      await projectRef.child('initialized').remove();
    } catch (e) {
      print('Project realtime structure creation failed: $e');
    }
  }

  /// Takım projelerini getirir
  Future<List<ProjectModel>> getTeamProjects(String teamId) async {
    try {
      final projectsQuery = await _firestore
          .collection(FirestorePaths.projects)
          .where('teamId', isEqualTo: teamId)
          .orderBy('updatedAt', descending: true)
          .get();

      return projectsQuery.docs.map((doc) {
        final data = doc.data();
        return ProjectModel.fromFirestoreMap(doc.id, data);
      }).toList();
    } catch (e) {
      print('Get team projects failed: $e');
      return [];
    }
  }

  // ─── DRAWING MANAGEMENT ─────────────────────────────────────────────────────

  /// Çizim oluşturur
  Future<DrawingModel> createDrawing(DrawingModel drawing) async {
    try {
      final drawingDoc = _firestore.collection(FirestorePaths.drawings).doc();
      
      final drawingData = FirestoreStructures.drawing(
        id: drawingDoc.id,
        name: drawing.name,
        projectId: drawing.projectId,
        createdBy: drawing.createdBy,
        description: drawing.description,
        type: drawing.type.name,
        isFrozen: drawing.isFrozen,
        frozenBy: drawing.frozenBy,
        frozenAt: drawing.frozenAt,
        canvasSettings: drawing.canvasSettings,
        viewSettings: drawing.viewSettings,
        layerIds: drawing.layerIds,
        metadata: drawing.metadata,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      await drawingDoc.set(drawingData);
      
      // Create drawing realtime structure
      await _createDrawingRealtimeStructure(drawingDoc.id);
      
      return drawing.copyWith(id: drawingDoc.id);
    } catch (e) {
      print('Drawing creation failed: $e');
      rethrow;
    }
  }

  /// Çizim için Realtime DB yapısını oluşturur
  Future<void> _createDrawingRealtimeStructure(String drawingId) async {
    try {
      final drawingRef = _realtimeDb.ref('drawings/$drawingId');
      
      // Initialize structure
      await drawingRef.set({
        'activeUsers': {},
        'liveChanges': {},
        'cursors': {},
        'initialized': ServerValue.timestamp,
      });
      
      // Remove initialization marker
      await drawingRef.child('initialized').remove();
    } catch (e) {
      print('Drawing realtime structure creation failed: $e');
    }
  }

  /// Proje çizimlerini getirir
  Future<List<DrawingModel>> getProjectDrawings(String projectId) async {
    try {
      final drawingsQuery = await _firestore
          .collection(FirestorePaths.drawings)
          .where('projectId', isEqualTo: projectId)
          .orderBy('updatedAt', descending: true)
          .get();

      return drawingsQuery.docs.map((doc) {
        final data = doc.data();
        return DrawingModel.fromFirestoreMap(doc.id, data);
      }).toList();
    } catch (e) {
      print('Get project drawings failed: $e');
      return [];
    }
  }

  // ─── TEMPLATE MANAGEMENT ────────────────────────────────────────────────────

  /// İlk template kategorilerini oluşturur
  Future<void> _createInitialTemplateCategories() async {
    try {
      final categoriesRef = _firestore.collection(FirestorePaths.templateCategories);
      
      final categories = [
        {'id': 'architecture', 'name': 'Mimari', 'description': 'Mimari çizim şablonları'},
        {'id': 'engineering', 'name': 'Mühendislik', 'description': 'Mühendislik çizim şablonları'},
        {'id': 'ui_ux', 'name': 'UI/UX', 'description': 'Kullanıcı arayüzü tasarım şablonları'},
        {'id': 'flowchart', 'name': 'Akış Diyagramı', 'description': 'İş akışı ve süreç şablonları'},
        {'id': 'wireframe', 'name': 'Wireframe', 'description': 'Sayfa yapısı şablonları'},
      ];
      
      for (final category in categories) {
        final doc = categoriesRef.doc(category['id'] as String);
        final exists = await doc.get();
        
        if (!exists.exists) {
          await doc.set({
            ...category,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      print('Template categories creation failed: $e');
    }
  }

  // ─── AUDIT LOGGING ──────────────────────────────────────────────────────────

  /// Audit log kaydı oluşturur
  Future<void> createAuditLog({
    required String action,
    required String userId,
    String? teamId,
    String? projectId,
    String? targetId,
    String? targetType,
    required Map<String, dynamic> details,
    String? ipAddress,
    String? userAgent,
  }) async {
    try {
      final auditDoc = _firestore.collection(FirestorePaths.auditLogs).doc();
      
      final auditData = FirestoreStructures.auditLog(
        id: auditDoc.id,
        action: action,
        userId: userId,
        teamId: teamId,
        projectId: projectId,
        targetId: targetId,
        targetType: targetType,
        details: details,
        ipAddress: ipAddress,
        userAgent: userAgent,
        timestamp: DateTime.now(),
      );
      
      await auditDoc.set(auditData);
    } catch (e) {
      print('Audit log creation failed: $e');
      // Don't rethrow - audit logging shouldn't break main functionality
    }
  }

  /// Takım audit loglarını getirir
  Future<List<Map<String, dynamic>>> getTeamAuditLogs(
    String teamId, {
    int limit = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      Query query = _firestore
          .collection(FirestorePaths.auditLogs)
          .where('teamId', isEqualTo: teamId);
      
      if (startDate != null) {
        query = query.where('timestamp', isGreaterThanOrEqualTo: startDate);
      }
      
      if (endDate != null) {
        query = query.where('timestamp', isLessThanOrEqualTo: endDate);
      }
      
      final logsQuery = await query
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return logsQuery.docs.map((doc) => {
        'id': doc.id,
        ...doc.data() as Map<String, dynamic>,
      }).toList();
    } catch (e) {
      print('Get team audit logs failed: $e');
      return [];
    }
  }

  // ─── CLEANUP AND MAINTENANCE ───────────────────────────────────────────────

  /// Eski verileri temizler
  Future<void> cleanupOldData() async {
    try {
      final now = DateTime.now();
      final thirtyDaysAgo = now.subtract(const Duration(days: 30));
      
      // Clean old realtime changes
      await _cleanupOldRealtimeChanges(thirtyDaysAgo);
      
      // Clean old audit logs (keep 90 days)
      final ninetyDaysAgo = now.subtract(const Duration(days: 90));
      await _cleanupOldAuditLogs(ninetyDaysAgo);
      
    } catch (e) {
      print('Data cleanup failed: $e');
    }
  }

  /// Eski realtime değişiklikleri temizler
  Future<void> _cleanupOldRealtimeChanges(DateTime cutoffDate) async {
    try {
      final drawingsRef = _realtimeDb.ref('drawings');
      final snapshot = await drawingsRef.get();
      
      if (snapshot.exists) {
        final drawings = snapshot.value as Map<dynamic, dynamic>;
        
        for (final drawingId in drawings.keys) {
          final changesRef = drawingsRef.child('$drawingId/liveChanges');
          final changesSnapshot = await changesRef.get();
          
          if (changesSnapshot.exists) {
            final changes = changesSnapshot.value as Map<dynamic, dynamic>;
            
            for (final changeEntry in changes.entries) {
              final changeData = changeEntry.value as Map<dynamic, dynamic>;
              final timestamp = changeData['timestamp'] as int?;
              
              if (timestamp != null) {
                final changeDate = DateTime.fromMillisecondsSinceEpoch(timestamp);
                if (changeDate.isBefore(cutoffDate)) {
                  await changesRef.child(changeEntry.key).remove();
                }
              }
            }
          }
        }
      }
    } catch (e) {
      print('Realtime changes cleanup failed: $e');
    }
  }

  /// Eski audit logları temizler
  Future<void> _cleanupOldAuditLogs(DateTime cutoffDate) async {
    try {
      final logsQuery = await _firestore
          .collection(FirestorePaths.auditLogs)
          .where('timestamp', isLessThan: cutoffDate)
          .limit(500) // Process in batches
          .get();

      final batch = _firestore.batch();
      
      for (final doc in logsQuery.docs) {
        batch.delete(doc.reference);
      }
      
      if (logsQuery.docs.isNotEmpty) {
        await batch.commit();
        print('Cleaned up ${logsQuery.docs.length} old audit logs');
      }
    } catch (e) {
      print('Audit logs cleanup failed: $e');
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Servisi dispose eder
  void dispose() {
    // Firebase instances are singletons, no need to dispose
    _isInitialized = false;
  }

  /// Bağlantı durumunu kontrol eder
  Future<bool> checkConnectivity() async {
    try {
      // Test Firestore connection
      await _firestore.doc('test/connectivity').get();
      
      // Test Realtime Database connection
      await _realtimeDb.ref('.info/connected').get();
      
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Veritabanı istatistiklerini getirir
  Future<Map<String, dynamic>> getDatabaseStats() async {
    try {
      final stats = <String, dynamic>{};
      
      // Count collections
      final teamsCount = await _firestore.collection(FirestorePaths.teams).count().get();
      stats['teamsCount'] = teamsCount.count;
      
      final projectsCount = await _firestore.collection(FirestorePaths.projects).count().get();
      stats['projectsCount'] = projectsCount.count;
      
      final drawingsCount = await _firestore.collection(FirestorePaths.drawings).count().get();
      stats['drawingsCount'] = drawingsCount.count;
      
      stats['isInitialized'] = _isInitialized;
      stats['timestamp'] = DateTime.now().toIso8601String();
      
      return stats;
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}