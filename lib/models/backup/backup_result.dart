import 'backup_enums.dart';
import 'backup_metadata.dart';

class BackupResult {
  final bool success;
  final BackupMetadata? metadata;
  final String? errorMessage;
  final Duration duration;
  final BackupErrorType? errorType;

  BackupResult.success(this.metadata, this.duration)
      : success = true,
        errorMessage = null,
        errorType = null;

  BackupResult.failure(this.errorMessage, this.duration, {this.errorType})
      : success = false,
        metadata = null;
}
