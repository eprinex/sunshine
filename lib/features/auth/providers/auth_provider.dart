import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sunshine_life_hub/features/auth/google_auth_service.dart';
import 'package:sunshine_life_hub/features/auth/secure_storage_service.dart';
import 'package:sunshine_life_hub/features/auth/models/google_user_model.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/auth_integration_service.dart';

/// Auth State
class AuthState {
  final bool isAuthenticated;
  final GoogleUserModel? user;
  final bool isLoading;
  final String? error;

  const AuthState({
    this.isAuthenticated = false,
    this.user,
    this.isLoading = false,
    this.error,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    GoogleUserModel? user,
    bool? isLoading,
    String? error,
  }) =>
      AuthState(
        isAuthenticated: isAuthenticated ?? this.isAuthenticated,
        user: user ?? this.user,
        isLoading: isLoading ?? this.isLoading,
        error: error ?? this.error,
      );
}

/// Auth Notifier (Riverpod 3.0)
class AuthNotifier extends Notifier<AuthState> {
  late final GoogleAuthService _authService;
  late final SecureStorageService _secureStorage;
  late final AuthIntegrationService _teamAuthService;
  FirebaseAuth? _firebaseAuth;

  @override
  AuthState build() {
    _authService = GoogleAuthService();
    _secureStorage = SecureStorageService();
    _teamAuthService = AuthIntegrationService(
      FirebaseFirestore.instance,
      FirebaseAuth.instance,
    );
    
    // Initialize Firebase Auth if available
    try {
      _firebaseAuth = FirebaseAuth.instance;
      // Listen to Firebase Auth state changes for better synchronization
      _firebaseAuth!.authStateChanges().listen((User? firebaseUser) {
        _handleFirebaseAuthStateChange(firebaseUser);
      });
    } catch (e) {
      // Firebase not available, continue without Firebase Auth integration
      _firebaseAuth = null;
    }
    
    // Schedule auth status check after build completes
    Future.microtask(() => _checkAuthStatus());
    return const AuthState();
  }

  /// Handle Firebase Auth state changes for synchronization
  void _handleFirebaseAuthStateChange(User? firebaseUser) {
    // Only update state if there's a mismatch between Firebase and current state
    if (firebaseUser == null && state.isAuthenticated) {
      // Firebase user signed out but we still think user is authenticated
      // This could happen if user signed out from another app instance
      state = const AuthState();
    } else if (firebaseUser != null && !state.isAuthenticated) {
      // Firebase user exists but we don't have authenticated state
      // This could happen after app restart with valid Firebase session
      _syncWithFirebaseUser(firebaseUser);
    }
  }

  /// Sync current state with Firebase user
  Future<void> _syncWithFirebaseUser(User firebaseUser) async {
    try {
      // Try to get Google user info to create complete state
      final googleUser = await _authService.getCurrentUser();
      if (googleUser != null) {
        state = AuthState(isAuthenticated: true, user: googleUser);
        // Kullanıcıyı Firestore'a kaydet
        ProjectShareService.registerCurrentUser().catchError((_) {});
      } else {
        // Create user model from Firebase user data
        final userModel = GoogleUserModel(
          id: firebaseUser.uid,
          email: firebaseUser.email ?? '',
          displayName: firebaseUser.displayName ?? '',
          photoUrl: firebaseUser.photoURL,
          signInTime: DateTime.now(),
        );
        state = AuthState(isAuthenticated: true, user: userModel);
      }
    } catch (e) {
      // If sync fails, maintain current state but log error
      state = state.copyWith(error: 'Sync error: $e');
    }
  }

  Future<void> _checkAuthStatus() async {
    state = state.copyWith(isLoading: true);
    
    try {
      // First check Firebase Auth state if available
      if (_firebaseAuth != null) {
        final firebaseUser = _firebaseAuth!.currentUser;
        if (firebaseUser != null) {
          // Firebase user exists, try to sync with Google Sign-In
          final googleUser = await _authService.signInSilently();
          if (googleUser != null) {
            // Both Firebase and Google are authenticated
            state = AuthState(isAuthenticated: true, user: googleUser);
            return;
          } else {
            // Firebase authenticated but Google Sign-In failed
            // Create user from Firebase data and try to refresh Google tokens
            await _syncWithFirebaseUser(firebaseUser);
            return;
          }
        }
      }
      
      // No Firebase user or Firebase not available, try Google Sign-In
      final user = await _authService.signInSilently();
      if (user != null) {
        state = AuthState(isAuthenticated: true, user: user);
      } else {
        state = const AuthState();
      }
    } catch (e) {
      state = AuthState(error: e.toString());
    }
  }

  Future<void> signIn() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      final user = await _authService.signIn();
      if (user != null) {
        final token = await _authService.getAccessToken();
        if (token != null) {
          await _secureStorage.saveAuthToken(token);
          await _secureStorage.saveUserId(user.id);
        }
        
        // Verify Firebase Auth synchronization
        if (_firebaseAuth != null) {
          final firebaseUser = _firebaseAuth!.currentUser;
          if (firebaseUser == null) {
            // Firebase Auth should be synchronized by GoogleAuthService
            // If not, there might be an issue with the integration
            state = state.copyWith(error: 'Firebase Auth synchronization failed');
            return;
          }
        }
        
        state = AuthState(isAuthenticated: true, user: user);
        
        // Kullanıcıyı Firestore'a kaydet (paylaşım sistemi için aranabilir olsun)
        ProjectShareService.registerCurrentUser().catchError((_) {});
        
        // Takım işbirliği sistemi için kullanıcıyı kaydet
        try {
          await _teamAuthService.registerUserForTeamCollaboration(user);
          await _teamAuthService.startUserSession(user.id);
        } catch (e) {
          print('Takım işbirliği kaydı başarısız: $e');
        }
      } else {
        state = const AuthState();
      }
    } catch (e) {
      state = AuthState(error: e.toString());
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    
    try {
      // Takım işbirliği session'ını sonlandır
      final userId = _teamAuthService.getCurrentUserId();
      if (userId != null) {
        try {
          await _teamAuthService.endUserSession(userId);
        } catch (e) {
          print('Takım işbirliği session sonlandırılamadı: $e');
        }
      }
      
      await _authService.signOut();
      await _secureStorage.clearAll();
      
      // Verify both Google and Firebase are signed out
      if (_firebaseAuth != null) {
        final firebaseUser = _firebaseAuth!.currentUser;
        if (firebaseUser != null) {
          // Firebase user still exists, force sign out
          await _firebaseAuth!.signOut();
        }
      }
      
      state = const AuthState();
    } catch (e) {
      state = AuthState(error: e.toString());
    }
  }
}

/// Auth Provider (Riverpod 3.0)
final authProvider = NotifierProvider<AuthNotifier, AuthState>(() {
  return AuthNotifier();
});
