import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/core/router/app_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/theme/theme_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase başlatma
  // Not: google-services.json (Android) ve GoogleService-Info.plist (iOS)
  // dosyalarınızın doğru yerlerde olduğundan emin olun.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase başlatma hatası: $e');
  }

  // System UI Overlay Style - Status bar rengi
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const ProviderScope(child: AppRoot()));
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
