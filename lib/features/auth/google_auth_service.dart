import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/core/auth/desktop_google_auth.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';
import 'package:sunshine_life_hub/features/auth/models/google_user_model.dart';
import 'package:sunshine_life_hub/features/auth/secure_storage_service.dart';

/// Google Authentication Service
///
/// Handles Google OAuth 2.0 authentication flow with Firebase Auth integration
class GoogleAuthService {
  late final GoogleSignIn _googleSignIn;
  late final SecureStorageService _secureStorage;
  FirebaseAuth? _firebaseAuth;

  // Web client ID from google-services.json (client_type: 3)
  static const String _webClientId =
      '869609126212-p0kct7ncgfe9ugvfejk4vb2e67qtte24.apps.googleusercontent.com';

  GoogleAuthService() {
    _secureStorage = SecureStorageService();
    _googleSignIn = DesktopGoogleAuth.isDesktop
        ? DesktopGoogleAuth.createGoogleSignIn(scopes: GoogleConfig.scopes)
        : GoogleSignIn(
            scopes: GoogleConfig.scopes,
            serverClientId: _webClientId,
          );
    
    // Initialize Firebase Auth if Firebase is available
    try {
      _firebaseAuth = FirebaseAuth.instance;
    } catch (e) {
      // Firebase not initialized, will work without Firebase Auth integration
      _firebaseAuth = null;
    }
  }

  bool get _isDesktopAuth => DesktopGoogleAuth.isDesktop;

  Future<GoogleUserModel?> _signInWithFirebaseProvider() async {
    final user = await DesktopGoogleAuth.signInWithGoogle(
      scopes: GoogleConfig.scopes,
    );
    if (user == null) return null;
    await _secureStorage.saveUserId(user.uid);
    return GoogleUserModel(
      id: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? '',
      photoUrl: user.photoURL,
      signInTime: DateTime.now(),
    );
  }

  /// Sign in with Google
  Future<GoogleUserModel?> signIn() async {
    try {
      if (_isDesktopAuth) {
        return await _signInWithFirebaseProvider();
      }

      final account = await _googleSignIn.signIn();
      if (account == null) {
        // User cancelled the sign-in
        return null;
      }

      // Get Google authentication credentials
      final googleAuth = await account.authentication;
      
      // Store tokens securely
      if (googleAuth.accessToken != null) {
        await _secureStorage.saveAuthToken(googleAuth.accessToken!);
      }
      if (googleAuth.idToken != null) {
        await _secureStorage.saveRefreshToken(googleAuth.idToken!);
      }
      await _secureStorage.saveUserId(account.id);
      
      // Create Firebase credential from Google credentials
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with Google credentials (if Firebase is available)
      if (_firebaseAuth != null) {
        await _firebaseAuth!.signInWithCredential(credential);
      }

      return GoogleUserModel(
        id: account.id,
        email: account.email,
        displayName: account.displayName ?? '',
        photoUrl: account.photoUrl,
        signInTime: DateTime.now(),
      );
    } catch (e) {
      throw GoogleAuthException('Sign in failed: $e');
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      if (_isDesktopAuth && _firebaseAuth != null) {
        await _firebaseAuth!.signOut();
        await _secureStorage.clearAll();
        return;
      }

      // Sign out from both Google and Firebase
      final futures = <Future>[_googleSignIn.signOut()];
      if (_firebaseAuth != null) {
        futures.add(_firebaseAuth!.signOut());
      }
      await Future.wait(futures);
      
      // Clear stored tokens
      await _secureStorage.clearAll();
    } catch (e) {
      throw GoogleAuthException('Sign out failed: $e');
    }
  }

  /// Check if user is signed in
  Future<bool> isSignedIn() async {
    if (_isDesktopAuth && _firebaseAuth != null) {
      return _firebaseAuth!.currentUser != null;
    }

    // Check both Google Sign-In and Firebase Auth status
    final googleSignedIn = await _googleSignIn.isSignedIn();
    final firebaseUser = _firebaseAuth?.currentUser;
    return googleSignedIn && (_firebaseAuth == null || firebaseUser != null);
  }

  /// Get current user
  Future<GoogleUserModel?> getCurrentUser() async {
    try {
      if (_isDesktopAuth && _firebaseAuth?.currentUser != null) {
        final user = _firebaseAuth!.currentUser!;
        return GoogleUserModel(
          id: user.uid,
          email: user.email ?? '',
          displayName: user.displayName ?? '',
          photoUrl: user.photoURL,
          signInTime: DateTime.now(),
        );
      }

      final account = _googleSignIn.currentUser;
      if (account == null) {
        return null;
      }

      return GoogleUserModel(
        id: account.id,
        email: account.email,
        displayName: account.displayName ?? '',
        photoUrl: account.photoUrl,
        signInTime: DateTime.now(),
      );
    } catch (e) {
      throw GoogleAuthException('Failed to get current user: $e');
    }
  }

  /// Get access token for API calls
  Future<String?> getAccessToken() async {
    try {
      final account = _googleSignIn.currentUser;
      if (account == null) {
        // Try to get stored token
        return await _secureStorage.getAuthToken();
      }

      final auth = await account.authentication;
      
      // Update stored token if we got a fresh one
      if (auth.accessToken != null) {
        await _secureStorage.saveAuthToken(auth.accessToken!);
      }
      
      return auth.accessToken;
    } catch (e) {
      throw GoogleAuthException('Failed to get access token: $e');
    }
  }
  
