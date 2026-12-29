import '../../../../core/utils/stock_quantity.dart';
import '../stock_transaction.dart';

/// Pure domain helper deriving lot and global balances strictly by folding
/// transaction history — no cached or editable balance exists.
class DeriveBalancesUseCase {
  const DeriveBalancesUseCase();

  StockQuantity forLot({
    required StockUnitKind unitKind,
    required Iterable<StockTransaction> transactions,
  }) {
    return transactions.fold<StockQuantity>(
      StockQuantity.fromRaw(kind: unitKind, value: 0),
      (balance, tx) {
        if (tx.unitKind != unitKind) {
          throw UnitMismatchException(unitKind, tx.unitKind);
        }
        return balance + tx.quantityDelta;
      },
    );
  }

  StockBalanceTotals totals(Iterable<StockTransaction> transactions) {
    return transactions.fold<StockBalanceTotals>(
      const StockBalanceTotals(),
      (acc, tx) => acc.add(tx.quantityDelta),
    );
  }
}
