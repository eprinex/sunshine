import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/auth/services/backup_sync_gate.dart';

class PostLoginBackupGate {
  static Future<void> maybePrompt(BuildContext context) =>
      BackupSyncGate.maybePrompt(context);
}
