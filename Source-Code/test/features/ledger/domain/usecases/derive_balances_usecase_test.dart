import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction_type.dart';
import 'package:seed_stock_register/features/ledger/domain/usecases/derive_balances_usecase.dart';

void main() {
  final now = DateTime(2026, 12, 29);
  const useCase = DeriveBalancesUseCase();

  StockTransaction buildTx({
    required String id,
    required String lotId,
    required StockTransactionType type,
    required StockQuantity delta,
  }) {
    return StockTransaction(
      id: id,
      cropId: 'crop-1',
      seedId: 'seed-1',
      seedLotId: lotId,
      type: type,
      quantityDelta: delta,
      occurredAt: now,
      createdAt: now,
      updatedAt: now,
    );
  }

  group('DeriveBalancesUseCase', () {
    test('returns zero when transaction history is empty', () {
      expect(
        useCase.forLot(unitKind: StockUnitKind.weight, transactions: const []),
        const WeightQuantity(0),
      );
      expect(
        useCase.forLot(unitKind: StockUnitKind.packet, transactions: const []),
        const PacketQuantity(0),
      );
    });

    test('derives exact weight balance from transactions', () {
      final txs = [
        buildTx(
          id: '1',
          lotId: 'w1',
          type: StockTransactionType.openingIn,
          delta: const WeightQuantity(10000),
        ),
        buildTx(
          id: '2',
          lotId: 'w1',
          type: StockTransactionType.sowingOut,
          delta: const WeightQuantity(-2500),
        ),
        buildTx(
          id: '3',
          lotId: 'w1',
          type: StockTransactionType.adjustment,
          delta: const WeightQuantity(-150),
        ),
      ];

      expect(
        useCase.forLot(unitKind: StockUnitKind.weight, transactions: txs),
        const WeightQuantity(7350),
      );
    });

    test('rejects mismatched transaction unit kind in lot derivation', () {
      final txs = [
        buildTx(
          id: '1',
          lotId: 'w1',
          type: StockTransactionType.openingIn,
          delta: const PacketQuantity(5),
        ),
      ];

      expect(
        () => useCase.forLot(unitKind: StockUnitKind.weight, transactions: txs),
        throwsA(isA<UnitMismatchException>()),
      );
    });

    test('derives separate global weight and packet totals', () {
      final txs = [
        buildTx(
          id: '1',
          lotId: 'w1',
          type: StockTransactionType.openingIn,
          delta: const WeightQuantity(5000),
        ),
        buildTx(
          id: '2',
          lotId: 'p1',
          type: StockTransactionType.purchaseIn,
          delta: const PacketQuantity(12),
        ),
        buildTx(
          id: '3',
          lotId: 'p1',
          type: StockTransactionType.sowingOut,
          delta: const PacketQuantity(-3),
        ),
      ];

      final totals = useCase.totals(txs);
      expect(totals.totalGrams, 5000);
      expect(totals.totalPackets, 9);
    });
  });
}
