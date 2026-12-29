import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/database/migrations/database_migrations.dart';

void main() {
  group('DatabaseMigrations', () {
    test('registers sequential versions up to currentSchemaVersion', () {
      expect(DatabaseMigrations.currentSchemaVersion, 6);
      expect(DatabaseMigrations.registeredVersions, [2, 3, 4, 5, 6]);
    });
  });
}
