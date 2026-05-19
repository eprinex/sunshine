import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/core/bootstrap/backup_bootstrap.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/core/lifecycle/app_lifecycle_backup.dart';
import 'package:sunshine_life_hub/core/router/app_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/theme/theme_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:sunshine_life_hub/firebase_options.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    AppErrorReporter.installGlobalHandlers();

    // Firebase initialization
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      AppBootstrap.firebaseReady = true;
      await BackupBootstrap.initialize();
      // Kullanıcı zaten giriş yapmışsa Firestore'a kaydet (paylaşım için)
      ProjectShareService.registerCurrentUser().catchError((_) {});
    } catch (e) {
      debugPrint('Firebase initialization error: $e');
      AppBootstrap.firebaseReady = false;
      AppBootstrap.firebaseInitError = e.toString();
      AppErrorReporter.record(
        source: 'firebase_init',
        message: 'Firebase initialization failed',
        error: e,
        fatal: true,
      );
    }

    // System UI Overlay Style - Status bar color
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    runApp(
      const ProviderScope(
        child: AppLifecycleBackup(
          child: AppRoot(),
        ),
      ),
    );
  }, (error, stackTrace) {
    AppErrorReporter.captureZoneError(error, stackTrace);
  });
}

class AppRoot extends ConsumerWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeControllerProvider);
    final accent = ref.watch(accentControllerProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Sunshine Life Hub',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: AppTheme.light(seed: accent),
      darkTheme: AppTheme.dark(seed: accent),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
