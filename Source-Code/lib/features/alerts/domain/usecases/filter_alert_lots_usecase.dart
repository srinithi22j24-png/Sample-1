import '../../../../core/utils/stock_status.dart';
import '../../../inventory/domain/seed_models.dart';

class AlertLotItem {
  const AlertLotItem({required this.item, required this.status});

  final SeedLotWithBalance item;
  final StockStatus status;
}

class FilterAlertLotsUseCase {
  const FilterAlertLotsUseCase();

  List<AlertLotItem> call({
    required Iterable<SeedLotWithBalance> lots,
    required int warningWindowDays,
    DateTime? now,
  }) {
    return lots
        .map(
          (entry) => AlertLotItem(
            item: entry,
            status: StockStatusEvaluator.evaluateLot(
              currentQuantity: entry.balance,
              expiryDate: entry.expiryDate,
              warningWindowDays: warningWindowDays,
              now: now,
            ),
          ),
        )
        .where(
          (alert) =>
              alert.status == StockStatus.expired ||
              alert.status == StockStatus.expiringSoon,
        )
        .toList();
  }
}