  /// Refresh tokens if needed
  Future<bool> refreshTokens() async {
    try {
      final account = _googleSignIn.currentUser;
      if (account == null) {
        return false;
      }
      
      // Force refresh of authentication tokens
      final auth = await account.authentication;
      
      // Update stored tokens
      if (auth.accessToken != null) {
        await _secureStorage.saveAuthToken(auth.accessToken!);
      }
      if (auth.idToken != null) {
        await _secureStorage.saveRefreshToken(auth.idToken!);
      }
      
      // Update Firebase Auth if available
      if (_firebaseAuth != null) {
        final credential = GoogleAuthProvider.credential(
          accessToken: auth.accessToken,
          idToken: auth.idToken,
        );
        await _firebaseAuth!.signInWithCredential(credential);
      }
      
      return true;
    } catch (e) {
      throw GoogleAuthException('Failed to refresh tokens: $e');
    }
  }

  /// Silent sign in (auto sign-in if previously signed in)
  Future<GoogleUserModel?> signInSilently() async {
    try {
      if (_isDesktopAuth && _firebaseAuth?.currentUser != null) {
        return getCurrentUser();
      }

      // First check if we have stored tokens
      final storedUserId = await _secureStorage.getUserId();
      final storedAccessToken = await _secureStorage.getAuthToken();
      final storedIdToken = await _secureStorage.getRefreshToken();
      
      // If we have stored tokens, try to use them
      if (storedUserId != null && storedAccessToken != null && storedIdToken != null) {
        // Try to restore Firebase Auth session if available
        if (_firebaseAuth != null) {
          final firebaseUser = _firebaseAuth!.currentUser;
          if (firebaseUser == null) {
            // Try to sign in to Firebase with stored tokens
            try {
              final credential = GoogleAuthProvider.credential(
                accessToken: storedAccessToken,
                idToken: storedIdToken,
              );
              await _firebaseAuth!.signInWithCredential(credential);
            } catch (e) {
              // Stored tokens might be expired, clear them and try Google silent sign-in
              await _secureStorage.clearAll();
              return await _tryGoogleSilentSignIn();
            }
          }
        }
        
        // Try Google silent sign-in to get fresh user data
        final account = await _googleSignIn.signInSilently();
        if (account != null) {
          // Refresh tokens if needed
          final googleAuth = await account.authentication;
          if (googleAuth.accessToken != null && googleAuth.accessToken != storedAccessToken) {
            await _secureStorage.saveAuthToken(googleAuth.accessToken!);
          }
          if (googleAuth.idToken != null && googleAuth.idToken != storedIdToken) {
            await _secureStorage.saveRefreshToken(googleAuth.idToken!);
          }
          
          return GoogleUserModel(
            id: account.id,
            email: account.email,
            displayName: account.displayName ?? '',
            photoUrl: account.photoUrl,
            signInTime: DateTime.now(),
          );
        } else {
          // Google silent sign-in failed, but we have stored tokens
          // Try to create user model from stored data
          return await _createUserFromStoredData(storedUserId);
        }
      }
      
      // No stored tokens, try Google silent sign-in
      return await _tryGoogleSilentSignIn();
    } catch (e) {
      // Silent sign-in failed, user needs to sign in manually
      return null;
    }
  }
  
  /// Helper method for Google silent sign-in
  Future<GoogleUserModel?> _tryGoogleSilentSignIn() async {
    try {
      // First check if Firebase user exists
      final firebaseUser = _firebaseAuth?.currentUser;
      
      // Try Google silent sign-in
      final account = await _googleSignIn.signInSilently();
      
      if (account != null) {
        // Store tokens from successful sign-in
        final googleAuth = await account.authentication;
        if (googleAuth.accessToken != null) {
          await _secureStorage.saveAuthToken(googleAuth.accessToken!);
        }
        if (googleAuth.idToken != null) {
          await _secureStorage.saveRefreshToken(googleAuth.idToken!);
        }
        await _secureStorage.saveUserId(account.id);
        
        // If Google sign-in successful but no Firebase user, sync credentials
        if (_firebaseAuth != null && firebaseUser == null) {
          final credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          await _firebaseAuth!.signInWithCredential(credential);
        }
        
        return GoogleUserModel(
          id: account.id,
          email: account.email,
          displayName: account.displayName ?? '',
          photoUrl: account.photoUrl,
          signInTime: DateTime.now(),
        );
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }
  
  /// Helper method to create user model from stored data
  Future<GoogleUserModel?> _createUserFromStoredData(String userId) async {
    try {
      // Check if Firebase user exists
      final firebaseUser = _firebaseAuth?.currentUser;
      if (firebaseUser != null) {
        return GoogleUserModel(
          id: userId,
          email: firebaseUser.email ?? '',
          displayName: firebaseUser.displayName ?? '',
          photoUrl: firebaseUser.photoURL,
          signInTime: DateTime.now(),
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

/// Google Authentication Exception
class GoogleAuthException implements Exception {
  final String message;

  GoogleAuthException(this.message);

  @override
  String toString() => 'GoogleAuthException: $message';
}
