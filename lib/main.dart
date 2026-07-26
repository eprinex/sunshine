import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in_dartio/google_sign_in_dartio.dart';
import 'package:sunshine_life_hub/core/bootstrap/backup_bootstrap.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';
import 'package:sunshine_life_hub/core/router/app_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/theme/theme_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/auth/services/account_access_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_run_tracker.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/auth/services/post_login_backup_gate.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';
import 'package:sunshine_life_hub/services/notifications/push_notification_service.dart';
import 'package:sunshine_life_hub/services/notifications/chat_notification_listener.dart';
import 'package:sunshine_life_hub/services/notifications/notification_inbox.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_notification_scheduler.dart';
import 'package:sunshine_life_hub/services/updates/app_update_service.dart';
import 'package:sunshine_life_hub/features/documents/services/external_file_import_service.dart';
import 'package:sunshine_life_hub/services/home_widget/app_home_widget_service.dart';
import 'package:home_widget/home_widget.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:sunshine_life_hub/firebase_options.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      AppErrorReporter.installGlobalHandlers();

      if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
        if (GoogleConfig.isDesktopOAuthConfigured) {
          await GoogleSignInDart.register(
            clientId: GoogleConfig.desktopClientId,
            port: GoogleConfig.desktopOAuthPort,
          );
        } else {
          AppBootstrap.desktopOAuthMisconfigured = true;
          debugPrint(
            'Windows Google OAuth: desktopClientId ayarlanmamış. '
            '${GoogleConfig.desktopOAuthSetupHint}',
          );
        }
      }

      // Firebase initialization
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        AppBootstrap.firebaseReady = true;
        await BackupBootstrap.initialize();
        await PushNotificationService.initialize();
        await MealNotificationScheduler.ensureInitialized();
        ChatNotificationListener.instance.attach();
        await NotificationInbox.ensureLoaded();
        await AppUpdateService.instance.initialize();
        // Fresh install tespiti — yeniden yüklemede local veriyi temizle
        await PostLoginBackupGate.clearLocalDataOnFreshInstall();
        // Kullanıcı zaten giriş yapmışsa Firestore'a kaydet (paylaşım için)
        ProjectShareService.registerCurrentUser().catchError((_) => null);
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

      runApp(const ProviderScope(child: AppRoot()));
    },
    (error, stackTrace) {
      AppErrorReporter.captureZoneError(error, stackTrace);
    },
  );
}

class AppRoot extends ConsumerStatefulWidget {
  const AppRoot({super.key});

  @override
  ConsumerState<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends ConsumerState<AppRoot> with WidgetsBindingObserver {
  StreamSubscription<List<ExternalImportFile>>? _externalImportSubscription;
  StreamSubscription? _homeWidgetSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenForExternalFiles();
    unawaited(_initHomeWidget());
  }

  Future<void> _initHomeWidget() async {
    await AppHomeWidgetService.init();
    if (!mounted) return;
    try {
      final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
      _handleHomeWidgetUri(initial);
      _homeWidgetSubscription = HomeWidget.widgetClicked.listen(_handleHomeWidgetUri);
    } catch (e) {
      debugPrint('Home widget listener failed: $e');
    }
  }

  void _handleHomeWidgetUri(Uri? uri) {
    final route = AppHomeWidgetService.routeFromUri(uri);
    if (route == null || !mounted) return;
    // Persist so splash/auth can re-apply after they navigate to `/`.
    AppHomeWidgetService.rememberRoute(route);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final location = ref.read(routerProvider).routerDelegate.currentConfiguration.uri.path;
      // Splash / auth still own navigation; apply later via consumePendingRoute.
      if (location == '/splash' ||
          location == '/cloud-auth' ||
          location == '/onboarding') {
        return;
      }
      AppHomeWidgetService.consumePendingRoute();
      ref.read(routerProvider).go(route);
    });
  }

  Future<void> _listenForExternalFiles() async {
    _externalImportSubscription = ExternalFileImportService.instance.files
        .listen(
          (files) {
            if (!mounted || files.isEmpty) return;
            ref.read(routerProvider).go('/external-import', extra: files);
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('External import listener error: $error');
          },
        );
    await ExternalFileImportService.instance.start();
  }

  @override
  void dispose() {
    _externalImportSubscription?.cancel();
    _homeWidgetSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && AppBootstrap.firebaseReady) {
      unawaited(AccountAccessService.ensureActive());
    }
    if (state == AppLifecycleState.paused &&
        BackupRunTracker.instance.isRunning) {
      unawaited(
        BackupRunTracker.instance.updatePhase(
          'Yedekleme sürüyor — uygulamayı tamamen kapatmayın',
        ),
      );
    }
    // App leaving the foreground: flush any pending change immediately so a file
    // or measurement added within the last debounce window is not lost if the
    // process is killed while backgrounded.
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) &&
        AppBootstrap.firebaseReady) {
      unawaited(_flushPendingBackup());
    }
  }

  Future<void> _flushPendingBackup() async {
    try {
      final service = await BackupService.getInstance();
      await service.flushPendingBackup();
    } catch (error) {
      debugPrint('Pending backup flush failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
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
