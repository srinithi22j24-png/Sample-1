import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/errors/stock_exceptions.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/core/utils/unit_converter.dart';
import 'package:seed_stock_register/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:seed_stock_register/features/inventory/domain/seed_models.dart';
import 'package:seed_stock_register/features/inventory/domain/usecases/create_seed_lot_usecase.dart';
import 'package:seed_stock_register/features/inventory/domain/usecases/save_seed_usecase.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction_type.dart';

class _FakeInventoryRepository implements InventoryRepository {
  String? lastSavedCropName;
  String? lastSavedVarietyName;
  String? lastSavedNotes;
  SeedLot? lastCreatedLot;
  StockTransaction? lastOpeningTransaction;

  @override
  Future<void> createSeedLot({
    required SeedLot lot,
    StockTransaction? openingTransaction,
  }) async {
    lastCreatedLot = lot;
    lastOpeningTransaction = openingTransaction;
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
    lastSavedCropName = cropName;
    lastSavedVarietyName = varietyName;
    lastSavedNotes = notes;
  }

  @override
  Future<void> saveCrop(Crop crop) async {}

  @override
  Future<void> setSeedArchived(String seedId, {required bool archived}) async {}

  @override
  Stream<List<SeedLotWithBalance>> watchAllSeedLotsWithBalance({
    bool includeArchived = false,
  }) =>
      const Stream.empty();

  @override
  Stream<List<Crop>> watchCrops({bool includeArchived = false}) =>
      const Stream.empty();

  @override
  Stream<Seed?> watchSeedById(String seedId) => const Stream.empty();

  @override
  Stream<SeedLotWithBalance?> watchSeedLotWithBalanceById(String seedLotId) =>
      const Stream.empty();

  @override
  Stream<List<SeedLotWithBalance>> watchSeedLotsWithBalanceForSeed(
    String seedId, {
    bool includeArchived = false,
  }) =>
      const Stream.empty();

  @override
  Stream<List<Seed>> watchSeeds({bool includeArchived = false}) =>
      const Stream.empty();
}

void main() {
  final now = DateTime(2026, 12, 29);
  final weightSeed = Seed(
    id: 'seed-1',
    cropId: 'crop-1',
    cropName: 'Wheat',
    varietyName: 'HD-2967',
    unitKind: StockUnitKind.weight,
    lowStockThreshold: const WeightQuantity(5000),
    createdAt: now,
    updatedAt: now,
  );

  group('SaveSeedUseCase', () {
    test('trims inputs and saves valid seed', () async {
      final repo = _FakeInventoryRepository();
      final useCase = SaveSeedUseCase(repo);

      await useCase(
        const SaveSeedParams(
          seedId: 'seed-1',
          cropName: '  Wheat ',
          varietyName: ' HD-2967  ',
          unitKind: StockUnitKind.weight,
          lowStockThreshold: WeightQuantity(5000),
          notes: '   ',
        ),
      );

      expect(repo.lastSavedCropName, 'Wheat');
      expect(repo.lastSavedVarietyName, 'HD-2967');
      expect(repo.lastSavedNotes, isNull);
    });

    test('rejects mismatched threshold unit kind', () {
      final useCase = SaveSeedUseCase(_FakeInventoryRepository());
      expect(
        () => useCase(
          const SaveSeedParams(
            seedId: 'seed-1',
            cropName: 'Wheat',
            varietyName: 'HD-2967',
            unitKind: StockUnitKind.weight,
            lowStockThreshold: PacketQuantity(5),
          ),
        ),
        throwsA(isA<UnitMismatchException>()),
      );
    });
  });

  group('CreateSeedLotUseCase', () {
    test('records opening stock strictly as a transaction', () async {
      final repo = _FakeInventoryRepository();
      final useCase = CreateSeedLotUseCase(repo);

      await useCase(
        CreateSeedLotParams(
          lotId: 'lot-1',
          openingTransactionId: 'tx-1',
          seed: weightSeed,
          lotNumber: ' W-2026-01 ',
          openingQuantity: const WeightQuantity(25000),
          germinationPercent: 92,
          acquiredAt: now,
        ),
      );

      expect(repo.lastCreatedLot?.lotNumber, 'W-2026-01');
      expect(repo.lastOpeningTransaction?.type, StockTransactionType.openingIn);
      expect(
        repo.lastOpeningTransaction?.quantityDelta,
        const WeightQuantity(25000),
      );
    });

    test('rejects opening stock with wrong unit kind', () {
      final useCase = CreateSeedLotUseCase(_FakeInventoryRepository());
      expect(
        () => useCase(
          CreateSeedLotParams(
            lotId: 'lot-1',
            openingTransactionId: 'tx-1',
            seed: weightSeed,
            lotNumber: 'W-2026-01',
            openingQuantity: const PacketQuantity(10),
            acquiredAt: now,
          ),
        ),
        throwsA(isA<UnitMismatchException>()),
      );
    });

    test('rejects germination percent outside 0-100', () {
      final useCase = CreateSeedLotUseCase(_FakeInventoryRepository());
      expect(
        () => useCase(
          CreateSeedLotParams(
            lotId: 'lot-1',
            openingTransactionId: 'tx-1',
            seed: weightSeed,
            lotNumber: 'W-2026-01',
            openingQuantity: const WeightQuantity(1000),
            germinationPercent: 105,
            acquiredAt: now,
          ),
        ),
        throwsA(isA<DomainValidationException>()),
      );
    });
  });
}
