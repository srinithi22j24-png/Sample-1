import '../utils/stock_quantity.dart';

/// Thrown when adding, editing, or deleting a transaction would cause a lot's
/// running balance to become negative on any date (including backdated entries).
class NegativeBalanceException implements Exception {
  const NegativeBalanceException({
    required this.seedLotId,
    required this.offendingDate,
    required this.projectedBalance,
    this.offendingTransactionId,
  });

  final String seedLotId;
  final DateTime offendingDate;
  final StockQuantity projectedBalance;
  final String? offendingTransactionId;

  String get formattedDate {
    final y = offendingDate.year.toString().padLeft(4, '0');
    final m = offendingDate.month.toString().padLeft(2, '0');
    final d = offendingDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  String toString() =>
      'Operation rejected: balance for lot $seedLotId would become '
      '${projectedBalance.format()} on $formattedDate.';
}

/// Thrown when a use case rejects invalid domain input before calling storage.
class DomainValidationException implements Exception {
  const DomainValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
