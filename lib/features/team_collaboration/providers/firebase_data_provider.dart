import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_data_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_initialization_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_schema_validator.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';

// ─── SERVICE PROVIDERS ──────────────────────────────────────────────────────

/// Firebase Data Service provider
final firebaseDataServiceProvider = Provider<FirebaseDataService>((ref) {
  return FirebaseDataService();
});

/// Firebase Realtime Service provider
final firebaseRealtimeServiceProvider = Provider<FirebaseRealtimeService>((ref) {
  return FirebaseRealtimeService();
});

/// Firebase Initialization Service provider
final firebaseInitializationServiceProvider = Provider<FirebaseInitializationService>((ref) {
  return FirebaseInitializationService();
});

/// Firebase Schema Validator provider
final firebaseSchemaValidatorProvider = Provider<FirebaseSchemaValidator>((ref) {
  return FirebaseSchemaValidator();
});

// ─── STATE PROVIDERS ────────────────────────────────────────────────────────

/// Firebase initialization status provider
final firebaseInitializationStatusProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final initService = ref.watch(firebaseInitializationServiceProvider);
  
  if (!initService.isInitialized) {
    await initService.initializeAllServices();
  }
  
  return initService.getInitializationStatus();
});

/// Firebase schema validation provider
final firebaseSchemaValidationProvider = FutureProvider<ValidationSummary>((ref) async {
  final validator = ref.watch(firebaseSchemaValidatorProvider);
  return await validator.validateAllSchemas();
});

/// Firebase connectivity status provider
final firebaseConnectivityProvider = FutureProvider<bool>((ref) async {
  final dataService = ref.watch(firebaseDataServiceProvider);
  
  if (!dataService.isInitialized) {
    await dataService.initialize();
  }
  
  return await dataService.checkConnectivity();
});

/// Firebase database stats provider
final firebaseDatabaseStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dataService = ref.watch(firebaseDataServiceProvider);
  
  if (!dataService.isInitialized) {
    await dataService.initialize();
  }
  
  return await dataService.getDatabaseStats();
});

// ─── INITIALIZATION STATE NOTIFIER ─────────────────────────────────────────

class FirebaseInitializationState {
  final bool isInitialized;
  final bool isInitializing;
  final Map<String, bool> serviceStatus;
  final String? error;
  final DateTime? lastUpdated;

  const FirebaseInitializationState({
    this.isInitialized = false,
    this.isInitializing = false,
    this.serviceStatus = const {},
    this.error,
    this.lastUpdated,
  });

  FirebaseInitializationState copyWith({
    bool? isInitialized,
    bool? isInitializing,
    Map<String, bool>? serviceStatus,
    String? error,
    DateTime? lastUpdated,
  }) {
    return FirebaseInitializationState(
      isInitialized: isInitialized ?? this.isInitialized,
      isInitializing: isInitializing ?? this.isInitializing,
      serviceStatus: serviceStatus ?? this.serviceStatus,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  bool get areCriticalServicesReady {
    final criticalServices = [
      'firebase_core',
      'firebase_auth',
      'firestore',
      'realtime_database',
      'data_service',
      'realtime_service',
    ];
    
    return criticalServices.every((service) => serviceStatus[service] == true);
  }

  double get initializationProgress {
    if (serviceStatus.isEmpty) return 0.0;
    
    final totalServices = serviceStatus.length;
    final initializedServices = serviceStatus.values.where((status) => status).length;
    
    return initializedServices / totalServices;
  }
}

class FirebaseInitializationNotifier extends Notifier<FirebaseInitializationState> {
  late final FirebaseInitializationService _initService;

  @override
  FirebaseInitializationState build() {
    _initService = ref.watch(firebaseInitializationServiceProvider);
    return const FirebaseInitializationState();
  }

  /// Firebase servislerini initialize eder
  Future<void> initialize() async {
    if (state.isInitialized || state.isInitializing) return;

    state = state.copyWith(
      isInitializing: true,
      error: null,
      lastUpdated: DateTime.now(),
    );

    try {
      await _initService.initializeAllServices();
      
      final status = _initService.getInitializationStatus();
      
      state = state.copyWith(
        isInitialized: true,
        isInitializing: false,
        serviceStatus: Map<String, bool>.from(status['serviceStatus'] ?? {}),
        lastUpdated: DateTime.now(),
      );
      
    } catch (e) {
      state = state.copyWith(
        isInitialized: false,
        isInitializing: false,
        error: e.toString(),
        lastUpdated: DateTime.now(),
      );
      rethrow;
    }
  }

  /// Servisleri yeniden initialize eder
  Future<void> reinitialize() async {
    state = state.copyWith(
      isInitialized: false,
      isInitializing: true,
      error: null,
      lastUpdated: DateTime.now(),
    );

    try {
      await _initService.reinitializeServices();
      
      final status = _initService.getInitializationStatus();
      
      state = state.copyWith(
        isInitialized: true,
        isInitializing: false,
        serviceStatus: Map<String, bool>.from(status['serviceStatus'] ?? {}),
        lastUpdated: DateTime.now(),
      );
      
    } catch (e) {
      state = state.copyWith(
        isInitialized: false,
        isInitializing: false,
        error: e.toString(),
        lastUpdated: DateTime.now(),
      );
      rethrow;
    }
  }

  /// Service durumunu günceller
  void updateServiceStatus(Map<String, bool> newStatus) {
    state = state.copyWith(
      serviceStatus: {...state.serviceStatus, ...newStatus},
      lastUpdated: DateTime.now(),
    );
  }

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'state': {
        'isInitialized': state.isInitialized,
        'isInitializing': state.isInitializing,
        'areCriticalServicesReady': state.areCriticalServicesReady,
        'initializationProgress': state.initializationProgress,
        'error': state.error,
        'lastUpdated': state.lastUpdated?.toIso8601String(),
      },
      'serviceStatus': state.serviceStatus,
      'initService': _initService.getDebugInfo(),
    };
  }
}

