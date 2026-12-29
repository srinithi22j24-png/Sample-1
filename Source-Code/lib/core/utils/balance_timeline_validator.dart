import '../errors/stock_exceptions.dart';
import 'stock_quantity.dart';

/// Minimal ledger entry projection used for chronological balance validation.
class LedgerTimelineEntry {
  const LedgerTimelineEntry({
    required this.id,
    required this.occurredAt,
    required this.createdAt,
    required this.quantityDelta,
  });

  final String id;
  final DateTime occurredAt;
  final DateTime createdAt;
  final StockQuantity quantityDelta;
}

/// Validates that a seed lot's running balance never drops below zero at any
/// point in its chronological transaction history (including backdated entries).
///
/// Uses pure integer math (`int` grams or `int` packets) with zero floats.
abstract final class BalanceTimelineValidator {
  /// Sorts [entries] chronologically by `(occurredAt, createdAt, id)` and
  /// throws [NegativeBalanceException] at the first point where the running
  /// balance becomes negative.
  ///
  /// Throws [UnitMismatchException] if any entry does not match [unitKind].
  static StockQuantity validate({
    required String seedLotId,
    required StockUnitKind unitKind,
    required Iterable<LedgerTimelineEntry> entries,
  }) {
    final sorted = entries.toList()..sort(_compareChronologically);

    var running = 0;
    for (final entry in sorted) {
      if (entry.quantityDelta.kind != unitKind) {
        throw UnitMismatchException(unitKind, entry.quantityDelta.kind);
      }
      running += entry.quantityDelta.rawValue;
      if (running < 0) {
        throw NegativeBalanceException(
          seedLotId: seedLotId,
          offendingDate: entry.occurredAt,
          projectedBalance: StockQuantity.fromRaw(
            kind: unitKind,
            value: running,
          ),
          offendingTransactionId: entry.id,
        );
      }
    }

    return StockQuantity.fromRaw(kind: unitKind, value: running);
  }

  static int _compareChronologically(
    LedgerTimelineEntry a,
    LedgerTimelineEntry b,
  ) {
    final occurredCmp = a.occurredAt.compareTo(b.occurredAt);
    if (occurredCmp != 0) return occurredCmp;

    final createdCmp = a.createdAt.compareTo(b.createdAt);
    if (createdCmp != 0) return createdCmp;

    return a.id.compareTo(b.id);
  }
}
