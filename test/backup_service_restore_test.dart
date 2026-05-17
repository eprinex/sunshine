import 'package:flutter_test/flutter_test.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/models/backup/backup_result.dart';
import 'package:sunshine_life_hub/models/backup/restore_result.dart';
import 'package:sunshine_life_hub/services/backup/exceptions/backup_exception.dart';

void main() {
  group('Backup models', () {
    group('RestoreResult', () {
      test('success factory sets counts', () {
        final result = RestoreResult.success(
          projectsRestored: 2,
          tasksRestored: 3,
          photosRestored: 4,
          annotationsRestored: 5,
          duration: const Duration(seconds: 1),
        );

        expect(result.success, true);
        expect(result.projectsRestored, 2);
        expect(result.tasksRestored, 3);
        expect(result.errorMessage, isNull);
      });

      test('failure factory clears counts', () {
        final result = RestoreResult.failure(
          'Test error',
          const Duration(milliseconds: 500),
        );

        expect(result.success, false);
        expect(result.projectsRestored, 0);
        expect(result.errorMessage, 'Test error');
      });
    });

    group('BackupException', () {
      test('formats message', () {
        final exception = BackupException(
          'User not authenticated',
          BackupErrorType.authenticationError,
        );

        expect(exception.message, 'User not authenticated');
        expect(
          exception.toString(),
          'BackupException: User not authenticated',
        );
      });
    });

    group('BackupResult', () {
      test('failure factory', () {
        final result = BackupResult.failure(
          'Network error',
          const Duration(seconds: 2),
        );

        expect(result.success, false);
        expect(result.metadata, isNull);
        expect(result.errorMessage, 'Network error');
      });
    });
  });
}
