import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/stock_status.dart';
import '../seed_models.dart';

class SeedInventorySummary {
  const SeedInventorySummary({
    required this.seed,
    required this.lotCount,
    required this.totalQuantity,
    required this.status,
  });

  final Seed seed;
  final int lotCount;
  final StockQuantity totalQuantity;
  final StockStatus status;
}

class BuildInventorySummariesUseCase {
  const BuildInventorySummariesUseCase();

  List<SeedInventorySummary> call({
    required List<Seed> seeds,
    required List<SeedLotWithBalance> lots,
    required int expiryWarningDays,
    String query = '',
    DateTime? now,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final filteredSeeds = normalizedQuery.isEmpty
        ? seeds
        : seeds
            .where(
              (s) =>
                  s.cropName.toLowerCase().contains(normalizedQuery) ||
                  s.varietyName.toLowerCase().contains(normalizedQuery),
            )
            .toList();

    return filteredSeeds.map((seed) {
      final seedLots = lots.where((item) => item.seedId == seed.id).toList();
      final totalQty = seedLots.fold<StockQuantity>(
        StockQuantity.fromRaw(kind: seed.unitKind, value: 0),
        (sum, item) => sum + item.balance,
      );
      final lotStatuses = seedLots
          .map(
            (item) => StockStatusEvaluator.evaluateLot(
              currentQuantity: item.balance,
              expiryDate: item.expiryDate,
              warningWindowDays: expiryWarningDays,
              now: now,
            ),
          )
          .toList();
      final overallStatus = StockStatusEvaluator.evaluateSeed(
        totalQuantity: totalQty,
        lowStockThreshold: seed.lowStockThreshold,
        hasExpiredStock: lotStatuses.contains(StockStatus.expired),
        hasExpiringSoonStock: lotStatuses.contains(StockStatus.expiringSoon),
      );

      return SeedInventorySummary(
        seed: seed,
        lotCount: seedLots.length,
        totalQuantity: totalQty,
        status: overallStatus,
      );
    }).toList();
  }
}
