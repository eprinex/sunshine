/// Configuration constants for backup and restore operations
class BackupConfig {
  // Retry configuration
  static const int maxRetries = 3;
  static const Duration retryDelay = Duration(seconds: 2);

  // Debounce configuration
  static const Duration debounceDelay = Duration(seconds: 5);

  // Chunk upload/download configuration
  static const int chunkSize = 1024 * 1024; // 1MB
  static const int chunkThreshold = 5 * 1024 * 1024; // 5MB

  // Parallel operations configuration
  static const int maxParallelUploads = 3;
  static const int maxParallelDownloads = 3;

  // Image compression configuration
  static const int imageQuality = 85;

  // Storage quota configuration
  static const int maxStorageQuotaMB = 1024; // 1GB
  static const int maxFileSizeMB = 10; // 10MB per file

  // Firestore batch configuration
  static const int firestoreBatchSize = 500;

  // Backup version
  static const String backupVersion = '1.0';
}
