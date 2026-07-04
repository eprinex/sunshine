import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../interfaces/cloud_interfaces.dart';
import 'auth_error_handler.dart';
import '../../auth/providers/auth_provider.dart' as auth_provider;
import 'package:sunshine_life_hub/core/auth/desktop_google_auth.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';

/// Zorunlu Google Authentication Guard
class AuthenticationGuard implements IAuthenticationService {
  static const List<String> _scopes = [
    'https://www.googleapis.com/auth/drive.file',
    'https://www.googleapis.com/auth/userinfo.email',
    'https://www.googleapis.com/auth/userinfo.profile',
  ];

  final GoogleSignIn _googleSignIn = DesktopGoogleAuth.isDesktop
      ? DesktopGoogleAuth.createGoogleSignIn(scopes: _scopes)
      : GoogleSignIn(
          scopes: _scopes,
          serverClientId: GoogleConfig.firebaseWebClientId,
        );

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  final StreamController<AuthState> _authStateController = StreamController<AuthState>.broadcast();
  final Ref? _ref; // Add Ref for accessing authProvider

  GoogleSignInAccount? _currentUser;
  AccessCredentials? _credentials;

  AuthenticationGuard({Ref? ref}) : _ref = ref {
    _initialize();
  }

  bool get _useFirebaseDesktopAuth => DesktopGoogleAuth.isDesktop;

  /// Initialization
  Future<void> _initialize() async {
    _googleSignIn.onCurrentUserChanged.listen((GoogleSignInAccount? account) {
      _currentUser = account;
      _updateAuthState();
    });

    // Uygulama başlangıcında mevcut kullanıcıyı kontrol et
    await _checkExistingAuth();
  }

  /// Mevcut kimlik doğrulamasını kontrol et
  Future<void> _checkExistingAuth() async {
    try {
      _authStateController.add(AuthState.loading);

      if (_useFirebaseDesktopAuth) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          _authStateController.add(AuthState.authenticated);
        } else {
          _authStateController.add(AuthState.unauthenticated);
        }
        return;
      }

      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        _currentUser = account;
        await _refreshCredentials();
        
        // Ensure Firebase Auth is also signed in
        try {
          if (FirebaseAuth.instance.currentUser == null && _credentials != null) {
            final credential = GoogleAuthProvider.credential(
              accessToken: _credentials!.accessToken.data,
              idToken: _credentials!.idToken,
            );
            await FirebaseAuth.instance.signInWithCredential(credential);
          }
        } catch (e) {
          print('Firebase silent sign-in error: $e');
        }
        
