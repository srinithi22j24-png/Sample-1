enum WeightUnit {
  gram('g', 'g', 1, 0),
  kilogram('kg', 'kg', 1000, 3),
  quintal('quintal', 'qtl', 100000, 5);

  const WeightUnit(
    this.code,
    this.shortLabel,
    this.gramsPerUnit,
    this.maxFractionDigits,
  );

  final String code;
  final String shortLabel;
  final int gramsPerUnit;
  final int maxFractionDigits;

  static WeightUnit fromCode(String code) {
    return WeightUnit.values.firstWhere(
      (u) => u.code == code,
      orElse: () => WeightUnit.kilogram,
    );
  }
}

/// Pure integer/decimal-string converter for whole-gram weights.
///
/// Never uses `double` arithmetic so balances and parsed quantities are exact.
abstract final class UnitConverter {
  /// Parses a decimal string expressed in [unit] into exact whole grams.
  ///
  /// Examples:
  /// - `parseToWholeGrams('2.5', WeightUnit.kilogram)` -> `2500`
  /// - `parseToWholeGrams('1.15', WeightUnit.kilogram)` -> `1150`
  /// - `parseToWholeGrams('0.25', WeightUnit.quintal)` -> `25000`
  /// - `parseToWholeGrams('750', WeightUnit.gram)` -> `750`
  ///
  /// Throws [FormatException] if the input is malformed or specifies sub-gram
  /// precision (e.g. `1.5` g or `1.2345` kg).
  static int parseToWholeGrams(String input, WeightUnit unit) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Enter a weight value.');
    }

    var isNegative = false;
    var unsigned = trimmed;
    if (unsigned.startsWith('-')) {
      isNegative = true;
      unsigned = unsigned.substring(1);
    } else if (unsigned.startsWith('+')) {
      unsigned = unsigned.substring(1);
    }

    final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(unsigned);
    if (match == null) {
      throw FormatException('Invalid weight value: "$input".');
    }

    final wholePart = match.group(1)!;
    final rawFrac = match.group(2) ?? '';
    final trimmedFrac = rawFrac.replaceAll(RegExp(r'0+$'), '');

    if (trimmedFrac.length > unit.maxFractionDigits) {
      throw FormatException(
        'Precision beyond whole grams is not allowed for ${unit.shortLabel}.',
      );
    }

    final paddedFrac = trimmedFrac.padRight(unit.maxFractionDigits, '0');
    final wholeGrams = int.parse(wholePart) * unit.gramsPerUnit;
    final fracGrams = paddedFrac.isEmpty ? 0 : int.parse(paddedFrac);
    final total = wholeGrams + fracGrams;

    return isNegative ? -total : total;
  }

  /// Formats whole integer [grams] in [unit] using pure integer division/modulo.
  static String formatGrams(int grams, WeightUnit unit) {
    final isNegative = grams < 0;
    final absGrams = grams.abs();
    final factor = unit.gramsPerUnit;

    if (unit == WeightUnit.gram) {
      return '${isNegative ? '-' : ''}$absGrams ${unit.shortLabel}';
    }

    final whole = absGrams ~/ factor;
    final remainder = absGrams % factor;
    final sign = isNegative ? '-' : '';

    if (remainder == 0) {
      return '$sign$whole ${unit.shortLabel}';
    }

    final frac = remainder
        .toString()
        .padLeft(unit.maxFractionDigits, '0')
        .replaceAll(RegExp(r'0+$'), '');
    return '$sign$whole.$frac ${unit.shortLabel}';
  }
}
