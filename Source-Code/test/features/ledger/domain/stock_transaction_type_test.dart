import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/features/ledger/domain/stock_transaction_type.dart';

void main() {
  group('StockTransactionType.toSignedDelta', () {
    test('returns positive deltas for inbound types', () {
      expect(
        StockTransactionType.openingIn.toSignedDelta(const WeightQuantity(1000)),
        const WeightQuantity(1000),
      );
      expect(
        StockTransactionType.purchaseIn.toSignedDelta(const PacketQuantity(5)),
        const PacketQuantity(5),
      );
    });

    test('returns negative deltas for outbound types', () {
      expect(
        StockTransactionType.sowingOut.toSignedDelta(const WeightQuantity(1000)),
        const WeightQuantity(-1000),
      );
      expect(
        StockTransactionType.saleOut.toSignedDelta(const PacketQuantity(3)),
        const PacketQuantity(-3),
      );
    });

    test('preserves signed delta and unit kind for adjustments', () {
      expect(
        StockTransactionType.adjustment.toSignedDelta(const WeightQuantity(400)),
        const WeightQuantity(400),
      );
      expect(
        StockTransactionType.adjustment
            .toSignedDelta(const WeightQuantity(-400)),
        const WeightQuantity(-400),
      );
      expect(
        StockTransactionType.adjustment.toSignedDelta(const PacketQuantity(-2)),
        const PacketQuantity(-2),
      );
    });
  });
}
