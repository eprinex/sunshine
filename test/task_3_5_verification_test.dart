import 'package:flutter_test/flutter_test.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';

void main() {
  group('Primary backup services', () {
    test('BackupService exposes core API', () {
      expect(BackupService.getInstance, isA<Function>());
    });

    test('RestoreService exposes core API', () {
      expect(RestoreService.getInstance, isA<Function>());
    });
  });
}
