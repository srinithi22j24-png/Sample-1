import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/errors/stock_exceptions.dart';
import 'package:seed_stock_register/core/utils/balance_timeline_validator.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';

void main() {
  DateTime day(int d) => DateTime(2026, 1, d, 9);

  LedgerTimelineEntry entry(
    String id,
    int d,
    StockQuantity qty, {
    int createdMinute = 0,
  }) {
    return LedgerTimelineEntry(
      id: id,
      occurredAt: day(d),
      createdAt: DateTime(2026, 1, d, 9, createdMinute),
      quantityDelta: qty,
    );
  }

  group('BalanceTimelineValidator', () {
    test('accepts chronological history that stays non-negative', () {
      final finalBalance = BalanceTimelineValidator.validate(
        seedLotId: 'lot-1',
        unitKind: StockUnitKind.weight,
        entries: [
          entry('tx-2', 5, const WeightQuantity(-8000)),
          entry('tx-1', 1, const WeightQuantity(10000)),
          entry('tx-3', 7, const WeightQuantity(-2000)),
        ],
      );
      expect(finalBalance, const WeightQuantity(0));
    });

    test('rejects backdated usage that pushes a later date negative', () {
      expect(
        () => BalanceTimelineValidator.validate(
          seedLotId: 'lot-1',
          unitKind: StockUnitKind.weight,
          entries: [
            entry('tx-1', 1, const WeightQuantity(10000)),
            entry('tx-backdated', 3, const WeightQuantity(-3000)),
            entry('tx-2', 5, const WeightQuantity(-8000)),
          ],
        ),
        throwsA(
          isA<NegativeBalanceException>()
              .having((e) => e.formattedDate, 'date', '2026-01-05')
              .having(
                (e) => e.projectedBalance,
                'balance',
                const WeightQuantity(-1000),
              ),
        ),
      );
    });

    test('rejects deletion of an earlier inbound entry causing negative later',
        () {
      final original = [
        entry('tx-1', 1, const PacketQuantity(10)),
        entry('tx-2', 5, const PacketQuantity(-8)),
      ];
      final afterDelete = original.where((e) => e.id != 'tx-1');

      expect(
        () => BalanceTimelineValidator.validate(
          seedLotId: 'lot-p1',
          unitKind: StockUnitKind.packet,
          entries: afterDelete,
        ),
        throwsA(
          isA<NegativeBalanceException>()
              .having((e) => e.formattedDate, 'date', '2026-01-05')
              .having(
                (e) => e.projectedBalance,
                'balance',
                const PacketQuantity(-8),
              ),
        ),
      );
    });

    test('rejects editing an entry to reduce stock below a later usage', () {
      final afterEdit = [
        entry('tx-1', 1, const WeightQuantity(7000)),
        entry('tx-2', 5, const WeightQuantity(-8000)),
      ];

      expect(
        () => BalanceTimelineValidator.validate(
          seedLotId: 'lot-1',
          unitKind: StockUnitKind.weight,
          entries: afterEdit,
        ),
        throwsA(
          isA<NegativeBalanceException>()
              .having(
                (e) => e.projectedBalance,
                'balance',
                const WeightQuantity(-1000),
              ),
        ),
      );
    });

    test('rejects moving an addition after a dependent usage date', () {
      final afterMove = [
        entry('tx-1', 6, const WeightQuantity(10000)),
        entry('tx-2', 5, const WeightQuantity(-8000)),
      ];

      expect(
        () => BalanceTimelineValidator.validate(
          seedLotId: 'lot-1',
          unitKind: StockUnitKind.weight,
          entries: afterMove,
        ),
        throwsA(
          isA<NegativeBalanceException>()
              .having((e) => e.formattedDate, 'date', '2026-01-05'),
        ),
      );
    });

    test('uses createdAt as deterministic tie-breaker on same timestamp', () {
      final balance = BalanceTimelineValidator.validate(
        seedLotId: 'lot-1',
        unitKind: StockUnitKind.packet,
        entries: [
          entry('tx-out', 1, const PacketQuantity(-5), createdMinute: 10),
          entry('tx-in', 1, const PacketQuantity(5), createdMinute: 5),
        ],
      );
      expect(balance, const PacketQuantity(0));
    });
  });
}
