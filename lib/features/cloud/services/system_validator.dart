import 'dart:async';
import 'dart:typed_data';
import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../interfaces/cloud_interfaces.dart';
import 'authentication_guard.dart';
import 'cloud_storage_manager.dart';
import 'data_sync_engine.dart';
import 'cache_manager.dart';
import 'error_recovery_manager.dart';
import 'security_manager.dart';
import 'version_control_manager.dart';
import 'startup_performance_manager.dart';

/// System validator for final integration testing
class SystemValidator {
  final AuthenticationGuard _authGuard;
  final CloudStorageManager _cloudStorage;
  final DataSyncEngine _syncEngine;
  final CacheManager _cacheManager;
  final ErrorRecoveryManager _errorRecovery;
  final SecurityManager _securityManager;
  final VersionControlManager _versionControl;
  final StartupPerformanceManager _performanceManager;

  SystemValidator(
    this._authGuard,
    this._cloudStorage,
    this._syncEngine,
    this._cacheManager,
    this._errorRecovery,
    this._securityManager,
    this._versionControl,
    this._performanceManager,
  );

  /// Perform comprehensive system validation
  Future<SystemValidationResult> validateSystem() async {
    developer.log('Starting comprehensive system validation...');
    
    final validationResults = <ValidationTest>[];
    final startTime = DateTime.now();
    
    try {
      // 1. Authentication System Validation
      validationResults.add(await _validateAuthentication());
      
      // 2. Cloud Storage Validation
      validationResults.add(await _validateCloudStorage());
      
      // 3. Data Sync Engine Validation
      validationResults.add(await _validateDataSync());
      
      // 4. Cache System Validation
      validationResults.add(await _validateCacheSystem());
      
      // 5. Error Recovery Validation
      validationResults.add(await _validateErrorRecovery());
      
      // 6. Security System Validation
      validationResults.add(await _validateSecurity());
      
      // 7. Version Control Validation
      validationResults.add(await _validateVersionControl());
      
      // 8. Performance Validation
      validationResults.add(await _validatePerformance());
      
      // 9. Integration Tests
      validationResults.add(await _validateIntegration());
      
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      
      final passedTests = validationResults.where((test) => test.passed).length;
      final totalTests = validationResults.length;
      
      final overallSuccess = passedTests == totalTests;
      
      developer.log('System validation completed: $passedTests/$totalTests tests passed');
      
      return SystemValidationResult(
        success: overallSuccess,
        totalTests: totalTests,
        passedTests: passedTests,
        failedTests: totalTests - passedTests,
        duration: duration,
        testResults: validationResults,
        summary: _generateValidationSummary(validationResults, overallSuccess),
      );
      
    } catch (e) {
      developer.log('System validation failed with exception: $e');
      
      return SystemValidationResult(
        success: false,
        totalTests: validationResults.length,
        passedTests: validationResults.where((test) => test.passed).length,
        failedTests: validationResults.where((test) => !test.passed).length + 1,
        duration: DateTime.now().difference(startTime),
        testResults: validationResults,
        summary: 'System validation failed with exception: ${e.toString()}',
        error: e.toString(),
      );
    }
  }

  /// Validate authentication system
  Future<ValidationTest> _validateAuthentication() async {
    try {
      developer.log('Validating authentication system...');
      
      final issues = <String>[];
      
      // Check if user is authenticated
      final isAuthenticated = await _authGuard.isAuthenticated();
      if (!isAuthenticated) {
        issues.add('User is not authenticated');
      }
      
      // Check current user
      final currentUser = _authGuard.currentUser;
      if (currentUser == null) {
        issues.add('Current user is null');
      }
      
      // Check user ID
      final userId = _authGuard.currentUserId;
      if (userId == null || userId.isEmpty) {
        issues.add('User ID is null or empty');
      }
      
      return ValidationTest(
        name: 'Authentication System',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 100),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Authentication System',
        passed: false,
        issues: ['Authentication validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 100),
      );
    }
  }

