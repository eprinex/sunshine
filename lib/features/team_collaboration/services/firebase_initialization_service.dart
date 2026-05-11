import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_data_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';

/// Firebase servislerini initialize eden ve test eden service
class FirebaseInitializationService {
  static final FirebaseInitializationService _instance = FirebaseInitializationService._internal();
  factory FirebaseInitializationService() => _instance;
  FirebaseInitializationService._internal();

  // Initialization status
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;
  
  // Service instances
  late FirebaseDataService _dataService;
  late FirebaseRealtimeService _realtimeService;
  
  // Initialization results
  final Map<String, bool> _serviceStatus = {};
  Map<String, bool> get serviceStatus => Map.unmodifiable(_serviceStatus);

  // ─── MAIN INITIALIZATION ────────────────────────────────────────────────────

  /// Tüm Firebase servislerini initialize eder
  Future<void> initializeAllServices() async {
    if (_isInitialized) return;

    try {
      print('🚀 Firebase Team Collaboration Services başlatılıyor...');
      
      // 1. Core Firebase initialization check
      await _ensureFirebaseInitialized();
      
      // 2. Initialize individual services
      await _initializeFirebaseAuth();
      await _initializeFirestore();
      await _initializeRealtimeDatabase();
      await _initializeStorage();
      await _initializeMessaging();
      
      // 3. Initialize custom services
      await _initializeDataService();
      await _initializeRealtimeService();
      
      // 4. Verify all services
      await _verifyAllServices();
      
      // 5. Setup cleanup and monitoring
      await _setupCleanupAndMonitoring();
      
      _isInitialized = true;
      print('✅ Firebase Team Collaboration Services başarıyla başlatıldı');
      
    } catch (e) {
      print('❌ Firebase Team Collaboration Services başlatılamadı: $e');
      rethrow;
    }
  }

  /// Firebase Core'un initialize edildiğinden emin olur
  Future<void> _ensureFirebaseInitialized() async {
    try {
      // Firebase.initializeApp() should already be called in main.dart
      // This just verifies it's ready
      final app = Firebase.app();
      print('✅ Firebase Core hazır: ${app.name}');
      _serviceStatus['firebase_core'] = true;
    } catch (e) {
      print('❌ Firebase Core hatası: $e');
      _serviceStatus['firebase_core'] = false;
      rethrow;
    }
  }

  // ─── INDIVIDUAL SERVICE INITIALIZATION ─────────────────────────────────────

  /// Firebase Authentication'ı initialize eder
  Future<void> _initializeFirebaseAuth() async {
    try {
      final auth = FirebaseAuth.instance;
      
      // Test connection
      await auth.authStateChanges().first.timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
      
      print('✅ Firebase Auth hazır');
      _serviceStatus['firebase_auth'] = true;
    } catch (e) {
      print('❌ Firebase Auth hatası: $e');
      _serviceStatus['firebase_auth'] = false;
      rethrow;
    }
  }

  /// Firestore'u initialize eder
  Future<void> _initializeFirestore() async {
    try {
      final firestore = FirebaseFirestore.instance;
      
      // Configure settings
      firestore.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      
      // Test connection with a simple read
      await firestore.doc('test/connection').get().timeout(
        const Duration(seconds: 10),
      );
      
      print('✅ Firestore hazır');
      _serviceStatus['firestore'] = true;
    } catch (e) {
      print('❌ Firestore hatası: $e');
      _serviceStatus['firestore'] = false;
      rethrow;
    }
  }

