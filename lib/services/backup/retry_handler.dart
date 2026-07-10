import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/services/backup/exceptions/backup_exception.dart';
import 'package:sunshine_life_hub/services/backup/storage_error_utils.dart';

class RetryHandler {
  final int maxRetries;
  final Duration retryDelay;

  RetryHandler({
    this.maxRetries = 3,
    this.retryDelay = const Duration(seconds: 2),
  });

  /// Execute operation with retry logic
  Future<T> execute<T>({
    required Future<T> Function() operation,
    String? operationName,
  }) async {
    int attempts = 0;
    dynamic lastError;

    while (attempts < maxRetries) {
      try {
        return await operation();
      } catch (e) {
        lastError = e;
        attempts++;

        final errorType = _classifyError(e);

        // Don't retry for certain error types
        if (!_shouldRetry(errorType)) {
          throw BackupException(
            ErrorMessages.getMessageForType(errorType),
            errorType,
            e,
          );
        }

        // If max retries reached, throw
        if (attempts >= maxRetries) {
          throw BackupException(
            ErrorMessages.getMessageForType(errorType),
            errorType,
            e,
          );
        }

        // Wait before retry
        await Future.delayed(retryDelay);
      }
    }

    throw BackupException(
      ErrorMessages.unknownError,
      BackupErrorType.unknown,
      lastError,
    );
  }

  /// Execute operation with exponential backoff
  Future<T> executeWithBackoff<T>({
    required Future<T> Function() operation,
    String? operationName,
  }) async {
    int attempts = 0;
    dynamic lastError;

    while (attempts < maxRetries) {
      try {
        return await operation();
      } catch (e) {
        lastError = e;
        attempts++;

        final errorType = _classifyError(e);

        // Don't retry for certain error types
        if (!_shouldRetry(errorType)) {
          throw BackupException(
            ErrorMessages.getMessageForType(errorType),
            errorType,
            e,
          );
        }

        // If max retries reached, throw
        if (attempts >= maxRetries) {
          throw BackupException(
            ErrorMessages.getMessageForType(errorType),
            errorType,
            e,
          );
        }

        // Exponential backoff: 2s, 4s, 8s
        final backoffDelay = retryDelay * (1 << (attempts - 1));
        await Future.delayed(backoffDelay);
      }
    }

    throw BackupException(
      ErrorMessages.unknownError,
      BackupErrorType.unknown,
      lastError,
    );
  }

  /// Classify error type
  BackupErrorType _classifyError(dynamic error) {
    if (error is SocketException || error is HttpException) {
      return BackupErrorType.networkError;
    }

    if (error is FirebaseAuthException) {
      return BackupErrorType.authenticationError;
    }

    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return BackupErrorType.permissionError;
      }
      if (error.code == 'quota-exceeded' || error.code == 'resource-exhausted') {
        return BackupErrorType.quotaExceeded;
      }
      if (error.code == 'not-found' ||
          error.code == 'object-not-found' ||
          error.code == '-13010') {
        return BackupErrorType.fileNotFound;
      }
    }

    if (isBenignStorageError(error)) {
      return BackupErrorType.fileNotFound;
    }

    if (error is BackupException) {
      return error.type;
    }

    return BackupErrorType.unknown;
  }

  /// Determine if error should be retried
  bool _shouldRetry(BackupErrorType errorType) {
    switch (errorType) {
      case BackupErrorType.networkError:
        return true;
      case BackupErrorType.fileNotFound:
        return false;
      case BackupErrorType.unknown:
        return true;
      case BackupErrorType.authenticationError:
      case BackupErrorType.permissionError:
      case BackupErrorType.quotaExceeded:
      case BackupErrorType.corruptedData:
      case BackupErrorType.versionMismatch:
        return false;
    }
  }
}
