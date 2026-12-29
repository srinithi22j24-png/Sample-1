import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/seed_stock_dao.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../../ledger/domain/stock_transaction.dart';
import '../domain/repositories/inventory_repository.dart';
import '../domain/seed_models.dart';

class DriftInventoryRepository implements InventoryRepository {
  DriftInventoryRepository(this._dao);

  final SeedStockDao _dao;

  @override
  Stream<List<Crop>> watchCrops({bool includeArchived = false}) {
    return _dao
        .watchCrops(includeArchived: includeArchived)
        .map((rows) => rows.map(_mapCrop).toList());
  }

  @override
  Future<void> saveCrop(Crop crop) {
    final defaultUnitCode = crop.unitKind == StockUnitKind.packet
        ? 'packet'
        : crop.defaultWeightUnit.code;
    return _dao.upsertCrop(
      CropsCompanion(
        id: Value(crop.id),
        name: Value(crop.name.trim()),
        category: Value(crop.category),
        stockUnitKind: Value(crop.unitKind.code),
        defaultUnit: Value(defaultUnitCode),
        notes: Value(crop.notes),
        isArchived: Value(crop.isArchived),
        createdAt: Value(crop.createdAt),
        updatedAt: Value(crop.updatedAt),
      ),
    );
  }

  @override
  Stream<List<Seed>> watchSeeds({bool includeArchived = false}) {
    return _dao
        .watchSeedsWithCrop(includeArchived: includeArchived)
        .map((rows) => rows.map(_mapSeed).toList());
  }

  @override
  Stream<Seed?> watchSeedById(String seedId) {
    return _dao
        .watchSeedWithCropById(seedId)
        .map((row) => row == null ? null : _mapSeed(row));
  }

