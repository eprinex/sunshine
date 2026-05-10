import 'package:flutter_test/flutter_test.dart';
import 'package:sunshine_life_hub/features/sync/backup_service.dart';
import 'test_setup.dart';

void main() {
  setUpAll(() async {
    await TestSetup.setupFirebase();
  });

  group('BackupService Restore Models', () {
    group('RestoreResult', () {
      test('should create RestoreResult with all required fields', () {
        // Arrange & Act
        final result = RestoreResult(
          success: true,
          projects: [{'id': 'project1'}],
          tasks: [{'id': 'task1'}],
          imageIds: ['image1'],
          errors: [],
          timestamp: DateTime.now(),
          successCount: 1,
        );

        // Assert
        expect(result.success, true);
        expect(result.projects.length, 1);
        expect(result.tasks.length, 1);
        expect(result.imageIds.length, 1);
        expect(result.errors.isEmpty, true);
        expect(result.successCount, 1);
      });

      test('should create RestoreResult without optional successCount', () {
        // Arrange & Act
        final result = RestoreResult(
          success: false,
          projects: [],
          tasks: [],
          imageIds: [],
          errors: ['Test error'],
          timestamp: DateTime.now(),
        );

        // Assert
        expect(result.success, false);
        expect(result.projects.isEmpty, true);
        expect(result.tasks.isEmpty, true);
        expect(result.imageIds.isEmpty, true);
        expect(result.errors.length, 1);
        expect(result.successCount, null);
      });

      test('should handle multiple projects and tasks', () {
        // Arrange
        final projects = [
          {'id': 'project1', 'name': 'Project 1'},
          {'id': 'project2', 'name': 'Project 2'},
        ];
        final tasks = [
          {'id': 'task1', 'title': 'Task 1'},
          {'id': 'task2', 'title': 'Task 2'},
          {'id': 'task3', 'title': 'Task 3'},
        ];
        final imageIds = ['img1', 'img2'];
        final errors = ['Error 1', 'Error 2'];

        // Act
        final result = RestoreResult(
          success: false,
          projects: projects,
          tasks: tasks,
          imageIds: imageIds,
          errors: errors,
          timestamp: DateTime.now(),
          successCount: 3,
        );

        // Assert
        expect(result.projects.length, 2);
        expect(result.tasks.length, 3);
        expect(result.imageIds.length, 2);
        expect(result.errors.length, 2);
        expect(result.successCount, 3);
        expect(result.success, false);
      });
    });

    group('BackupException', () {
      test('should create exception with message', () {
        // Arrange & Act
        final exception = BackupException('Test error message');

        // Assert
        expect(exception.message, 'Test error message');
        expect(exception.toString(), 'BackupException: Test error message');
      });

      test('should create exception with different messages', () {
        // Arrange & Act
        final exception1 = BackupException('User not authenticated');
        final exception2 = BackupException('Network error occurred');
        final exception3 = BackupException('Download failed: timeout');

        // Assert
        expect(exception1.message, 'User not authenticated');
        expect(exception2.message, 'Network error occurred');
        expect(exception3.message, 'Download failed: timeout');
        
        expect(exception1.toString(), 'BackupException: User not authenticated');
        expect(exception2.toString(), 'BackupException: Network error occurred');
        expect(exception3.toString(), 'BackupException: Download failed: timeout');
      });
    });

    group('BackupResult', () {
      test('should create BackupResult with all fields', () {
        // Arrange & Act
        final result = BackupResult(
          success: true,
          totalItems: 10,
          successCount: 8,
          failCount: 2,
          errors: ['Error 1', 'Error 2'],
          timestamp: DateTime.now(),
        );

        // Assert
        expect(result.success, true);
        expect(result.totalItems, 10);
        expect(result.successCount, 8);
        expect(result.failCount, 2);
        expect(result.errors.length, 2);
        expect(result.timestamp, isA<DateTime>());
      });
    });
  });
}