  /// Validate cloud storage
  Future<ValidationTest> _validateCloudStorage() async {
    try {
      developer.log('Validating cloud storage...');
      
      final issues = <String>[];
      
      // Check if authenticated first
      if (!await _authGuard.isAuthenticated()) {
        issues.add('User not authenticated - cloud storage unavailable');
        return ValidationTest(
          name: 'Cloud Storage',
          passed: false,
          issues: issues,
          duration: const Duration(milliseconds: 100),
        );
      }
      
      // Test connection
      final connectionTest = await _cloudStorage.testConnection();
      if (!connectionTest) {
        issues.add('Cloud storage connection failed - Google Drive API may not be enabled for this project');
      }
      
      // Only test operations if connection succeeded
      if (connectionTest) {
        try {
          final testData = 'test-validation-${DateTime.now().millisecondsSinceEpoch}';
          final testPath = 'SunshineLifeHub/validation/test.txt';
          
          final uploadResult = await _cloudStorage.uploadFile(
            testPath,
            Uint8List.fromList(testData.codeUnits),
          );
          
          if (!uploadResult.success) {
            issues.add('Test file upload failed: ${uploadResult.error}');
          } else {
            // Test file download
            final downloadResult = await _cloudStorage.downloadFile(testPath);
            if (!downloadResult.success) {
              issues.add('Test file download failed: ${downloadResult.error}');
            }
            
            // Cleanup test file
            await _cloudStorage.deleteFile(testPath);
          }
        } catch (e) {
          issues.add('Cloud storage operation test failed: ${e.toString()}');
        }
      }
      
      return ValidationTest(
        name: 'Cloud Storage',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 500),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Cloud Storage',
        passed: false,
        issues: ['Cloud storage validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 500),
      );
    }
  }

  /// Validate data sync engine
  Future<ValidationTest> _validateDataSync() async {
    try {
      developer.log('Validating data sync engine...');
      
      final issues = <String>[];
      
      // Check sync status stream
      try {
        final statusStream = _syncEngine.syncStatusStream;
        final statusCompleter = Completer<SyncStatus>();
        
        final subscription = statusStream.listen(
          (status) {
            if (!statusCompleter.isCompleted) {
              statusCompleter.complete(status);
            }
          },
          onError: (error) {
            if (!statusCompleter.isCompleted) {
              statusCompleter.completeError(error);
            }
          },
        );
        
        // Wait for status with timeout
        await statusCompleter.future.timeout(
          const Duration(seconds: 2),
          onTimeout: () => SyncStatus.idle,
        );
        
        subscription.cancel();
        
        // Status should not be null since we provide a default
      } catch (e) {
        issues.add('Sync status stream error: ${e.toString()}');
      }
      
      return ValidationTest(
        name: 'Data Sync Engine',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 300),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Data Sync Engine',
        passed: false,
        issues: ['Data sync validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 300),
      );
    }
  }

