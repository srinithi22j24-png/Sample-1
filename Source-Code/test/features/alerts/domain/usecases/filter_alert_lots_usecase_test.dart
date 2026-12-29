import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/utils/stock_quantity.dart';
import 'package:seed_stock_register/core/utils/stock_status.dart';
import 'package:seed_stock_register/features/alerts/domain/usecases/filter_alert_lots_usecase.dart';
import 'package:seed_stock_register/features/inventory/domain/seed_models.dart';

void main() {
  final today = DateTime(2026, 12, 29);

  SeedLotWithBalance buildLot(String id, DateTime? expiry, StockQuantity qty) {
    return SeedLotWithBalance(
      lot: SeedLot(
        id: id,
        cropId: 'crop-1',
        seedId: 'seed-1',
        lotNumber: id,
        unitKind: qty.kind,
        acquiredAt: today,
        expiryDate: expiry,
        createdAt: today,
        updatedAt: today,
      ),
      balance: qty,
    );
  }

  test('returns only expired and expiring-soon lots with derived stock', () {
    const useCase = FilterAlertLotsUseCase();
    final lots = [
      buildLot(
        'expired',
        today.subtract(const Duration(days: 2)),
        const WeightQuantity(1000),
      ),
      buildLot(
        'soon',
        today.add(const Duration(days: 10)),
        const PacketQuantity(3),
      ),
      buildLot(
        'fresh',
        today.add(const Duration(days: 90)),
        const WeightQuantity(5000),
      ),
      buildLot(
        'empty-expired',
        today.subtract(const Duration(days: 5)),
        const PacketQuantity(0),
      ),
    ];

    final alerts = useCase(lots: lots, warningWindowDays: 30, now: today);
    expect(alerts.map((a) => a.item.id).toList(), ['expired', 'soon']);
    expect(alerts[0].status, StockStatus.expired);
    expect(alerts[1].status, StockStatus.expiringSoon);
  });
}
