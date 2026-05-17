import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';

/// Ana menüye gelmeden önce bulut yedeği varsa geri yükleme sorar.
class PostLoginBackupGate {
  static Future<void> maybePrompt(BuildContext context) async {
    if (FirebaseAuth.instance.currentUser == null) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('backup_restore_checked') == true) return;

    try {
      final restoreService = RestoreService.getInstance();
      final hasBackup = await restoreService
          .hasCloudBackup()
          .timeout(const Duration(seconds: 15), onTimeout: () => false);

      if (!context.mounted) return;

      if (hasBackup) {
        final metadata = await restoreService.getBackupMetadata();
        if (metadata != null && context.mounted) {
          final shouldRestore = await FirstTimeBackupFoundDialog.show(
            context,
            metadata,
          );
          if (shouldRestore == true && context.mounted) {
            await restoreService.restoreAll(onProgress: (_) {});
          }
        }
      }
    } catch (_) {}

    await prefs.setBool('backup_restore_checked', true);
  }
}
