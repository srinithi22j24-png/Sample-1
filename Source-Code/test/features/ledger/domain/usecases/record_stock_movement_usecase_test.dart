import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/errors/stock_exceptions.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/features/inventory/domain/seed_models.dart';
import 'package:seed_stock_register/features/ledger/domain/repositories/ledger_repository.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction_type.dart';
import 'package:seed_stock_register/features/ledger/domain/usecases/delete_stock_movement_usecase.dart';
import 'package:seed_stock_register/features/ledger/domain/usecases/record_stock_movement_usecase.dart';
import 'package:seed_stock_register/features/ledger/domain/usecases/update_stock_movement_usecase.dart';

class _FakeLedgerRepository implements LedgerRepository {
  StockTransaction? lastRecorded;
  StockTransaction? lastUpdated;
  String? lastDeletedId;

  @override
  Future<void> recordTransaction(StockTransaction transaction) async {
    lastRecorded = transaction;
  }

  @override
  Future<void> updateTransaction(StockTransaction transaction) async {
    lastUpdated = transaction;
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    lastDeletedId = transactionId;
  }

  @override
  Stream<StockTransaction?> watchTransactionById(String transactionId) =>
      const Stream.empty();

  @override
  Stream<List<StockTransaction>> watchTransactions({
    String? cropId,
    String? seedId,
    String? seedLotId,
    int? limit,
  }) =>
      const Stream.empty();
}

void main() {
  final now = DateTime(2026, 12, 29);
  final packetLot = SeedLot(
    id: 'lot-p1',
    cropId: 'crop-t1',
    seedId: 'seed-t1',
    lotNumber: 'TOM-01',
    unitKind: StockUnitKind.packet,
    acquiredAt: now,
    createdAt: now,
    updatedAt: now,
  );

  group('Stock movement use cases', () {
    test('records negative delta for outbound movements', () async {
      final repo = _FakeLedgerRepository();
      final useCase = RecordStockMovementUseCase(repo);

      await useCase(
        RecordStockMovementParams(
          transactionId: 'tx-1',
          lot: packetLot,
          type: StockTransactionType.sowingOut,
          quantity: const PacketQuantity(4),
          fieldOrParty: '  North Plot ',
          occurredAt: now,
        ),
      );

      expect(repo.lastRecorded?.quantityDelta, const PacketQuantity(-4));
      expect(repo.lastRecorded?.fieldOrParty, 'North Plot');
    });

    test('rejects unit mismatch before calling repository', () {
      final useCase = RecordStockMovementUseCase(_FakeLedgerRepository());
      expect(
        () => useCase(
          RecordStockMovementParams(
            transactionId: 'tx-2',
            lot: packetLot,
            type: StockTransactionType.purchaseIn,
            quantity: const WeightQuantity(1000),
            occurredAt: now,
          ),
        ),
        throwsA(isA<UnitMismatchException>()),
      );
    });

    test('rejects zero quantity', () {
      final useCase = RecordStockMovementUseCase(_FakeLedgerRepository());
      expect(
        () => useCase(
          RecordStockMovementParams(
            transactionId: 'tx-3',
            lot: packetLot,
            type: StockTransactionType.purchaseIn,
            quantity: const PacketQuantity(0),
            occurredAt: now,
          ),
        ),
        throwsA(isA<DomainValidationException>()),
      );
    });

    test('allows negative delta for physical adjustment', () async {
      final repo = _FakeLedgerRepository();
      final useCase = RecordStockMovementUseCase(repo);

      await useCase(
        RecordStockMovementParams(
          transactionId: 'tx-4',
          lot: packetLot,
          type: StockTransactionType.adjustment,
          quantity: const PacketQuantity(-2),
          occurredAt: now,
        ),
      );

      expect(repo.lastRecorded?.quantityDelta, const PacketQuantity(-2));
    });

    test('updates transaction preserving original createdAt', () async {
      final repo = _FakeLedgerRepository();
      final createdAt = DateTime(2026, 1, 1);
      final existing = StockTransaction(
        id: 'tx-10',
        cropId: packetLot.cropId,
        seedId: packetLot.seedId,
        seedLotId: packetLot.id,
        type: StockTransactionType.purchaseIn,
        quantityDelta: const PacketQuantity(10),
        occurredAt: createdAt,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

      await UpdateStockMovementUseCase(repo)(
        UpdateStockMovementParams(
          existingTransaction: existing,
          targetLot: packetLot,
          type: StockTransactionType.purchaseIn,
          quantity: const PacketQuantity(8),
          occurredAt: DateTime(2026, 1, 2),
        ),
      );

      expect(repo.lastUpdated?.id, 'tx-10');
      expect(repo.lastUpdated?.quantityDelta, const PacketQuantity(8));
      expect(repo.lastUpdated?.createdAt, createdAt);
    });

    test('deletes transaction by id through repository', () async {
      final repo = _FakeLedgerRepository();
      await DeleteStockMovementUseCase(repo)('tx-10');
      expect(repo.lastDeletedId, 'tx-10');
    });
  });
}
