import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/sync/backup_service.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService();
});
