import 'stock_quantity.dart';

enum StockStatus {
  inStock('In Stock'),
  lowStock('Low Stock'),
  expiringSoon('Expiring Soon'),
  expired('Expired'),
  outOfStock('Out of Stock');

  const StockStatus(this.label);

  final String label;
}

abstract final class StockStatusEvaluator {
  static StockStatus evaluateSeed({
    required StockQuantity totalQuantity,
    required StockQuantity lowStockThreshold,
    required bool hasExpiredStock,
    required bool hasExpiringSoonStock,
  }) {
    if (totalQuantity.kind != lowStockThreshold.kind) {
      throw UnitMismatchException(totalQuantity.kind, lowStockThreshold.kind);
    }
    if (totalQuantity.rawValue <= 0) return StockStatus.outOfStock;
    if (hasExpiredStock) return StockStatus.expired;
    if (hasExpiringSoonStock) return StockStatus.expiringSoon;
    if (lowStockThreshold.rawValue > 0 &&
        totalQuantity.rawValue <= lowStockThreshold.rawValue) {
      return StockStatus.lowStock;
    }
    return StockStatus.inStock;
  }

  static StockStatus evaluateLot({
    required StockQuantity currentQuantity,
    required DateTime? expiryDate,
    required int warningWindowDays,
    DateTime? now,
  }) {
    if (currentQuantity.rawValue <= 0) return StockStatus.outOfStock;
    if (expiryDate != null) {
      final today = _dateOnly(now ?? DateTime.now());
      final expiry = _dateOnly(expiryDate);
      if (expiry.isBefore(today)) return StockStatus.expired;
      final threshold = today.add(Duration(days: warningWindowDays));
      if (!expiry.isAfter(threshold)) return StockStatus.expiringSoon;
    }
    return StockStatus.inStock;
  }

  static DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }
}