  @override
  Future<void> saveSeedWithCropName({
    required String seedId,
    required String cropName,
    required String varietyName,
    required StockUnitKind unitKind,
    WeightUnit defaultWeightUnit = WeightUnit.kilogram,
    required StockQuantity lowStockThreshold,
    String? notes,
  }) async {
    if (lowStockThreshold.kind != unitKind) {
      throw UnitMismatchException(unitKind, lowStockThreshold.kind);
    }

    final defaultUnitCode =
        unitKind == StockUnitKind.packet ? 'packet' : defaultWeightUnit.code;

    final crop = await _dao.ensureCrop(
      id: const Uuid().v4(),
      name: cropName,
      unitKind: unitKind,
      defaultUnit: defaultUnitCode,
    );

    final (thresholdGrams, thresholdPackets) = switch (lowStockThreshold) {
      WeightQuantity(:final grams) => (grams, null),
      PacketQuantity(:final packets) => (null, packets),
    };

    await _dao.upsertSeed(
      SeedsCompanion(
        id: Value(seedId),
        cropId: Value(crop.id),
        varietyName: Value(varietyName.trim()),
        stockUnitKind: Value(unitKind.code),
        defaultUnit: Value(defaultUnitCode),
        lowStockThresholdGrams: Value(thresholdGrams),
        lowStockThresholdPackets: Value(thresholdPackets),
        notes: Value(notes),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> setSeedArchived(String seedId, {required bool archived}) {
    return _dao.setSeedArchived(seedId, archived: archived);
  }

  @override
  Stream<List<SeedLotWithBalance>> watchAllSeedLotsWithBalance({
    bool includeArchived = false,
  }) {
    return _dao
        .watchSeedLotsWithBalance(includeArchived: includeArchived)
        .map((rows) => rows.map(_mapLotWithBalance).toList());
  }

  @override
  Stream<List<SeedLotWithBalance>> watchSeedLotsWithBalanceForSeed(
    String seedId, {
    bool includeArchived = false,
  }) {
    return _dao
        .watchSeedLotsWithBalance(
          seedId: seedId,
          includeArchived: includeArchived,
        )
        .map((rows) => rows.map(_mapLotWithBalance).toList());
  }

  @override
  Stream<SeedLotWithBalance?> watchSeedLotWithBalanceById(String seedLotId) {
    return _dao
        .watchSeedLotWithBalanceById(seedLotId)
        .map((row) => row == null ? null : _mapLotWithBalance(row));
  }

  @override
  Future<void> createSeedLot({
    required SeedLot lot,
    StockTransaction? openingTransaction,
  }) {
    StockTransactionsCompanion? openingCompanion;
    if (openingTransaction != null) {
      if (openingTransaction.unitKind != lot.unitKind) {
        throw UnitMismatchException(lot.unitKind, openingTransaction.unitKind);
      }
      final (gramsDelta, packetsDelta) =
          switch (openingTransaction.quantityDelta) {
        WeightQuantity(:final grams) => (grams, null),
        PacketQuantity(:final packets) => (null, packets),
      };
      openingCompanion = StockTransactionsCompanion(
        id: Value(openingTransaction.id),
        cropId: Value(openingTransaction.cropId),
        seedId: Value(openingTransaction.seedId),
        seedLotId: Value(openingTransaction.seedLotId),
        stockUnitKind: Value(openingTransaction.unitKind.code),
        txType: Value(openingTransaction.type.code),
        gramsDelta: Value(gramsDelta),
        packetsDelta: Value(packetsDelta),
        unitCostMinorPerUnit: Value(openingTransaction.unitCostMinorPerUnit),
        referenceNo: Value(openingTransaction.referenceNo),
        fieldOrParty: Value(openingTransaction.fieldOrParty),
        occurredAt: Value(openingTransaction.occurredAt),
        notes: Value(openingTransaction.notes),
        createdAt: Value(openingTransaction.createdAt),
        updatedAt: Value(openingTransaction.updatedAt),
      );
    }

    return _dao.createSeedLotWithOpeningStock(
      lot: SeedLotsCompanion(
        id: Value(lot.id),
        cropId: Value(lot.cropId),
        seedId: Value(lot.seedId),
        supplierId: Value(lot.supplierId),
        storageLocationId: Value(lot.storageLocationId),
        lotNumber: Value(lot.lotNumber.trim()),
        stockUnitKind: Value(lot.unitKind.code),
        unitCostMinorPerUnit: Value(lot.unitCostMinorPerUnit),
        germinationPercent: Value(lot.germinationPercent),
        acquiredAt: Value(lot.acquiredAt),
        expiryDate: Value(lot.expiryDate),
        lastTestedAt: Value(lot.lastTestedAt),
        notes: Value(lot.notes),
        isArchived: Value(lot.isArchived),
        createdAt: Value(lot.createdAt),
        updatedAt: Value(lot.updatedAt),
      ),
      openingTransaction: openingCompanion,
    );
  }

  Crop _mapCrop(CropRow row) {
    final kind = StockUnitKind.fromCode(row.stockUnitKind);
    return Crop(
      id: row.id,
      name: row.name,
      category: row.category,
      unitKind: kind,
      defaultWeightUnit: kind == StockUnitKind.weight
          ? WeightUnit.fromCode(row.defaultUnit)
          : WeightUnit.kilogram,
      notes: row.notes,
      isArchived: row.isArchived,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  Seed _mapSeed(SeedWithCropRow row) {
    final kind = StockUnitKind.fromCode(row.seed.stockUnitKind);
    final threshold = switch (kind) {
      StockUnitKind.weight =>
        WeightQuantity(row.seed.lowStockThresholdGrams ?? 0),
      StockUnitKind.packet =>
        PacketQuantity(row.seed.lowStockThresholdPackets ?? 0),
    };

    return Seed(
      id: row.seed.id,
      cropId: row.seed.cropId,
      cropName: row.crop.name,
      varietyName: row.seed.varietyName,
      unitKind: kind,
      defaultWeightUnit: kind == StockUnitKind.weight
          ? WeightUnit.fromCode(row.seed.defaultUnit)
          : WeightUnit.kilogram,
      lowStockThreshold: threshold,
      notes: row.seed.notes,
      isArchived: row.seed.isArchived,
      createdAt: row.seed.createdAt,
      updatedAt: row.seed.updatedAt,
    );
  }

  SeedLotWithBalance _mapLotWithBalance(SeedLotWithBalanceRow row) {
    final kind = StockUnitKind.fromCode(row.lot.stockUnitKind);
    final derivedBalance = switch (kind) {
      StockUnitKind.weight => WeightQuantity(row.derivedGrams),
      StockUnitKind.packet => PacketQuantity(row.derivedPackets),
    };

    return SeedLotWithBalance(
      lot: SeedLot(
        id: row.lot.id,
        cropId: row.lot.cropId,
        seedId: row.lot.seedId,
        supplierId: row.lot.supplierId,
        storageLocationId: row.lot.storageLocationId,
        lotNumber: row.lot.lotNumber,
        unitKind: kind,
        unitCostMinorPerUnit: row.lot.unitCostMinorPerUnit,
        germinationPercent: row.lot.germinationPercent,
        acquiredAt: row.lot.acquiredAt,
        expiryDate: row.lot.expiryDate,
        lastTestedAt: row.lot.lastTestedAt,
        notes: row.lot.notes,
        isArchived: row.lot.isArchived,
        createdAt: row.lot.createdAt,
        updatedAt: row.lot.updatedAt,
      ),
      balance: derivedBalance,
    );
  }
}