/// Firebase initialization state notifier provider
final firebaseInitializationNotifierProvider = 
    NotifierProvider<FirebaseInitializationNotifier, FirebaseInitializationState>(FirebaseInitializationNotifier.new);

// ─── VALIDATION STATE NOTIFIER ─────────────────────────────────────────────

class FirebaseValidationState {
  final bool isValidating;
  final ValidationSummary? lastValidation;
  final String? error;
  final DateTime? lastUpdated;

  const FirebaseValidationState({
    this.isValidating = false,
    this.lastValidation,
    this.error,
    this.lastUpdated,
  });

  FirebaseValidationState copyWith({
    bool? isValidating,
    ValidationSummary? lastValidation,
    String? error,
    DateTime? lastUpdated,
  }) {
    return FirebaseValidationState(
      isValidating: isValidating ?? this.isValidating,
      lastValidation: lastValidation ?? this.lastValidation,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  bool get isAllValid => lastValidation?.isAllValid ?? false;
  double get successRate => lastValidation?.successRate ?? 0.0;
  int get totalTests => lastValidation?.totalTests ?? 0;
  int get passedTests => lastValidation?.passedTests ?? 0;
  int get failedTests => lastValidation?.failedTests ?? 0;
}

class FirebaseValidationNotifier extends Notifier<FirebaseValidationState> {
  late final FirebaseSchemaValidator _validator;

  @override
  FirebaseValidationState build() {
    _validator = ref.watch(firebaseSchemaValidatorProvider);
    return const FirebaseValidationState();
  }

  /// Schema validation'ı çalıştırır
  Future<void> validateSchemas() async {
    if (state.isValidating) return;

    state = state.copyWith(
      isValidating: true,
      error: null,
      lastUpdated: DateTime.now(),
    );

    try {
      final validationSummary = await _validator.validateAllSchemas();
      
      state = state.copyWith(
        isValidating: false,
        lastValidation: validationSummary,
        lastUpdated: DateTime.now(),
      );
      
    } catch (e) {
      state = state.copyWith(
        isValidating: false,
        error: e.toString(),
        lastUpdated: DateTime.now(),
      );
      rethrow;
    }
  }

  /// Validation sonuçlarını temizler
  void clearResults() {
    _validator.clearResults();
    state = state.copyWith(
      lastValidation: null,
      error: null,
      lastUpdated: DateTime.now(),
    );
  }

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Belirli kategori sonuçlarını getirir
  Map<String, ValidationResult> getResultsByCategory(String category) {
    return _validator.getResultsByCategory(category);
  }

  /// Başarısız testleri getirir
  Map<String, ValidationResult> getFailedTests() {
    return _validator.getFailedTests();
  }
}

/// Firebase validation state notifier provider
final firebaseValidationNotifierProvider = 
    NotifierProvider<FirebaseValidationNotifier, FirebaseValidationState>(FirebaseValidationNotifier.new);

// ─── HELPER PROVIDERS ───────────────────────────────────────────────────────

/// Firebase ready status provider (combines initialization and validation)
final firebaseReadyStatusProvider = Provider<bool>((ref) {
  final initState = ref.watch(firebaseInitializationNotifierProvider);
  return initState.isInitialized && initState.areCriticalServicesReady;
});

/// Firebase health status provider
final firebaseHealthStatusProvider = Provider<Map<String, dynamic>>((ref) {
  final initState = ref.watch(firebaseInitializationNotifierProvider);
  final validationState = ref.watch(firebaseValidationNotifierProvider);
  
  return {
    'isReady': initState.isInitialized && initState.areCriticalServicesReady,
    'initializationProgress': initState.initializationProgress,
    'validationSuccessRate': validationState.successRate,
    'hasErrors': initState.error != null || validationState.error != null,
    'lastUpdated': [
      initState.lastUpdated,
      validationState.lastUpdated,
    ].where((date) => date != null).map((date) => date!).fold<DateTime?>(
      null,
      (latest, current) => latest == null || current.isAfter(latest) ? current : latest,
    )?.toIso8601String(),
  };
});

/// Firebase debug info provider
final firebaseDebugInfoProvider = Provider<Map<String, dynamic>>((ref) {
  final initNotifier = ref.read(firebaseInitializationNotifierProvider.notifier);
  final validationState = ref.watch(firebaseValidationNotifierProvider);
  
  return {
    'initialization': initNotifier.getDebugInfo(),
    'validation': {
      'isValidating': validationState.isValidating,
      'lastValidation': validationState.lastValidation?.toJson(),
      'error': validationState.error,
      'lastUpdated': validationState.lastUpdated?.toIso8601String(),
    },
    'timestamp': DateTime.now().toIso8601String(),
  };
});

// ─── AUTO INITIALIZATION PROVIDER ──────────────────────────────────────────

/// Auto-initialize Firebase services when app starts
final autoInitializeFirebaseProvider = FutureProvider<void>((ref) async {
  final initNotifier = ref.read(firebaseInitializationNotifierProvider.notifier);
  
  // Initialize services
  await initNotifier.initialize();
  
  // Run validation after initialization
  final validationNotifier = ref.read(firebaseValidationNotifierProvider.notifier);
  await validationNotifier.validateSchemas();
});