import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/seed_stock_dao.dart';
import 'migrations/database_migrations.dart';
import 'tables/crops_table.dart';
import 'tables/seed_lots_table.dart';
import 'tables/seeds_table.dart';
import 'tables/stock_transactions_table.dart';
import 'tables/storage_locations_table.dart';
import 'tables/suppliers_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Crops,
    Seeds,
    Suppliers,
    StorageLocations,
    SeedLots,
    StockTransactions,
  ],
  daos: [
    SeedStockDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => DatabaseMigrations.currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await DatabaseMigrations.installAuditLog(m.database);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await DatabaseMigrations.run(m, from, to);
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          if (details.wasCreated || details.hadUpgrade) {
            final violations =
                await customSelect('PRAGMA foreign_key_check').get();
            if (violations.isNotEmpty) {
              throw StateError(
                'Database foreign key integrity check failed: '
                '${violations.length} violation(s) detected.',
              );
            }
          }
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'seed_stock_register');
  }
}
