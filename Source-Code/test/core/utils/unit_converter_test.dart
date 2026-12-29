import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/unit_converter.dart';

void main() {
  group('UnitConverter', () {
    test('parses decimal strings to exact whole grams without float drift', () {
      expect(UnitConverter.parseToWholeGrams('2.5', WeightUnit.kilogram), 2500);
      expect(
        UnitConverter.parseToWholeGrams('1.15', WeightUnit.kilogram),
        1150,
      );
      expect(
        UnitConverter.parseToWholeGrams('0.25', WeightUnit.quintal),
        25000,
      );
      expect(UnitConverter.parseToWholeGrams('750', WeightUnit.gram), 750);
      expect(
        UnitConverter.parseToWholeGrams('-1.5', WeightUnit.kilogram),
        -1500,
      );
    });

    test('rejects sub-gram precision and malformed inputs', () {
      expect(
        () => UnitConverter.parseToWholeGrams('1.5', WeightUnit.gram),
        throwsFormatException,
      );
      expect(
        () => UnitConverter.parseToWholeGrams('1.2345', WeightUnit.kilogram),
        throwsFormatException,
      );
      expect(
        () => UnitConverter.parseToWholeGrams('abc', WeightUnit.kilogram),
        throwsFormatException,
      );
    });

    test('formats whole grams using integer arithmetic', () {
      expect(UnitConverter.formatGrams(2000, WeightUnit.kilogram), '2 kg');
      expect(UnitConverter.formatGrams(2500, WeightUnit.kilogram), '2.5 kg');
      expect(UnitConverter.formatGrams(1050, WeightUnit.kilogram), '1.05 kg');
      expect(UnitConverter.formatGrams(750, WeightUnit.gram), '750 g');
      expect(UnitConverter.formatGrams(125000, WeightUnit.quintal), '1.25 qtl');
    });
  });
}
