import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test setup utilities for Firebase and other services
class TestSetup {
  static Future<void> setupFirebase() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    
    // Mock Firebase Core
    setupFirebaseCoreMocks();
    
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'test-api-key',
          appId: 'test-app-id',
          messagingSenderId: 'test-sender-id',
          projectId: 'test-project-id',
          storageBucket: 'test-storage-bucket',
        ),
      );
    } catch (e) {
      // Firebase already initialized
    }
  }

  static void setupFirebaseCoreMocks() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_core'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'Firebase#initializeCore') {
          return [
            {
              'name': '[DEFAULT]',
              'options': {
                'apiKey': 'test-api-key',
                'appId': 'test-app-id',
                'messagingSenderId': 'test-sender-id',
                'projectId': 'test-project-id',
                'storageBucket': 'test-storage-bucket',
              },
              'pluginConstants': {},
            }
          ];
        }
        if (methodCall.method == 'Firebase#initializeApp') {
          return {
            'name': methodCall.arguments['appName'],
            'options': methodCall.arguments['options'],
            'pluginConstants': {},
          };
        }
        return null;
      },
    );

    // Mock Firebase Storage
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_storage'),
      (MethodCall methodCall) async {
        return null;
      },
    );

    // Mock Firebase Auth
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_auth'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'Auth#registerIdTokenListener') {
          return null;
        }
        if (methodCall.method == 'Auth#registerAuthStateListener') {
          return null;
        }
        if (methodCall.method == 'Auth#signInWithCredential') {
          return {
            'user': {
              'uid': 'test-uid',
              'email': 'test@example.com',
              'displayName': 'Test User',
            }
          };
        }
        return null;
      },
    );

    // Mock Secure Storage
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'read') {
          return null; // No stored data in tests
        }
        if (methodCall.method == 'write') {
          return null;
        }
        if (methodCall.method == 'delete') {
          return null;
        }
        if (methodCall.method == 'deleteAll') {
          return null;
        }
        return null;
      },
    );

    // Mock Google Sign In
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_sign_in'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'init') {
          return null;
        }
        if (methodCall.method == 'signInSilently') {
          return null; // No signed in user in tests
        }
        if (methodCall.method == 'signIn') {
          return {
            'displayName': 'Test User',
            'email': 'test@example.com',
            'id': 'test-user-id',
            'photoUrl': null,
            'serverAuthCode': null,
          };
        }
        if (methodCall.method == 'getTokens') {
          return {
            'accessToken': 'test-access-token',
            'idToken': 'test-id-token',
          };
        }
        return null;
      },
    );
  }
}