        _updateAuthState();
      } else {
        _authStateController.add(AuthState.unauthenticated);
      }
    } catch (e) {
      print('Silent sign-in error: $e');
      _authStateController.add(AuthState.unauthenticated);
    }
  }

  /// Auth state güncelleme
  void _updateAuthState() {
    if (_currentUser != null && _credentials != null) {
      _authStateController.add(AuthState.authenticated);
    } else {
      _authStateController.add(AuthState.unauthenticated);
    }
  }

  @override
  Future<bool> isAuthenticated() async {
    return _currentUser != null && 
           _credentials != null && 
           !_credentials!.accessToken.hasExpired;
  }

  @override
  Future<AuthResult> signInWithGoogle() async {
    if (_useFirebaseDesktopAuth) {
      return _signInWithGoogleDesktop();
    }

    try {
      _authStateController.add(AuthState.loading);

      // Retry mekanizması ile giriş yap
      final result = await AuthErrorHandler.withRetry(() async {
        final GoogleSignInAccount? account = await _googleSignIn.signIn();
        if (account == null) {
          throw const AuthError(
            type: AuthErrorType.userCancelled,
            message: 'Kullanıcı giriş işlemini iptal etti',
          );
        }

        _currentUser = account;
        
        // Google Drive API için credentials al
        final GoogleSignInAuthentication auth = await account.authentication;
        _credentials = AccessCredentials(
          AccessToken(
            'Bearer',
            auth.accessToken!,
            DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
          auth.idToken,
          _scopes,
        );

        // Token'ları güvenli depolama alanına kaydet
        await _storeCredentials();
        
        // Sign into Firebase Auth to ensure the session is created and persisted
        try {
          final credential = GoogleAuthProvider.credential(
            accessToken: auth.accessToken,
            idToken: auth.idToken,
          );
          await FirebaseAuth.instance.signInWithCredential(credential);
        } catch (e) {
          print('Firebase sign-in error during Google Auth: $e');
        }

        return account;
      });

      _updateAuthState();

      // FIX: Synchronize authProvider state after successful sign-in
      // This ensures SettingsScreen Account tab displays user profile correctly
      if (_ref != null) {
        try {
          await _ref.read(auth_provider.authProvider.notifier).signIn();
        } catch (e) {
          // Log error but don't fail the sign-in process
          print('Failed to sync authProvider: $e');
        }
      }

      return AuthResult(
        success: true,
        userId: result.id,
        userInfo: {
          'email': result.email,
          'displayName': result.displayName,
          'photoUrl': result.photoUrl,
        },
      );
    } on AuthError catch (authError) {
      _authStateController.add(AuthState.unauthenticated);
      return AuthResult(
        success: false,
        error: AuthErrorHandler.getUserFriendlyMessage(authError),
      );
    } catch (e) {
      _authStateController.add(AuthState.unauthenticated);
      
      // Exception'a cast etmeye çalışma, direkt string olarak kullan
      String errorMessage;
      if (e is Exception) {
        final errorResult = AuthErrorResult.fromException(e);
        errorMessage = errorResult.userMessage;
      } else {
        errorMessage = 'Giriş hatası: ${e.toString()}';
      }
      
      return AuthResult(
        success: false,
        error: errorMessage,
      );
    }
  }

  Future<AuthResult> _signInWithGoogleDesktop() async {
    if (!GoogleConfig.isDesktopOAuthConfigured) {
      return AuthResult(
        success: false,
        error: GoogleConfig.desktopOAuthSetupHint,
      );
    }

    try {
      _authStateController.add(AuthState.loading);

      final user = await DesktopGoogleAuth.signInWithGoogle(scopes: _scopes);
      if (user == null) {
        _authStateController.add(AuthState.unauthenticated);
        return const AuthResult(success: false, error: 'Giriş iptal edildi');
      }

      _authStateController.add(AuthState.authenticated);

      if (_ref != null) {
        try {
          await _ref.read(auth_provider.authProvider.notifier).syncFromFirebaseUser(user);
        } catch (e) {
          print('Failed to sync authProvider: $e');
        }
      }

      return AuthResult(
        success: true,
        userId: user.uid,
        userInfo: {
          'email': user.email,
          'displayName': user.displayName,
          'photoUrl': user.photoURL,
        },
      );
    } on FirebaseAuthException catch (e) {
      _authStateController.add(AuthState.unauthenticated);
      return AuthResult(
        success: false,
        error: e.message ?? 'Firebase giriş hatası',
      );
    } catch (e) {
      _authStateController.add(AuthState.unauthenticated);
      final msg = e.toString();
      if (msg.contains('redirect_uri_mismatch')) {
        return AuthResult(
          success: false,
          error:
              'OAuth redirect hatası. Web client yerine Desktop app OAuth istemcisi '
              'oluşturup google_config.dart → desktopClientId alanına yapıştırın.\n\n'
              'Beklenen redirect: ${GoogleConfig.desktopRedirectUri}\n'
              '(Desktop istemcisinde redirect URI eklemeniz gerekmez)',
        );
      }
      return AuthResult(
        success: false,
        error: 'Giriş hatası: $msg',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      if (_useFirebaseDesktopAuth) {
        await FirebaseAuth.instance.signOut();
        await _clearStoredCredentials();
        _currentUser = null;
        _credentials = null;
        _authStateController.add(AuthState.unauthenticated);
        return;
      }

      await _googleSignIn.signOut();
      await _clearStoredCredentials();
      _currentUser = null;
      _credentials = null;
      _authStateController.add(AuthState.unauthenticated);
    } catch (e) {
      // Hata durumunda da çıkış yap
      _currentUser = null;
      _credentials = null;
      _authStateController.add(AuthState.unauthenticated);
    }
  }

  @override
  Future<bool> refreshToken() async {
    try {
      if (_currentUser == null) return false;

      return await AuthErrorHandler.withRetry(() async {
        final GoogleSignInAuthentication auth = await _currentUser!.authentication;
        
        _credentials = AccessCredentials(
          AccessToken(
            'Bearer',
            auth.accessToken!,
            DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
          auth.idToken,
          _scopes,
        );

        await _storeCredentials();
        _updateAuthState();
        
        return true;
      });
    } on AuthError {
      return false;
    } catch (e) {
      return false;
    }
  }

  @override
  Stream<AuthState> get authStateChanges => _authStateController.stream;

  @override
  String? get currentUserId => _currentUser?.id;

  /// Google Drive API için credentials
  AccessCredentials? get credentials => _credentials;

  /// Mevcut kullanıcı bilgileri
  GoogleSignInAccount? get currentUser => _currentUser;

  /// Credentials'ları güvenli depolamaya kaydet
  Future<void> _storeCredentials() async {
    if (_credentials == null) return;

    await _secureStorage.write(
      key: 'google_access_token',
      value: _credentials!.accessToken.data,
    );
    
    if (_credentials!.refreshToken != null) {
      await _secureStorage.write(
        key: 'google_refresh_token',
        value: _credentials!.refreshToken!,
      );
    }

    await _secureStorage.write(
      key: 'google_token_expiry',
      value: _credentials!.accessToken.expiry.toIso8601String(),
    );
  }

  /// Depolanmış credentials'ları yükle
  Future<void> _loadStoredCredentials() async {
    try {
      final accessToken = await _secureStorage.read(key: 'google_access_token');
      final refreshToken = await _secureStorage.read(key: 'google_refresh_token');
      final expiryStr = await _secureStorage.read(key: 'google_token_expiry');

      if (accessToken != null && expiryStr != null) {
        final expiry = DateTime.parse(expiryStr);
        
        _credentials = AccessCredentials(
          AccessToken('Bearer', accessToken, expiry),
          refreshToken,
          _scopes,
        );
      }
    } catch (e) {
      // Hata durumunda credentials'ları temizle
      await _clearStoredCredentials();
    }
  }

  /// Credentials'ları yenile
  Future<void> _refreshCredentials() async {
    await _loadStoredCredentials();
    
    // Token süresi dolmuşsa yenile
    if (_credentials?.accessToken.hasExpired == true) {
      await refreshToken();
    }
  }

  /// Depolanmış credentials'ları temizle
  Future<void> _clearStoredCredentials() async {
    await _secureStorage.delete(key: 'google_access_token');
    await _secureStorage.delete(key: 'google_refresh_token');
    await _secureStorage.delete(key: 'google_token_expiry');
  }

  /// Dispose
  void dispose() {
    _authStateController.close();
  }
}

/// Authentication Guard Provider
final authenticationGuardProvider = Provider<AuthenticationGuard>((ref) {
  ref.keepAlive(); // Singleton - uygulama boyunca aynı instance
  final guard = AuthenticationGuard(ref: ref);
  ref.onDispose(() => guard.dispose());
  return guard;
});

/// Authentication State Provider
final authStateProvider = StreamProvider<AuthState>((ref) {
  final guard = ref.watch(authenticationGuardProvider);
  return guard.authStateChanges;
});

/// Current User Provider
final currentUserProvider = Provider<GoogleSignInAccount?>((ref) {
  final guard = ref.watch(authenticationGuardProvider);
  return guard.currentUser;
});