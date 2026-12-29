import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/core/utils/stock_status.dart';

void main() {
  final today = DateTime(2026, 12, 29);

  group('StockStatusEvaluator.evaluateLot', () {
    test('returns outOfStock when qty is zero or negative', () {
      expect(
        StockStatusEvaluator.evaluateLot(
          currentQuantity: const WeightQuantity(0),
          expiryDate: today.add(const Duration(days: 60)),
          warningWindowDays: 30,
          now: today,
        ),
        StockStatus.outOfStock,
      );
      expect(
        StockStatusEvaluator.evaluateLot(
          currentQuantity: const PacketQuantity(0),
          expiryDate: today.add(const Duration(days: 60)),
          warningWindowDays: 30,
          now: today,
        ),
        StockStatus.outOfStock,
      );
    });

    test('returns expired when expiry date is before today', () {
      expect(
        StockStatusEvaluator.evaluateLot(
          currentQuantity: const WeightQuantity(5000),
          expiryDate: today.subtract(const Duration(days: 1)),
          warningWindowDays: 30,
          now: today,
        ),
        StockStatus.expired,
      );
    });

    test('returns expiringSoon within warning window', () {
      expect(
        StockStatusEvaluator.evaluateLot(
          currentQuantity: const PacketQuantity(4),
          expiryDate: today.add(const Duration(days: 30)),
          warningWindowDays: 30,
          now: today,
        ),
        StockStatus.expiringSoon,
      );
    });

    test('returns inStock beyond warning window', () {
      expect(
        StockStatusEvaluator.evaluateLot(
          currentQuantity: const WeightQuantity(5000),
          expiryDate: today.add(const Duration(days: 31)),
          warningWindowDays: 30,
          now: today,
        ),
        StockStatus.inStock,
      );
    });
  });

  group('StockStatusEvaluator.evaluateSeed', () {
    test('prioritizes expired over expiringSoon and lowStock', () {
      expect(
        StockStatusEvaluator.evaluateSeed(
          totalQuantity: const WeightQuantity(1000),
          lowStockThreshold: const WeightQuantity(5000),
          hasExpiredStock: true,
          hasExpiringSoonStock: true,
        ),
        StockStatus.expired,
      );
    });

    test('returns lowStock when at or below threshold', () {
      expect(
        StockStatusEvaluator.evaluateSeed(
          totalQuantity: const PacketQuantity(5),
          lowStockThreshold: const PacketQuantity(5),
          hasExpiredStock: false,
          hasExpiringSoonStock: false,
        ),
        StockStatus.lowStock,
      );
    });

    test('rejects comparing weight stock against packet threshold', () {
      expect(
        () => StockStatusEvaluator.evaluateSeed(
          totalQuantity: const WeightQuantity(5000),
          lowStockThreshold: const PacketQuantity(5),
          hasExpiredStock: false,
          hasExpiringSoonStock: false,
        ),
        throwsA(isA<UnitMismatchException>()),
      );
    });
  });
}
