import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/auth/google_auth_service.dart';
import 'package:sunshine_life_hub/features/auth/secure_storage_service.dart';
import 'package:sunshine_life_hub/features/auth/models/google_user_model.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';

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
  FirebaseAuth? _firebaseAuth;

  @override
  AuthState build() {
    _authService = GoogleAuthService();
    _secureStorage = SecureStorageService();
    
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

  Future<void> _persistProfile(GoogleUserModel? googleUser) async {
    if (googleUser != null && googleUser.displayName.isNotEmpty) {
      await UserProfileService.syncProviderProfile(
        displayName: googleUser.displayName,
        photoUrl: googleUser.photoUrl,
      );
      return;
    }
    await ProjectShareService.registerCurrentUser();
  }

  /// Sync current state with Firebase user
  Future<void> _syncWithFirebaseUser(User firebaseUser) async {
    try {
      // Try to get Google user info to create complete state
      final googleUser = await _authService.getCurrentUser();
      if (googleUser != null) {
        state = AuthState(isAuthenticated: true, user: googleUser);
        _persistProfile(googleUser).catchError((_) {});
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
        _persistProfile(null).catchError((_) {});
      }
    } catch (e) {
      // If sync fails, maintain current state but log error
      state = state.copyWith(error: 'Sync error: $e');
    }
  }

  Future<void> _checkAuthStatus() async {
    state = state.copyWith(isLoading: true);
    
    try {
      // Firebase Auth persistently stores the session — check it first.
      if (_firebaseAuth != null) {
        final firebaseUser = _firebaseAuth!.currentUser;
        if (firebaseUser != null) {
          // Firebase has a valid session. Build the user model directly.
          // Try Google silent sign-in for fresh profile data, but don't
          // block on it — Firebase session is sufficient to be authenticated.
          final googleUser = await _authService.signInSilently().catchError((_) => null);
          if (googleUser != null) {
            state = AuthState(isAuthenticated: true, user: googleUser);
            _persistProfile(googleUser).catchError((_) {});
          } else {
            // Firebase session valid but Google silent sign-in unavailable.
            // Reconstruct user from Firebase data (no re-login needed).
            final userModel = GoogleUserModel(
              id: firebaseUser.uid,
              email: firebaseUser.email ?? '',
              displayName: firebaseUser.displayName ?? '',
              photoUrl: firebaseUser.photoURL,
              signInTime: DateTime.now(),
            );
            state = AuthState(isAuthenticated: true, user: userModel);
            _persistProfile(null).catchError((_) {});
          }
          return;
        }
      }
      
      // No Firebase user, fall back to Google silent sign-in
      final user = await _authService.signInSilently();
      if (user != null) {
        state = AuthState(isAuthenticated: true, user: user);
        _persistProfile(user).catchError((_) {});
      } else {
        state = const AuthState();
      }
    } catch (e) {
      state = AuthState(error: e.toString());
    }
  }

  Future<void> syncFromFirebaseUser(User firebaseUser) async {
    await _syncWithFirebaseUser(firebaseUser);
  }

  /// Auth/Firestore profil güncellemesinden sonra yerel state'i yenile.
  Future<void> refreshCurrentUser() async {
    final firebaseUser = _firebaseAuth?.currentUser;
    if (firebaseUser == null) return;
    try {
      await firebaseUser.reload();
    } catch (_) {}
    final fresh = _firebaseAuth?.currentUser ?? firebaseUser;
    final current = state.user;
    if (current != null) {
      state = state.copyWith(
        user: current.copyWith(
          displayName: fresh.displayName ?? current.displayName,
          photoUrl: fresh.photoURL,
          email: fresh.email ?? current.email,
        ),
      );
    } else {
      await _syncWithFirebaseUser(fresh);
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
        _persistProfile(user).catchError((_) {});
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
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('backup_restore_checked');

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
