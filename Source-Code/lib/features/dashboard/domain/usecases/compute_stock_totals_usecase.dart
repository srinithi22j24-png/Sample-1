import '../../../../core/utils/stock_quantity.dart';
import '../../../inventory/domain/seed_models.dart';

class ComputeStockTotalsUseCase {
  const ComputeStockTotalsUseCase();

  StockBalanceTotals call(Iterable<SeedLotWithBalance> lots) {
    return lots.fold<StockBalanceTotals>(
      const StockBalanceTotals(),
      (acc, item) => acc.add(item.balance),
    );
  }
}
