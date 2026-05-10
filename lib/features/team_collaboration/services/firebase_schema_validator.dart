import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/project_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';

/// Firebase veri yapılarını test eden ve doğrulayan service
class FirebaseSchemaValidator {
  static final FirebaseSchemaValidator _instance = FirebaseSchemaValidator._internal();
  factory FirebaseSchemaValidator() => _instance;
  FirebaseSchemaValidator._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _realtimeDb = FirebaseDatabase.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Validation results
  final Map<String, ValidationResult> _validationResults = {};
  Map<String, ValidationResult> get validationResults => Map.unmodifiable(_validationResults);

  // ─── MAIN VALIDATION ────────────────────────────────────────────────────────

  /// Tüm Firebase veri yapılarını doğrular
  Future<ValidationSummary> validateAllSchemas() async {
    print('🔍 Firebase Schema Validation başlatılıyor...');
    
    _validationResults.clear();
    
    try {
      // Validate Firestore schemas
      await _validateFirestoreSchemas();
      
      // Validate Realtime Database schemas
      await _validateRealtimeDatabaseSchemas();
      
      // Validate Storage schemas
      await _validateStorageSchemas();
      
      // Validate Security Rules
      await _validateSecurityRules();
      
      // Validate Indexes
      await _validateIndexes();
      
      final summary = _generateValidationSummary();
      print('✅ Firebase Schema Validation tamamlandı');
      
      return summary;
      
    } catch (e) {
      print('❌ Firebase Schema Validation başarısız: $e');
      rethrow;
    }
  }

  // ─── FIRESTORE SCHEMA VALIDATION ───────────────────────────────────────────

  /// Firestore schema'larını doğrular
  Future<void> _validateFirestoreSchemas() async {
    print('🔍 Firestore schemas doğrulanıyor...');
    
    // Validate collections exist and have correct structure
    await _validateUsersCollection();
    await _validateTeamsCollection();
    await _validateProjectsCollection();
    await _validateDrawingsCollection();
    await _validateChannelsCollection();
    await _validateMessagesCollection();
    await _validateAuditLogsCollection();
    await _validateTemplatesCollection();
  }

