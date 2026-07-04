import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';

/// Windows/Linux için Google + Firebase giriş yardımcısı.
/// signInWithProvider masaüstünde desteklenmediği için tarayıcı OAuth kullanılır.
abstract final class DesktopGoogleAuth {
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux);

  static GoogleSignIn createGoogleSignIn({List<String>? scopes}) {
    return GoogleSignIn(
      scopes: scopes ?? GoogleConfig.scopes,
      clientId: GoogleConfig.desktopClientId,
      serverClientId: GoogleConfig.firebaseWebClientId,
    );
  }

  static Future<User?> signInWithGoogle({
    List<String>? scopes,
  }) async {
    final googleSignIn = createGoogleSignIn(scopes: scopes);
    final account = await googleSignIn.signIn();
    if (account == null) return null;

    final googleAuth = await account.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCredential =
        await FirebaseAuth.instance.signInWithCredential(credential);
    return userCredential.user;
  }

  static Future<User?> currentFirebaseUser() async {
    return FirebaseAuth.instance.currentUser;
  }
}
