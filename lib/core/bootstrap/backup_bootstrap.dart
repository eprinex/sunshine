import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/connectivity_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';

/// Firebase yedekleme altyapısını uygulama başlangıcında hazırlar.
class BackupBootstrap {
  BackupBootstrap._();

  static ConnectivityService? connectivityService;
  static StreamSubscription<User?>? _authSubscription;
  static final _BackupLifecycleObserver _lifecycle = _BackupLifecycleObserver();

  static Future<void> initialize() async {
    if (!AppBootstrap.firebaseReady) return;

    final prefs = await SharedPreferences.getInstance();
    final offlineQueue = OfflineQueueManager(prefs);
    connectivityService = ConnectivityService(offlineQueue: offlineQueue);
    await connectivityService!.initialize();
    await BackupService.getInstance();

    WidgetsBinding.instance.removeObserver(_lifecycle);
    WidgetsBinding.instance.addObserver(_lifecycle);
    await _authSubscription?.cancel();
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) return;
      unawaited(BackupService.getInstance().then((service) => service.flushNow()));
    });
  }
}

class _BackupLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.detached) {
      return;
    }
    unawaited(
      BackupService.getInstance().then((service) => service.flushPending()),
    );
  }
}
