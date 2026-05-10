import 'backup_metadata.dart';

class BackupResult {
  final bool success;
  final BackupMetadata? metadata;
  final String? errorMessage;
  final Duration duration;

  BackupResult.success(this.metadata, this.duration)
      : success = true,
        errorMessage = null;

  BackupResult.failure(this.errorMessage, this.duration)
      : success = false,
        metadata = null;
}
