import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../../ledger/domain/stock_transaction.dart';
import '../seed_models.dart';

abstract interface class InventoryRepository {
  Stream<List<Crop>> watchCrops({bool includeArchived = false});

  Future<void> saveCrop(Crop crop);

  Stream<List<Seed>> watchSeeds({bool includeArchived = false});

  Stream<Seed?> watchSeedById(String seedId);

  Future<void> saveSeedWithCropName({
    required String seedId,
    required String cropName,
    required String varietyName,
    required StockUnitKind unitKind,
    WeightUnit defaultWeightUnit = WeightUnit.kilogram,
    required StockQuantity lowStockThreshold,
    String? notes,
  });

  Future<void> setSeedArchived(String seedId, {required bool archived});

  Stream<List<SeedLotWithBalance>> watchAllSeedLotsWithBalance({
    bool includeArchived = false,
  });

  Stream<List<SeedLotWithBalance>> watchSeedLotsWithBalanceForSeed(
    String seedId, {
    bool includeArchived = false,
  });

  Stream<SeedLotWithBalance?> watchSeedLotWithBalanceById(String seedLotId);

  Future<void> createSeedLot({
    required SeedLot lot,
    StockTransaction? openingTransaction,
  });
}
