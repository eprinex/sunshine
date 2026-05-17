import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';

/// Birincil Firebase [BackupService] (singleton).
final backupServiceFutureProvider = FutureProvider<BackupService>((ref) {
  return BackupService.getInstance();
});
