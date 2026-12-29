import 'unit_converter.dart';

enum StockUnitKind {
  weight('weight', 'Weight'),
  packet('packet', 'Packets');

  const StockUnitKind(this.code, this.label);

  final String code;
  final String label;

  static StockUnitKind fromCode(String code) {
    return StockUnitKind.values.firstWhere(
      (value) => value.code == code,
      orElse: () => StockUnitKind.weight,
    );
  }
}

class UnitMismatchException implements Exception {
  const UnitMismatchException(this.expected, this.actual);

  final StockUnitKind expected;
  final StockUnitKind actual;

  @override
  String toString() =>
      'Cannot mix ${expected.label.toLowerCase()} and ${actual.label.toLowerCase()}.';
}

/// Type-safe integer-only stock quantity.
///
/// Guarantees that:
/// - Weight is ALWAYS stored as whole grams (`int`).
/// - Packets are ALWAYS stored as whole counts (`int`).
/// - Floating-point values are NEVER used for balances or arithmetic.
/// - Weight and packets can NEVER be added or subtracted together.
sealed class StockQuantity {
  const StockQuantity();

  StockUnitKind get kind;
  int get rawValue;

  bool get isZero => rawValue == 0;
  bool get isPositive => rawValue > 0;
  bool get isNegative => rawValue < 0;

  StockQuantity abs();
  StockQuantity negated();

  StockQuantity operator +(StockQuantity other);
  StockQuantity operator -(StockQuantity other);

  String format({WeightUnit weightDisplayUnit = WeightUnit.kilogram});

  static StockQuantity fromRaw({
    required StockUnitKind kind,
    required int value,
  }) {
    return switch (kind) {
      StockUnitKind.weight => WeightQuantity(value),
      StockUnitKind.packet => PacketQuantity(value),
    };
  }
}

final class WeightQuantity extends StockQuantity {
  const WeightQuantity(this.grams);

  final int grams;

  static const WeightQuantity zero = WeightQuantity(0);

  @override
  StockUnitKind get kind => StockUnitKind.weight;

  @override
  int get rawValue => grams;

  @override
  WeightQuantity abs() => WeightQuantity(grams.abs());

  @override
  WeightQuantity negated() => WeightQuantity(-grams);

  @override
  WeightQuantity operator +(StockQuantity other) {
    if (other is! WeightQuantity) {
      throw UnitMismatchException(kind, other.kind);
    }
    return WeightQuantity(grams + other.grams);
  }

  @override
  WeightQuantity operator -(StockQuantity other) {
    if (other is! WeightQuantity) {
      throw UnitMismatchException(kind, other.kind);
    }
    return WeightQuantity(grams - other.grams);
  }

  /// Parses a user-entered weight string strictly using integer/decimal string math
  /// (never `double`), returning exact whole grams.
  ///
  /// Throws [FormatException] for invalid input or fractional grams (e.g. `1.5 g`).
  static WeightQuantity parse(String input, WeightUnit unit) {
    final grams = UnitConverter.parseToWholeGrams(input, unit);
    return WeightQuantity(grams);
  }

  @override
  String format({WeightUnit weightDisplayUnit = WeightUnit.kilogram}) {
    return UnitConverter.formatGrams(grams, weightDisplayUnit);
  }

  @override
  bool operator ==(Object other) =>
      other is WeightQuantity && other.grams == grams;

  @override
  int get hashCode => Object.hash(kind, grams);

  @override
  String toString() => 'WeightQuantity(${grams}g)';
}

final class PacketQuantity extends StockQuantity {
  const PacketQuantity(this.packets);

  final int packets;

  static const PacketQuantity zero = PacketQuantity(0);

  @override
  StockUnitKind get kind => StockUnitKind.packet;

  @override
  int get rawValue => packets;

  @override
  PacketQuantity abs() => PacketQuantity(packets.abs());

  @override
  PacketQuantity negated() => PacketQuantity(-packets);

  @override
  PacketQuantity operator +(StockQuantity other) {
    if (other is! PacketQuantity) {
      throw UnitMismatchException(kind, other.kind);
    }
    return PacketQuantity(packets + other.packets);
  }

  @override
  PacketQuantity operator -(StockQuantity other) {
    if (other is! PacketQuantity) {
      throw UnitMismatchException(kind, other.kind);
    }
    return PacketQuantity(packets - other.packets);
  }

  /// Parses a strictly whole-number packet count string (rejects decimals).
  static PacketQuantity parse(String input) {
    final trimmed = input.trim();
    final match = RegExp(r'^[+-]?\d+$').firstMatch(trimmed);
    if (match == null) {
      throw const FormatException('Packets must be a whole number.');
    }
    return PacketQuantity(int.parse(trimmed));
  }

  @override
  String format({WeightUnit weightDisplayUnit = WeightUnit.kilogram}) {
    final absVal = packets.abs();
    final label = absVal == 1 ? 'pkt' : 'pkts';
    return '$packets $label';
  }

  @override
  bool operator ==(Object other) =>
      other is PacketQuantity && other.packets == packets;

  @override
  int get hashCode => Object.hash(kind, packets);

  @override
  String toString() => 'PacketQuantity($packets pkts)';
}

/// Separate integer totals so weight and packets are never summed together.
class StockBalanceTotals {
  const StockBalanceTotals({
    this.totalGrams = 0,
    this.totalPackets = 0,
  });

  final int totalGrams;
  final int totalPackets;

  WeightQuantity get weight => WeightQuantity(totalGrams);
  PacketQuantity get packets => PacketQuantity(totalPackets);

  StockBalanceTotals add(StockQuantity quantity) {
    return switch (quantity) {
      WeightQuantity(:final grams) => StockBalanceTotals(
          totalGrams: totalGrams + grams,
          totalPackets: totalPackets,
        ),
      PacketQuantity(:final packets) => StockBalanceTotals(
          totalGrams: totalGrams,
          totalPackets: totalPackets + packets,
        ),
    };
  }
}