  /// Realtime Database'i initialize eder
  Future<void> _initializeRealtimeDatabase() async {
    try {
      // Europe-West1 bölgesinde olan veritabanı için doğru URL'yi belirt
      final database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: 'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app',
      );
      
      // Configure persistence
      database.setPersistenceEnabled(true);
      database.setPersistenceCacheSizeBytes(10000000); // 10MB
      
      // Test connection
      await database.ref('.info/connected').get().timeout(
        const Duration(seconds: 10),
      );
      
      print('✅ Realtime Database hazır (europe-west1)');
      _serviceStatus['realtime_database'] = true;
    } catch (e) {
      print('❌ Realtime Database hatası: $e');
      _serviceStatus['realtime_database'] = false;
      // Kritik servis değil, devam et
    }
  }

  /// Firebase Storage'ı initialize eder
  Future<void> _initializeStorage() async {
    try {
      final storage = FirebaseStorage.instance;
      
      // Test connection by getting root reference
      final rootRef = storage.ref();
      await rootRef.listAll().timeout(
        const Duration(seconds: 10),
      );
      
      print('✅ Firebase Storage hazır');
      _serviceStatus['firebase_storage'] = true;
    } catch (e) {
      print('❌ Firebase Storage hatası: $e');
      _serviceStatus['firebase_storage'] = false;
      // Storage is not critical for basic functionality
      _serviceStatus['firebase_storage'] = false;
    }
  }

  /// Firebase Messaging'i initialize eder
  Future<void> _initializeMessaging() async {
    try {
      final messaging = FirebaseMessaging.instance;
      
      // Request permission
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      
      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        print('✅ Firebase Messaging hazır');
        _serviceStatus['firebase_messaging'] = true;
      } else {
        print('⚠️ Firebase Messaging izni verilmedi');
        _serviceStatus['firebase_messaging'] = false;
      }
    } catch (e) {
      print('❌ Firebase Messaging hatası: $e');
      _serviceStatus['firebase_messaging'] = false;
      // Messaging is not critical for basic functionality
    }
  }

  // ─── CUSTOM SERVICE INITIALIZATION ─────────────────────────────────────────

  /// Firebase Data Service'i initialize eder
  Future<void> _initializeDataService() async {
    try {
      _dataService = FirebaseDataService();
      await _dataService.initialize();
      
      print('✅ Firebase Data Service hazır');
      _serviceStatus['data_service'] = true;
    } catch (e) {
      print('❌ Firebase Data Service hatası: $e');
      _serviceStatus['data_service'] = false;
      rethrow;
    }
  }

  /// Firebase Realtime Service'i initialize eder
  Future<void> _initializeRealtimeService() async {
    try {
      _realtimeService = FirebaseRealtimeService();
      await _realtimeService.initialize();
      
      print('✅ Firebase Realtime Service hazır');
      _serviceStatus['realtime_service'] = true;
    } catch (e) {
      print('❌ Firebase Realtime Service hatası: $e');
      _serviceStatus['realtime_service'] = false;
      rethrow;
    }
  }

  // ─── SERVICE VERIFICATION ──────────────────────────────────────────────────

  /// Tüm servisleri doğrular
  Future<void> _verifyAllServices() async {
    print('🔍 Servis doğrulaması başlatılıyor...');
    
    // Verify critical services
    await _verifyFirestoreOperations();
    await _verifyRealtimeDatabaseOperations();
    await _verifyAuthenticationFlow();
    
    // Verify custom services
    await _verifyDataServiceOperations();
    await _verifyRealtimeServiceOperations();
    
    print('✅ Tüm servisler doğrulandı');
  }

  /// Firestore operasyonlarını doğrular
  Future<void> _verifyFirestoreOperations() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final testDoc = firestore.collection('test').doc('verification');
      
      // Test write
      await testDoc.set({
        'timestamp': FieldValue.serverTimestamp(),
        'test': 'verification',
      });
      
      // Test read
      final snapshot = await testDoc.get();
      if (!snapshot.exists) {
        throw Exception('Firestore write/read verification failed');
      }
      
      // Cleanup
      await testDoc.delete();
      
      print('✅ Firestore operasyonları doğrulandı');
    } catch (e) {
      print('❌ Firestore operasyon doğrulaması başarısız: $e');
      rethrow;
    }
  }

  /// Realtime Database operasyonlarını doğrular
  Future<void> _verifyRealtimeDatabaseOperations() async {
    try {
      final database = FirebaseDatabase.instance;
      final testRef = database.ref('test/verification');
      
      // Test write
      await testRef.set({
        'timestamp': ServerValue.timestamp,
        'test': 'verification',
      });
      
      // Test read
      final snapshot = await testRef.get();
      if (!snapshot.exists) {
        throw Exception('Realtime Database write/read verification failed');
      }
      
      // Cleanup
      await testRef.remove();
      
      print('✅ Realtime Database operasyonları doğrulandı');
    } catch (e) {
      print('❌ Realtime Database operasyon doğrulaması başarısız: $e');
      rethrow;
    }
  }

  /// Authentication flow'unu doğrular
  Future<void> _verifyAuthenticationFlow() async {
    try {
      final auth = FirebaseAuth.instance;
      
      // Check if user is signed in
      final user = auth.currentUser;
      if (user != null) {
        // Verify token is valid
        await user.getIdToken(true);
        print('✅ Authentication flow doğrulandı (kullanıcı: ${user.uid})');
      } else {
        print('⚠️ Kullanıcı giriş yapmamış - Authentication flow atlandı');
      }
    } catch (e) {
      print('❌ Authentication flow doğrulaması başarısız: $e');
      rethrow;
    }
  }

  /// Data Service operasyonlarını doğrular
  Future<void> _verifyDataServiceOperations() async {
    try {
      // Test connectivity
      final isConnected = await _dataService.checkConnectivity();
      if (!isConnected) {
        throw Exception('Data Service connectivity check failed');
      }
      
      // Test stats
      final stats = await _dataService.getDatabaseStats();
      if (stats.containsKey('error')) {
        throw Exception('Data Service stats failed: ${stats['error']}');
      }
      
      print('✅ Data Service operasyonları doğrulandı');
    } catch (e) {
      print('❌ Data Service operasyon doğrulaması başarısız: $e');
      rethrow;
    }
  }

  /// Realtime Service operasyonlarını doğrular
  Future<void> _verifyRealtimeServiceOperations() async {
    try {
      // Test connection check
      final isConnected = await _realtimeService.checkConnection();
      if (!isConnected) {
        throw Exception('Realtime Service connection check failed');
      }
      
      // Test stats
      final stats = await _realtimeService.getStats();
      if (stats.containsKey('error')) {
        throw Exception('Realtime Service stats failed: ${stats['error']}');
      }
      
      print('✅ Realtime Service operasyonları doğrulandı');
    } catch (e) {
      print('❌ Realtime Service operasyon doğrulaması başarısız: $e');
      rethrow;
    }
  }

  // ─── CLEANUP AND MONITORING ────────────────────────────────────────────────

  /// Cleanup ve monitoring setup'ı yapar
  Future<void> _setupCleanupAndMonitoring() async {
    try {
      // Setup periodic cleanup (daily)
      Timer.periodic(const Duration(hours: 24), (_) {
        _performPeriodicCleanup();
      });
      
      // Setup health monitoring (every 5 minutes)
      Timer.periodic(const Duration(minutes: 5), (_) {
        _performHealthCheck();
      });
      
      print('✅ Cleanup ve monitoring kuruldu');
    } catch (e) {
      print('❌ Cleanup ve monitoring kurulumu başarısız: $e');
    }
  }

  /// Periyodik cleanup yapar
  Future<void> _performPeriodicCleanup() async {
    try {
      await _dataService.cleanupOldData();
      print('🧹 Periyodik cleanup tamamlandı');
    } catch (e) {
      print('❌ Periyodik cleanup başarısız: $e');
    }
  }

  /// Sağlık kontrolü yapar
  Future<void> _performHealthCheck() async {
    try {
      // Check all service statuses
      final results = <String, bool>{};
      
      // Check Firestore
      try {
        await FirebaseFirestore.instance.doc('test/health').get().timeout(
          const Duration(seconds: 5),
        );
        results['firestore'] = true;
      } catch (e) {
        results['firestore'] = false;
      }
      
      // Check Realtime Database
      try {
        await FirebaseDatabase.instance.ref('.info/connected').get().timeout(
          const Duration(seconds: 5),
        );
        results['realtime_database'] = true;
      } catch (e) {
        results['realtime_database'] = false;
      }
      
      // Check custom services
      results['data_service'] = _dataService.isInitialized;
      results['realtime_service'] = _realtimeService.isConnected;
      
      // Update service status
      _serviceStatus.addAll(results);
      
      // Log any issues
      final failedServices = results.entries
          .where((entry) => !entry.value)
          .map((entry) => entry.key)
          .toList();
      
      if (failedServices.isNotEmpty) {
        print('⚠️ Sağlık kontrolü: Başarısız servisler: ${failedServices.join(', ')}');
      }
      
    } catch (e) {
      print('❌ Sağlık kontrolü başarısız: $e');
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Initialization durumunu getirir
  Map<String, dynamic> getInitializationStatus() {
    return {
      'isInitialized': _isInitialized,
      'serviceStatus': _serviceStatus,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  /// Kritik servislerin durumunu kontrol eder
  bool areCriticalServicesReady() {
    final criticalServices = [
      'firebase_core',
      'firebase_auth',
      'firestore',
      'realtime_database',
      'data_service',
      'realtime_service',
    ];
    
    return criticalServices.every((service) => 
        _serviceStatus[service] == true
    );
  }

  /// Servisleri yeniden başlatır
  Future<void> reinitializeServices() async {
    print('🔄 Servisler yeniden başlatılıyor...');
    
    _isInitialized = false;
    _serviceStatus.clear();
    
    await initializeAllServices();
  }

  /// Servisleri dispose eder
  void dispose() {
    _dataService.dispose();
    _realtimeService.dispose();
    _isInitialized = false;
    _serviceStatus.clear();
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'isInitialized': _isInitialized,
      'serviceStatus': _serviceStatus,
      'criticalServicesReady': areCriticalServicesReady(),
      'dataServiceInitialized': _dataService.isInitialized,
      'realtimeServiceConnected': _realtimeService.isConnected,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}