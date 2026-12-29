import '../../../../core/utils/stock_quantity.dart';

enum StockTransactionType {
  openingIn('opening_in', 'Opening Stock', true),
  purchaseIn('purchase_in', 'Purchase In', true),
  harvestIn('harvest_in', 'Harvest In', true),
  returnIn('return_in', 'Return In', true),
  sowingOut('sowing_out', 'Sowing Out', false),
  saleOut('sale_out', 'Sale Out', false),
  damageOut('damage_out', 'Damage / Wastage', false),
  adjustment('adjustment', 'Physical Adjustment', true);

  const StockTransactionType(this.code, this.label, this.isInboundByDefault);

  final String code;
  final String label;
  final bool isInboundByDefault;

  /// Converts a [StockQuantity] (whole grams OR whole packets) into a signed delta
  /// while preserving its strict unit kind.
  /// For [adjustment], callers may pass a positive or negative quantity directly.
  StockQuantity toSignedDelta(StockQuantity quantity) {
    if (this != adjustment) {
      assert(
        quantity.rawValue >= 0,
        'quantity must be non-negative for $name',
      );
    }
    return switch (this) {
      openingIn || purchaseIn || harvestIn || returnIn => quantity,
      sowingOut || saleOut || damageOut => quantity.negated(),
      adjustment => quantity,
    };
  }

  static StockTransactionType fromCode(String code) {
    return StockTransactionType.values.firstWhere(
      (value) => value.code == code,
      orElse: () => StockTransactionType.adjustment,
    );
  }

  static StockTransactionType? tryParse(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final value in StockTransactionType.values) {
      if (value.code == code) return value;
    }
    return null;
  }
}
