import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../../features/inventory/data/drift_inventory_repository.dart';
import '../../features/inventory/domain/repositories/inventory_repository.dart';
import '../../features/ledger/data/drift_ledger_repository.dart';
import '../../features/ledger/domain/repositories/ledger_repository.dart';
import '../../features/settings/data/drift_reference_directory_repository.dart';
import '../../features/settings/domain/repositories/reference_directory_repository.dart';

/// Composition root binding abstract domain repositories to Drift implementations.
/// Screens and use cases never import `core/database/` or `package:drift`.
final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return DriftInventoryRepository(ref.watch(seedStockDaoProvider));
});

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return DriftLedgerRepository(ref.watch(seedStockDaoProvider));
});

final referenceDirectoryRepositoryProvider =
    Provider<ReferenceDirectoryRepository>((ref) {
  return DriftReferenceDirectoryRepository(ref.watch(seedStockDaoProvider));
});
