import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/core/utils/unit_converter.dart';

void main() {
  group('StockQuantity', () {
    test('adds and subtracts matching weight quantities as whole grams', () {
      const a = WeightQuantity(1500);
      const b = WeightQuantity(750);
      expect(a + b, const WeightQuantity(2250));
      expect(a - b, const WeightQuantity(750));
      expect((a + b).format(), '2.25 kg');
    });

    test('adds and subtracts matching packet quantities as whole numbers', () {
      const a = PacketQuantity(5);
      const b = PacketQuantity(2);
      expect(a + b, const PacketQuantity(7));
      expect(a - b, const PacketQuantity(3));
      expect(const PacketQuantity(1).format(), '1 pkt');
      expect(const PacketQuantity(7).format(), '7 pkts');
    });

    test('rejects decimal packet values', () {
      expect(() => PacketQuantity.parse('2.5'), throwsFormatException);
      expect(() => PacketQuantity.parse('1.0'), throwsFormatException);
      expect(PacketQuantity.parse('12'), const PacketQuantity(12));
    });

    test('throws UnitMismatchException when mixing weight and packets', () {
      const weight = WeightQuantity(1000);
      const packets = PacketQuantity(5);
      expect(() => weight + packets, throwsA(isA<UnitMismatchException>()));
      expect(() => weight - packets, throwsA(isA<UnitMismatchException>()));
      expect(() => packets + weight, throwsA(isA<UnitMismatchException>()));
      expect(() => packets - weight, throwsA(isA<UnitMismatchException>()));
    });

    test('keeps weight and packet totals strictly separate', () {
      final totals = const StockBalanceTotals()
          .add(WeightQuantity.parse('1.5', WeightUnit.kilogram))
          .add(PacketQuantity.parse('4'))
          .add(WeightQuantity.parse('500', WeightUnit.gram))
          .add(PacketQuantity.parse('6'));

      expect(totals.totalGrams, 2000);
      expect(totals.totalPackets, 10);
    });
  });
}
