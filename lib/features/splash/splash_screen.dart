import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/features/auth/services/account_access_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:sunshine_life_hub/services/backup/restore_signal.dart';
import 'package:sunshine_life_hub/services/home_widget/app_home_widget_service.dart';
import 'package:home_widget/home_widget.dart';

/// Kısa bootstrap kapısı — animasyon yok, hemen ana menü / giriş.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    // Auth persistence’ın yetişmesi için bir frame bekle.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    if (!AppBootstrap.firebaseReady) {
      context.go('/cloud-auth');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final onboardingCompleted =
        prefs.getBool('onboarding_completed') ?? false;

    if (!onboardingCompleted) {
      if (!mounted) return;
      context.go('/onboarding');
      return;
    }

    if (!mounted) return;
    final loggedIn = FirebaseAuth.instance.currentUser != null;

    if (!loggedIn) {
      context.go('/cloud-auth');
      return;
    }

    // teamIds custom claim'i Storage/RTDB kurallarında üyelik kanıtı;
    // açılışta token'ı yenile ki claim güncel olsun.
    try {
      await FirebaseAuth.instance.currentUser?.getIdToken(true);
    } catch (_) {}

    final active = await AccountAccessService.ensureActive();
    if (!mounted) return;
    if (!active) {
      context.go('/cloud-auth');
      return;
    }

    final hasRestoredBefore =
        prefs.getBool('backup_restore_checked') ?? false;

    if (!hasRestoredBefore) {
      try {
        final restoreService = RestoreService.getInstance();
        final hasBackup = await restoreService.hasCloudBackup().timeout(
          const Duration(seconds: 15),
          onTimeout: () => false,
        );

        if (hasBackup && mounted) {
          final metadata = await restoreService.getBackupMetadata();
          if (metadata != null) {
            final shouldRestore = await FirstTimeBackupFoundDialog.show(
              context,
              metadata,
            );

            if (shouldRestore == true) {
              await restoreService.restoreAll(onProgress: (_) {});
              RestoreSignal.notifyDataRestored();
            }
          }
        }
      } catch (_) {}
      await prefs.setBool('backup_restore_checked', true);
    }

    if (!mounted) return;
    // Home-widget deep link wins over the default hub landing.
    // Race: widget listener may still be resolving — also probe the plugin.
    var widgetRoute = AppHomeWidgetService.consumePendingRoute();
    if (widgetRoute == null) {
      try {
        final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
        widgetRoute = AppHomeWidgetService.routeFromUri(uri);
      } catch (_) {}
    }
    if (!mounted) return;
    context.go(widgetRoute ?? '/');
  }

  @override
  Widget build(BuildContext context) {
    // Animasyon yok — kısa bootstrap sırasında boş yüzey.
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const SizedBox.expand(),
    );
  }
}
