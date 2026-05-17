import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';

/// Oturum gerektirmeyen rotalar (giriş ekranı + splash).
const Set<String> kAuthPublicRoutes = {
  '/splash',
  '/cloud-auth',
};

/// Eski giriş rotaları — oturum açıkken hub'a yönlendirilir.
const Set<String> kLegacyAuthRoutes = {
  '/auth',
  '/google-login',
};

/// Firebase oturumuna göre go_router redirect.
class AuthRouteGuard {
  AuthRouteGuard._();

  static String? redirect(BuildContext context, GoRouterState state) {
    final location = state.matchedLocation;

    if (!AppBootstrap.firebaseReady) {
      if (kAuthPublicRoutes.contains(location)) return null;
      return '/cloud-auth';
    }

    final loggedIn = FirebaseAuth.instance.currentUser != null;

    if (!loggedIn) {
      if (kAuthPublicRoutes.contains(location)) return null;
      if (kLegacyAuthRoutes.contains(location)) return '/cloud-auth';
      return '/cloud-auth';
    }

    if (kAuthPublicRoutes.contains(location) ||
        kLegacyAuthRoutes.contains(location)) {
      return '/';
    }

    return null;
  }
}

/// [FirebaseAuth.authStateChanges] ile router'ı yeniler (çıkışta anında yönlendirme).
class AuthRouterRefresh extends ChangeNotifier {
  AuthRouterRefresh() {
    if (AppBootstrap.firebaseReady) {
      _subscription = FirebaseAuth.instance.authStateChanges().listen((_) {
        notifyListeners();
      });
    }
  }

  StreamSubscription<User?>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
