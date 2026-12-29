import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'daos/seed_stock_dao.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final seedStockDaoProvider = Provider<SeedStockDao>((ref) {
  return ref.watch(appDatabaseProvider).seedStockDao;
});