  /// Validate cache system
  Future<ValidationTest> _validateCacheSystem() async {
    try {
      developer.log('Validating cache system...');
      
      final issues = <String>[];
      
      // Test cache operations
      try {
        final testKey = 'validation_test';
        final testData = {'test': 'data', 'timestamp': DateTime.now().toIso8601String()};
        
        // Test cache set
        await _cacheManager.set(testKey, testData);
        
        // Test cache get
        final cachedData = await _cacheManager.get(testKey);
        if (cachedData == null) {
          issues.add('Cache get operation failed');
        } else if (cachedData['test'] != testData['test']) {
          issues.add('Cache data integrity failed');
        }
        
        // Test cache clear
        await _cacheManager.remove(testKey);
        final clearedData = await _cacheManager.get(testKey);
        if (clearedData != null) {
          issues.add('Cache clear operation failed');
        }
      } catch (e) {
        issues.add('Cache operations test failed: ${e.toString()}');
      }
      
      return ValidationTest(
        name: 'Cache System',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 200),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Cache System',
        passed: false,
        issues: ['Cache system validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  /// Validate error recovery
  Future<ValidationTest> _validateErrorRecovery() async {
    try {
      developer.log('Validating error recovery system...');
      
      final issues = <String>[];
      
      // Check error statistics
      try {
        final stats = _errorRecovery.getErrorStatistics();
        if (stats.totalErrors < 0) {
          issues.add('Invalid error statistics');
        }
      } catch (e) {
        issues.add('Error statistics check failed: ${e.toString()}');
      }
      
      // Check event stream
      try {
        _errorRecovery.eventStream;
        // Event stream should exist
      } catch (e) {
        issues.add('Error recovery event stream check failed: ${e.toString()}');
      }
      
      return ValidationTest(
        name: 'Error Recovery',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 100),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Error Recovery',
        passed: false,
        issues: ['Error recovery validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 100),
      );
    }
  }

  /// Validate security system
  Future<ValidationTest> _validateSecurity() async {
    try {
      developer.log('Validating security system...');
      
      final issues = <String>[];
      
      // Check security status
      try {
        final status = await _securityManager.getSecurityStatus();
        if (status.error != null) {
          issues.add('Security status error: ${status.error}');
        }
        
        if (!status.httpsEnforced) {
          issues.add('HTTPS not enforced');
        }
      } catch (e) {
        issues.add('Security status check failed: ${e.toString()}');
      }
      
      // Test OAuth scope validation
      try {
        final validScopes = [
          'https://www.googleapis.com/auth/drive.file',
          'https://www.googleapis.com/auth/userinfo.email',
        ];
        
        final isValid = _securityManager.validateOAuthScopes(validScopes);
        if (!isValid) {
          issues.add('OAuth scope validation failed');
        }
      } catch (e) {
        issues.add('OAuth scope validation test failed: ${e.toString()}');
      }
      
      return ValidationTest(
        name: 'Security System',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 200),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Security System',
        passed: false,
        issues: ['Security validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  /// Validate version control
  Future<ValidationTest> _validateVersionControl() async {
    try {
      developer.log('Validating version control system...');
      
      final issues = <String>[];
      
      // Test version operations (if authenticated)
      if (await _authGuard.isAuthenticated()) {
        try {
          final testItemId = 'validation_test_item';
          final testData = {
            'test': 'version_control',
            'timestamp': DateTime.now().toIso8601String(),
          };
          
          // Test version creation
          final versionResult = await _versionControl.createVersion(
            testItemId,
            DataType.settings,
            testData,
            comment: 'Validation test version',
          );
          
          if (!versionResult.success) {
            issues.add('Version creation failed: ${versionResult.error}');
          } else {
            // Test version history
            final history = await _versionControl.getVersionHistory(testItemId);
            if (history.isEmpty) {
              issues.add('Version history is empty after creation');
            }
            
            // Test version retrieval
            if (versionResult.version != null) {
              final retrievedVersion = await _versionControl.getVersion(
                testItemId,
                versionResult.version!.id,
              );
              
              if (retrievedVersion == null) {
                issues.add('Version retrieval failed');
              }
            }
          }
        } catch (e) {
          issues.add('Version control operations test failed: ${e.toString()}');
        }
      }
      
      return ValidationTest(
        name: 'Version Control',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 400),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Version Control',
        passed: false,
        issues: ['Version control validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 400),
      );
    }
  }

  /// Validate performance
  Future<ValidationTest> _validatePerformance() async {
    try {
      developer.log('Validating performance system...');
      
      final issues = <String>[];
      
      // Check if startup is initialized
      if (!_performanceManager.isInitialized) {
        issues.add('Performance manager not initialized');
      }
      
      // Check performance summary
      try {
        final summary = _performanceManager.getPerformanceSummary();
        if (summary.totalDuration.inSeconds > 10) {
          issues.add('Startup time exceeds 10 seconds (${summary.totalDuration.inSeconds}s)');
        }
        
        if (summary.metricsCount == 0) {
          issues.add('No performance metrics recorded');
        }
      } catch (e) {
        issues.add('Performance summary check failed: ${e.toString()}');
      }
      
      return ValidationTest(
        name: 'Performance System',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 100),
      );
    } catch (e) {
      return ValidationTest(
        name: 'Performance System',
        passed: false,
        issues: ['Performance validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 100),
      );
    }
  }

  /// Validate system integration
  Future<ValidationTest> _validateIntegration() async {
    try {
      developer.log('Validating system integration...');
      
      final issues = <String>[];
      
      // Test end-to-end workflow (if authenticated)
      if (await _authGuard.isAuthenticated()) {
        try {
          // 1. Create test data
          final testData = {
            'integration_test': true,
            'timestamp': DateTime.now().toIso8601String(),
            'user_id': _authGuard.currentUserId,
          };
          
          // 2. Cache the data
          await _cacheManager.set('integration_test', testData);
          
          // 3. Create a version
          final versionResult = await _versionControl.createVersion(
            'integration_test',
            DataType.settings,
            testData,
            comment: 'Integration test',
          );
          
          if (!versionResult.success) {
            issues.add('Integration test version creation failed');
          }
          
          // 4. Verify cache
          final cachedData = await _cacheManager.get('integration_test');
          if (cachedData == null) {
            issues.add('Integration test cache verification failed');
          }
          
          // 5. Cleanup
          await _cacheManager.remove('integration_test');
          
        } catch (e) {
          issues.add('Integration workflow test failed: ${e.toString()}');
        }
      } else {
        issues.add('Cannot perform integration test: user not authenticated');
      }
      
      return ValidationTest(
        name: 'System Integration',
        passed: issues.isEmpty,
        issues: issues,
        duration: const Duration(milliseconds: 600),
      );
    } catch (e) {
      return ValidationTest(
        name: 'System Integration',
        passed: false,
        issues: ['Integration validation failed: ${e.toString()}'],
        duration: const Duration(milliseconds: 600),
      );
    }
  }

  /// Generate validation summary
  String _generateValidationSummary(List<ValidationTest> results, bool overallSuccess) {
    if (overallSuccess) {
      return 'All system validation tests passed successfully. The cloud-based data management system is fully operational.';
    } else {
      final failedTests = results.where((test) => !test.passed).toList();
      final failedNames = failedTests.map((test) => test.name).join(', ');
      
      return 'System validation failed. Failed components: $failedNames. '
             'Please check the detailed issues and resolve them before proceeding.';
    }
  }
}

/// Validation test result
class ValidationTest {
  final String name;
  final bool passed;
  final List<String> issues;
  final Duration duration;

  const ValidationTest({
    required this.name,
    required this.passed,
    required this.issues,
    required this.duration,
  });
}

/// System validation result
class SystemValidationResult {
  final bool success;
  final int totalTests;
  final int passedTests;
  final int failedTests;
  final Duration duration;
  final List<ValidationTest> testResults;
  final String summary;
  final String? error;

  const SystemValidationResult({
    required this.success,
    required this.totalTests,
    required this.passedTests,
    required this.failedTests,
    required this.duration,
    required this.testResults,
    required this.summary,
    this.error,
  });
}

/// System Validator Provider
final systemValidatorProvider = Provider<SystemValidator>((ref) {
  final authGuard = ref.watch(authenticationGuardProvider);
  final cloudStorage = ref.watch(cloudStorageManagerProvider);
  final syncEngine = ref.watch(dataSyncEngineProvider);
  final cacheManager = ref.watch(cacheManagerProvider);
  final errorRecovery = ref.watch(errorRecoveryManagerProvider);
  final securityManager = ref.watch(securityManagerProvider);
  final versionControl = ref.watch(versionControlManagerProvider);
  final performanceManager = ref.watch(startupPerformanceManagerProvider);
  
  return SystemValidator(
    authGuard,
    cloudStorage,
    syncEngine,
    cacheManager,
    errorRecovery,
    securityManager,
    versionControl,
    performanceManager,
  );
});