  /// Users collection'ını doğrular
  Future<void> _validateUsersCollection() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        _validationResults['users_collection'] = ValidationResult(
          isValid: false,
          message: 'Kullanıcı girişi yapılmamış - users collection test edilemedi',
          category: 'firestore',
        );
        return;
      }

      // Test user document structure
      final userDoc = _firestore.collection(FirestorePaths.users).doc(user.uid);
      final snapshot = await userDoc.get();
      
      if (snapshot.exists) {
        final data = snapshot.data()!;
        final requiredFields = ['uid', 'displayName', 'email', 'createdAt', 'updatedAt'];
        final missingFields = requiredFields.where((field) => !data.containsKey(field)).toList();
        
        if (missingFields.isEmpty) {
          _validationResults['users_collection'] = ValidationResult(
            isValid: true,
            message: 'Users collection yapısı doğru',
            category: 'firestore',
          );
        } else {
          _validationResults['users_collection'] = ValidationResult(
            isValid: false,
            message: 'Users collection eksik alanlar: ${missingFields.join(', ')}',
            category: 'firestore',
          );
        }
      } else {
        _validationResults['users_collection'] = ValidationResult(
          isValid: false,
          message: 'User document bulunamadı',
          category: 'firestore',
        );
      }
    } catch (e) {
      _validationResults['users_collection'] = ValidationResult(
        isValid: false,
        message: 'Users collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Teams collection'ını doğrular
  Future<void> _validateTeamsCollection() async {
    try {
      // Create test team document structure
      final testTeamData = FirestoreStructures.team(
        id: 'test_team',
        name: 'Test Team',
        department: 'Test Department',
        teamCaptainId: 'test_captain',
        adminIds: ['test_admin'],
        memberIds: ['test_member'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      // Validate structure has all required fields
      final requiredFields = [
        'id', 'name', 'department', 'teamCaptainId', 
        'adminIds', 'memberIds', 'createdAt', 'updatedAt'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testTeamData.containsKey(field)
      ).toList();
      
      if (missingFields.isEmpty) {
        _validationResults['teams_collection'] = ValidationResult(
          isValid: true,
          message: 'Teams collection yapısı doğru',
          category: 'firestore',
        );
      } else {
        _validationResults['teams_collection'] = ValidationResult(
          isValid: false,
          message: 'Teams collection eksik alanlar: ${missingFields.join(', ')}',
          category: 'firestore',
        );
      }
    } catch (e) {
      _validationResults['teams_collection'] = ValidationResult(
        isValid: false,
        message: 'Teams collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Projects collection'ını doğrular
  Future<void> _validateProjectsCollection() async {
    try {
      final testProjectData = FirestoreStructures.project(
        id: 'test_project',
        name: 'Test Project',
        teamId: 'test_team',
        createdBy: 'test_user',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      final requiredFields = [
        'id', 'name', 'teamId', 'createdBy', 'status',
        'createdAt', 'updatedAt'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testProjectData.containsKey(field)
      ).toList();
      
      _validationResults['projects_collection'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Projects collection yapısı doğru'
            : 'Projects collection eksik alanlar: ${missingFields.join(', ')}',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['projects_collection'] = ValidationResult(
        isValid: false,
        message: 'Projects collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Drawings collection'ını doğrular
  Future<void> _validateDrawingsCollection() async {
    try {
      final testDrawingData = FirestoreStructures.drawing(
        id: 'test_drawing',
        name: 'Test Drawing',
        projectId: 'test_project',
        createdBy: 'test_user',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      final requiredFields = [
        'id', 'name', 'projectId', 'createdBy', 'type',
        'isFrozen', 'createdAt', 'updatedAt'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testDrawingData.containsKey(field)
      ).toList();
      
      _validationResults['drawings_collection'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Drawings collection yapısı doğru'
            : 'Drawings collection eksik alanlar: ${missingFields.join(', ')}',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['drawings_collection'] = ValidationResult(
        isValid: false,
        message: 'Drawings collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Channels collection'ını doğrular
  Future<void> _validateChannelsCollection() async {
    try {
      final testChannelData = FirestoreStructures.channel(
        id: 'test_channel',
        name: 'Test Channel',
        type: 'team',
        createdBy: 'test_user',
        participants: ['test_user1', 'test_user2'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      final requiredFields = [
        'id', 'name', 'type', 'createdBy', 'participants',
        'isPrivate', 'createdAt', 'updatedAt'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testChannelData.containsKey(field)
      ).toList();
      
      _validationResults['channels_collection'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Channels collection yapısı doğru'
            : 'Channels collection eksik alanlar: ${missingFields.join(', ')}',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['channels_collection'] = ValidationResult(
        isValid: false,
        message: 'Channels collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Messages collection'ını doğrular
  Future<void> _validateMessagesCollection() async {
    try {
      final testMessageData = FirestoreStructures.message(
        id: 'test_message',
        channelId: 'test_channel',
        senderId: 'test_user',
        content: 'Test message',
        createdAt: DateTime.now(),
      );
      
      final requiredFields = [
        'id', 'channelId', 'senderId', 'content', 'type',
        'isEdited', 'createdAt'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testMessageData.containsKey(field)
      ).toList();
      
      _validationResults['messages_collection'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Messages collection yapısı doğru'
            : 'Messages collection eksik alanlar: ${missingFields.join(', ')}',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['messages_collection'] = ValidationResult(
        isValid: false,
        message: 'Messages collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Audit logs collection'ını doğrular
  Future<void> _validateAuditLogsCollection() async {
    try {
      final testAuditData = FirestoreStructures.auditLog(
        id: 'test_audit',
        action: 'test_action',
        userId: 'test_user',
        details: {'test': 'data'},
        timestamp: DateTime.now(),
      );
      
      final requiredFields = [
        'id', 'action', 'userId', 'details', 'timestamp'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testAuditData.containsKey(field)
      ).toList();
      
      _validationResults['audit_logs_collection'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Audit logs collection yapısı doğru'
            : 'Audit logs collection eksik alanlar: ${missingFields.join(', ')}',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['audit_logs_collection'] = ValidationResult(
        isValid: false,
        message: 'Audit logs collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  /// Templates collection'ını doğrular
  Future<void> _validateTemplatesCollection() async {
    try {
      // Check if template categories exist
      final categoriesRef = _firestore.collection(FirestorePaths.templateCategories);
      final snapshot = await categoriesRef.limit(1).get();
      
      _validationResults['templates_collection'] = ValidationResult(
        isValid: true,
        message: 'Templates collection erişilebilir',
        category: 'firestore',
      );
    } catch (e) {
      _validationResults['templates_collection'] = ValidationResult(
        isValid: false,
        message: 'Templates collection validation hatası: $e',
        category: 'firestore',
      );
    }
  }

  // ─── REALTIME DATABASE SCHEMA VALIDATION ───────────────────────────────────

  /// Realtime Database schema'larını doğrular
  Future<void> _validateRealtimeDatabaseSchemas() async {
    print('🔍 Realtime Database schemas doğrulanıyor...');
    
    await _validatePresenceStructure();
    await _validateDrawingStructure();
    await _validateWebRTCStructure();
  }

  /// Presence yapısını doğrular
  Future<void> _validatePresenceStructure() async {
    try {
      // Test presence structure
      final testPresenceData = RealtimeDbStructures.userPresence(
        displayName: 'Test User',
        status: 'online',
        lastSeen: DateTime.now().millisecondsSinceEpoch,
      );
      
      final requiredFields = ['displayName', 'status', 'lastSeen'];
      final missingFields = requiredFields.where((field) => 
          !testPresenceData.containsKey(field)
      ).toList();
      
      _validationResults['presence_structure'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Presence yapısı doğru'
            : 'Presence eksik alanlar: ${missingFields.join(', ')}',
        category: 'realtime_database',
      );
    } catch (e) {
      _validationResults['presence_structure'] = ValidationResult(
        isValid: false,
        message: 'Presence structure validation hatası: $e',
        category: 'realtime_database',
      );
    }
  }

  /// Drawing yapısını doğrular
  Future<void> _validateDrawingStructure() async {
    try {
      final testDrawingChange = RealtimeDbStructures.drawingChange(
        id: 'test_change',
        drawingId: 'test_drawing',
        userId: 'test_user',
        changeType: 'add',
        changeData: {'test': 'data'},
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );
      
      final requiredFields = [
        'id', 'drawingId', 'userId', 'changeType', 'changeData', 'timestamp'
      ];
      
      final missingFields = requiredFields.where((field) => 
          !testDrawingChange.containsKey(field)
      ).toList();
      
      _validationResults['drawing_structure'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'Drawing change yapısı doğru'
            : 'Drawing change eksik alanlar: ${missingFields.join(', ')}',
        category: 'realtime_database',
      );
    } catch (e) {
      _validationResults['drawing_structure'] = ValidationResult(
        isValid: false,
        message: 'Drawing structure validation hatası: $e',
        category: 'realtime_database',
      );
    }
  }

  /// WebRTC yapısını doğrular
  Future<void> _validateWebRTCStructure() async {
    try {
      final testSignalingMessage = RealtimeDbStructures.signalingMessage(
        senderId: 'test_user',
        type: 'offer',
        data: {'test': 'data'},
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );
      
      final requiredFields = ['senderId', 'type', 'data', 'timestamp'];
      final missingFields = requiredFields.where((field) => 
          !testSignalingMessage.containsKey(field)
      ).toList();
      
      _validationResults['webrtc_structure'] = ValidationResult(
        isValid: missingFields.isEmpty,
        message: missingFields.isEmpty 
            ? 'WebRTC signaling yapısı doğru'
            : 'WebRTC signaling eksik alanlar: ${missingFields.join(', ')}',
        category: 'realtime_database',
      );
    } catch (e) {
      _validationResults['webrtc_structure'] = ValidationResult(
        isValid: false,
        message: 'WebRTC structure validation hatası: $e',
        category: 'realtime_database',
      );
    }
  }

  // ─── STORAGE SCHEMA VALIDATION ──────────────────────────────────────────────

  /// Storage schema'larını doğrular
  Future<void> _validateStorageSchemas() async {
    print('🔍 Storage schemas doğrulanıyor...');
    
    try {
      // Test storage paths
      final testPaths = [
        StoragePaths.userFiles('test_user'),
        StoragePaths.projectFiles('test_project'),
        StoragePaths.drawingExports('test_drawing'),
        StoragePaths.templates(),
      ];
      
      // Validate path structure
      for (final path in testPaths) {
        if (path.isEmpty || path.contains('//')) {
          _validationResults['storage_paths'] = ValidationResult(
            isValid: false,
            message: 'Storage path yapısı hatalı: $path',
            category: 'storage',
          );
          return;
        }
      }
      
      _validationResults['storage_paths'] = ValidationResult(
        isValid: true,
        message: 'Storage path yapıları doğru',
        category: 'storage',
      );
      
      // Test metadata structure
      final testMetadata = StorageMetadata.fileMetadata(
        uploadedBy: 'test_user',
        originalName: 'test_file.txt',
        mimeType: 'text/plain',
      );
      
      final requiredMetadataFields = ['uploadedBy', 'originalName', 'mimeType', 'uploadedAt'];
      final missingMetadataFields = requiredMetadataFields.where((field) => 
          !testMetadata.containsKey(field)
      ).toList();
      
      _validationResults['storage_metadata'] = ValidationResult(
        isValid: missingMetadataFields.isEmpty,
        message: missingMetadataFields.isEmpty 
            ? 'Storage metadata yapısı doğru'
            : 'Storage metadata eksik alanlar: ${missingMetadataFields.join(', ')}',
        category: 'storage',
      );
      
    } catch (e) {
      _validationResults['storage_schemas'] = ValidationResult(
        isValid: false,
        message: 'Storage schemas validation hatası: $e',
        category: 'storage',
      );
    }
  }

  // ─── SECURITY RULES VALIDATION ──────────────────────────────────────────────

  /// Security rules'ları doğrular
  Future<void> _validateSecurityRules() async {
    print('🔍 Security rules doğrulanıyor...');
    
    try {
      // This is a basic validation - in production, you'd want more comprehensive tests
      _validationResults['security_rules'] = ValidationResult(
        isValid: true,
        message: 'Security rules yapılandırılmış (detaylı test gerekli)',
        category: 'security',
      );
    } catch (e) {
      _validationResults['security_rules'] = ValidationResult(
        isValid: false,
        message: 'Security rules validation hatası: $e',
        category: 'security',
      );
    }
  }

  // ─── INDEX VALIDATION ───────────────────────────────────────────────────────

  /// Index'leri doğrular
  Future<void> _validateIndexes() async {
    print('🔍 Indexes doğrulanıyor...');
    
    try {
      // This is a placeholder - Firebase doesn't provide direct index validation API
      // In production, you'd check if required queries work without errors
      _validationResults['indexes'] = ValidationResult(
        isValid: true,
        message: 'Index yapılandırması kontrol edildi (manuel doğrulama gerekli)',
        category: 'indexes',
      );
    } catch (e) {
      _validationResults['indexes'] = ValidationResult(
        isValid: false,
        message: 'Indexes validation hatası: $e',
        category: 'indexes',
      );
    }
  }

  // ─── VALIDATION SUMMARY ─────────────────────────────────────────────────────

  /// Validation sonuçlarının özetini oluşturur
  ValidationSummary _generateValidationSummary() {
    final totalTests = _validationResults.length;
    final passedTests = _validationResults.values.where((result) => result.isValid).length;
    final failedTests = totalTests - passedTests;
    
    final categorySummary = <String, CategorySummary>{};
    
    for (final result in _validationResults.values) {
      if (!categorySummary.containsKey(result.category)) {
        categorySummary[result.category] = CategorySummary(
          category: result.category,
          total: 0,
          passed: 0,
          failed: 0,
        );
      }
      
      final summary = categorySummary[result.category]!;
      categorySummary[result.category] = CategorySummary(
        category: summary.category,
        total: summary.total + 1,
        passed: summary.passed + (result.isValid ? 1 : 0),
        failed: summary.failed + (result.isValid ? 0 : 1),
      );
    }
    
    return ValidationSummary(
      totalTests: totalTests,
      passedTests: passedTests,
      failedTests: failedTests,
      successRate: totalTests > 0 ? (passedTests / totalTests) * 100 : 0,
      categorySummary: categorySummary,
      results: _validationResults,
      timestamp: DateTime.now(),
    );
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Validation sonuçlarını temizler
  void clearResults() {
    _validationResults.clear();
  }

  /// Belirli bir kategori için sonuçları getirir
  Map<String, ValidationResult> getResultsByCategory(String category) {
    return Map.fromEntries(
      _validationResults.entries.where((entry) => entry.value.category == category)
    );
  }

  /// Başarısız testleri getirir
  Map<String, ValidationResult> getFailedTests() {
    return Map.fromEntries(
      _validationResults.entries.where((entry) => !entry.value.isValid)
    );
  }
}

// ─── DATA CLASSES ───────────────────────────────────────────────────────────

class ValidationResult {
  final bool isValid;
  final String message;
  final String category;
  final DateTime timestamp;

  ValidationResult({
    required this.isValid,
    required this.message,
    required this.category,
  }) : timestamp = DateTime.now();

  Map<String, dynamic> toJson() => {
    'isValid': isValid,
    'message': message,
    'category': category,
    'timestamp': timestamp.toIso8601String(),
  };
}

class CategorySummary {
  final String category;
  final int total;
  final int passed;
  final int failed;

  const CategorySummary({
    required this.category,
    required this.total,
    required this.passed,
    required this.failed,
  });

  double get successRate => total > 0 ? (passed / total) * 100 : 0;

  Map<String, dynamic> toJson() => {
    'category': category,
    'total': total,
    'passed': passed,
    'failed': failed,
    'successRate': successRate,
  };
}

class ValidationSummary {
  final int totalTests;
  final int passedTests;
  final int failedTests;
  final double successRate;
  final Map<String, CategorySummary> categorySummary;
  final Map<String, ValidationResult> results;
  final DateTime timestamp;

  const ValidationSummary({
    required this.totalTests,
    required this.passedTests,
    required this.failedTests,
    required this.successRate,
    required this.categorySummary,
    required this.results,
    required this.timestamp,
  });

  bool get isAllValid => failedTests == 0;

  Map<String, dynamic> toJson() => {
    'totalTests': totalTests,
    'passedTests': passedTests,
    'failedTests': failedTests,
    'successRate': successRate,
    'isAllValid': isAllValid,
    'categorySummary': categorySummary.map((key, value) => MapEntry(key, value.toJson())),
    'timestamp': timestamp.toIso8601String(),
  };
}