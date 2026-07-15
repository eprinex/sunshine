import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 15 Temmuz'da uygulama açılışında anma ekranını günde bir kez gösterir.
class CommemoratePrompt {
  CommemoratePrompt._();

  static const _prefsKeyPrefix = 'commemorate_shown_';

  /// Yerel takvimde 15 Temmuz ise ve bugün henüz gösterilmediyse `/commemorate` açar.
  static Future<void> maybeShowOnceOnJuly15(BuildContext context) async {
    try {
      final now = DateTime.now();
      if (now.month != 7 || now.day != 15) return;

      final key = '$_prefsKeyPrefix${now.year}-${now.month}-${now.day}';
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) == true) return;

      await prefs.setBool(key, true);
      if (!context.mounted) return;
      context.push('/commemorate');
    } catch (e) {
      debugPrint('[CommemoratePrompt] $e');
    }
  }
}
