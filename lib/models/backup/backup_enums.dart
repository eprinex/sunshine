/// Enum definitions for backup system
library;

enum BackupType { full, delta }

enum DataType { project, task, annotation, photo, preferences }

enum ChangeType { created, updated, deleted }

enum OperationType { backup, delete }

enum BackupErrorType {
  networkError,
  authenticationError,
  permissionError,
  quotaExceeded,
  fileNotFound,
  corruptedData,
  versionMismatch,
  unknown,
}
