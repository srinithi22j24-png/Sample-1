import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/repository_providers.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../alerts/domain/usecases/filter_alert_lots_usecase.dart';
import '../../../dashboard/domain/usecases/compute_stock_totals_usecase.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';
import '../../domain/seed_models.dart';
import '../../domain/usecases/archive_seed_usecase.dart';
import '../../domain/usecases/build_inventory_summaries_usecase.dart';
import '../../domain/usecases/create_seed_lot_usecase.dart';
import '../../domain/usecases/save_seed_usecase.dart';

// --- Use-case providers ---

final saveSeedUseCaseProvider = Provider<SaveSeedUseCase>((ref) {
  return SaveSeedUseCase(ref.watch(inventoryRepositoryProvider));
});

final createSeedLotUseCaseProvider = Provider<CreateSeedLotUseCase>((ref) {
  return CreateSeedLotUseCase(ref.watch(inventoryRepositoryProvider));
});

final archiveSeedUseCaseProvider = Provider<ArchiveSeedUseCase>((ref) {
  return ArchiveSeedUseCase(ref.watch(inventoryRepositoryProvider));
});

final buildInventorySummariesUseCaseProvider =
    Provider<BuildInventorySummariesUseCase>((ref) {
  return const BuildInventorySummariesUseCase();
});

final computeStockTotalsUseCaseProvider =
    Provider<ComputeStockTotalsUseCase>((ref) {
  return const ComputeStockTotalsUseCase();
});

final filterAlertLotsUseCaseProvider =
    Provider<FilterAlertLotsUseCase>((ref) {
  return const FilterAlertLotsUseCase();
});

// --- Read-only stream & derived state providers ---

final cropsStreamProvider = StreamProvider<List<Crop>>((ref) {
  final showArchived = ref.watch(
    settingsControllerProvider.select((s) => s.showArchived),
  );
  return ref
      .watch(inventoryRepositoryProvider)
      .watchCrops(includeArchived: showArchived);
});

final seedsStreamProvider = StreamProvider<List<Seed>>((ref) {
  final showArchived = ref.watch(
    settingsControllerProvider.select((s) => s.showArchived),
  );
  return ref
      .watch(inventoryRepositoryProvider)
      .watchSeeds(includeArchived: showArchived);
});

final allSeedLotsStreamProvider =
    StreamProvider<List<SeedLotWithBalance>>((ref) {
  final showArchived = ref.watch(
    settingsControllerProvider.select((s) => s.showArchived),
  );
  return ref
      .watch(inventoryRepositoryProvider)
      .watchAllSeedLotsWithBalance(includeArchived: showArchived);
});

final seedByIdProvider = StreamProvider.family<Seed?, String>((ref, seedId) {
  return ref.watch(inventoryRepositoryProvider).watchSeedById(seedId);
});

final seedLotsForSeedProvider =
    StreamProvider.family<List<SeedLotWithBalance>, String>((ref, seedId) {
  final showArchived = ref.watch(
    settingsControllerProvider.select((s) => s.showArchived),
  );
  return ref.watch(inventoryRepositoryProvider).watchSeedLotsWithBalanceForSeed(
        seedId,
        includeArchived: showArchived,
      );
});

final seedLotByIdProvider =
    StreamProvider.family<SeedLotWithBalance?, String>((ref, seedLotId) {
  return ref
      .watch(inventoryRepositoryProvider)
      .watchSeedLotWithBalanceById(seedLotId);
});

final inventorySearchQueryProvider = StateProvider<String>((ref) => '');

final inventorySummariesProvider =
    Provider<AsyncValue<List<SeedInventorySummary>>>((ref) {
  final seedsAsync = ref.watch(seedsStreamProvider);
  final lotsAsync = ref.watch(allSeedLotsStreamProvider);
  final query = ref.watch(inventorySearchQueryProvider);
  final expiryWarningDays = ref.watch(
    settingsControllerProvider.select((s) => s.expiryWarningDays),
  );
  final useCase = ref.watch(buildInventorySummariesUseCaseProvider);

  return seedsAsync.whenData(
    (seeds) => useCase(
      seeds: seeds,
      lots: lotsAsync.valueOrNull ?? const [],
      expiryWarningDays: expiryWarningDays,
      query: query,
    ),
  );
});

final stockBalanceTotalsProvider = Provider<StockBalanceTotals?>((ref) {
  final lotsAsync = ref.watch(allSeedLotsStreamProvider);
  final useCase = ref.watch(computeStockTotalsUseCaseProvider);
  return lotsAsync.maybeWhen(
    data: useCase.call,
    orElse: () => null,
  );
});

final alertLotsProvider = Provider<AsyncValue<List<AlertLotItem>>>((ref) {
  final lotsAsync = ref.watch(allSeedLotsStreamProvider);
  final expiryWarningDays = ref.watch(
    settingsControllerProvider.select((s) => s.expiryWarningDays),
  );
  final useCase = ref.watch(filterAlertLotsUseCaseProvider);
  return lotsAsync.whenData(
    (lots) => useCase(
      lots: lots,
      warningWindowDays: expiryWarningDays,
    ),
  );
});
