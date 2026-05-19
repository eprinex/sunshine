import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';

class BackupSyncGate {
  static String _ackKey(String uid) => 'backup_ack_${uid}_v1';

  static Future<void> maybePrompt(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final restoreService = RestoreService.getInstance();
      final cloudMeta = await restoreService
          .getBackupMetadata()
          .timeout(const Duration(seconds: 15), onTimeout: () => null);
      if (cloudMeta == null || !context.mounted) return;

      final local = await restoreService.getLocalSnapshot();
      if (!restoreService.shouldOfferCloudRestore(cloud: cloudMeta, local: local)) {
        await _acknowledge(user.uid, cloudMeta.timestamp.toIso8601String());
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final ack = prefs.getString(_ackKey(user.uid));
      if (ack == cloudMeta.timestamp.toIso8601String()) return;

      if (!context.mounted) return;
      final shouldRestore = await CloudBackupMismatchDialog.show(
        context,
        cloudMeta,
        local,
      );

      if (shouldRestore == true && context.mounted) {
        await restoreService.restoreAll(onProgress: (_) {});
      }

      await _acknowledge(user.uid, cloudMeta.timestamp.toIso8601String());
    } catch (_) {}
  }

  static Future<void> _acknowledge(String uid, String cloudTimestamp) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ackKey(uid), cloudTimestamp);
  }

  static Future<void> clearAck(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_ackKey(uid));
  }
}
