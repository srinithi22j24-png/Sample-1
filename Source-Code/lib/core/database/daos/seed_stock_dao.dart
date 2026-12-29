import 'package:drift/drift.dart';

import '../../utils/balance_timeline_validator.dart';
import '../../utils/stock_quantity.dart';
import '../app_database.dart';
import '../tables/crops_table.dart';
import '../tables/seed_lots_table.dart';
import '../tables/seeds_table.dart';
import '../tables/stock_transactions_table.dart';
import '../tables/storage_locations_table.dart';
import '../tables/suppliers_table.dart';

part 'seed_stock_dao.g.dart';

class SeedWithCropRow {
  const SeedWithCropRow({required this.seed, required this.crop});

  final SeedRow seed;
  final CropRow crop;
}

/// Seed lot metadata paired with its balance derived strictly from
/// `stock_transactions` (`SUM(grams_delta)` or `SUM(packets_delta)`).
class SeedLotWithBalanceRow {
  const SeedLotWithBalanceRow({
    required this.lot,
    required this.derivedGrams,
    required this.derivedPackets,
  });

  final SeedLotRow lot;
  final int derivedGrams;
  final int derivedPackets;
}

@DriftAccessor(
  tables: [
    Crops,
    Seeds,
    Suppliers,
    StorageLocations,
    SeedLots,
    StockTransactions,
  ],
)
class SeedStockDao extends DatabaseAccessor<AppDatabase>
    with _$SeedStockDaoMixin {
  SeedStockDao(super.db);

  // --- Crops ---

  Stream<List<CropRow>> watchCrops({bool includeArchived = false}) {
    final query = select(crops)..orderBy([(t) => OrderingTerm.asc(t.name)]);
    if (!includeArchived) {
      query.where((t) => t.isArchived.equals(false));
    }
    return query.watch();
  }

  Future<CropRow?> findCropByNameInsensitive(String name) async {
    final normalized = name.trim().toLowerCase();
    final rows = await select(crops).get();
    for (final row in rows) {
      if (row.name.trim().toLowerCase() == normalized) return row;
    }
    return null;
  }

  Future<void> upsertCrop(CropsCompanion entry) {
    return into(crops).insertOnConflictUpdate(entry);
  }

  Future<CropRow> ensureCrop({
    required String id,
    required String name,
    StockUnitKind unitKind = StockUnitKind.weight,
    String defaultUnit = 'kg',
  }) {
    return transaction(() async {
      final existing = await findCropByNameInsensitive(name);
      if (existing != null) return existing;

      final now = DateTime.now();
      final companion = CropsCompanion.insert(
        id: id,
        name: name.trim(),
        stockUnitKind: Value(unitKind.code),
        defaultUnit: Value(defaultUnit),
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      await into(crops).insert(companion);
      return (select(crops)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // --- Seeds (Varieties) ---

  Stream<List<SeedWithCropRow>> watchSeedsWithCrop({
    bool includeArchived = false,
  }) {
    final query = select(seeds).join([
      innerJoin(crops, crops.id.equalsExp(seeds.cropId)),
    ])
      ..orderBy([
        OrderingTerm.asc(crops.name),
        OrderingTerm.asc(seeds.varietyName),
      ]);
    if (!includeArchived) {
      query.where(seeds.isArchived.equals(false));
    }
    return query.watch().map(
          (rows) => rows
              .map(
                (r) => SeedWithCropRow(
                  seed: r.readTable(seeds),
                  crop: r.readTable(crops),
                ),
              )
              .toList(),
        );
  }

  Stream<SeedWithCropRow?> watchSeedWithCropById(String seedId) {
    final query = select(seeds).join([
      innerJoin(crops, crops.id.equalsExp(seeds.cropId)),
    ])
      ..where(seeds.id.equals(seedId));

    return query.watchSingleOrNull().map(
          (row) => row == null
              ? null
              : SeedWithCropRow(
                  seed: row.readTable(seeds),
                  crop: row.readTable(crops),
                ),
        );
  }

  Future<void> upsertSeed(SeedsCompanion entry) {
    return into(seeds).insertOnConflictUpdate(entry);
  }

  Future<void> setSeedArchived(String seedId, {required bool archived}) {
    return (update(seeds)..where((t) => t.id.equals(seedId))).write(
      SeedsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // --- Seed Lots (balances ALWAYS derived from `stock_transactions`) ---

  Stream<List<SeedLotWithBalanceRow>> watchSeedLotsWithBalance({
    String? seedId,
    bool includeArchived = false,
  }) {
    final conditions = <String>[];
    final variables = <Variable<Object>>[];

    if (seedId != null) {
      conditions.add('l.seed_id = ?');
      variables.add(Variable.withString(seedId));
    }
    if (!includeArchived) {
      conditions.add('l.is_archived = 0');
    }

    final whereClause =
        conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';

    return customSelect(
      '''
      SELECT
        l.id,
        l.crop_id,
        l.seed_id,
        l.supplier_id,
        l.storage_location_id,
        l.lot_number,
        l.stock_unit_kind,
        l.unit_cost_minor_per_unit,
        l.germination_percent,
        l.acquired_at,
        l.expiry_date,
        l.last_tested_at,
        l.notes,
        l.is_archived,
        l.created_at,
        l.updated_at,
        COALESCE(SUM(t.grams_delta), 0) AS derived_grams,
        COALESCE(SUM(t.packets_delta), 0) AS derived_packets
      FROM seed_lots l
      LEFT JOIN stock_transactions t ON t.seed_lot_id = l.id
      $whereClause
      GROUP BY l.id
      ORDER BY l.expiry_date IS NULL, l.expiry_date ASC, l.lot_number ASC
      ''',
      variables: variables,
      readsFrom: {seedLots, stockTransactions},
    ).watch().map((rows) => rows.map(_mapLotWithBalance).toList());
  }

  Stream<SeedLotWithBalanceRow?> watchSeedLotWithBalanceById(String seedLotId) {
    return customSelect(
      '''
      SELECT
        l.id,
        l.crop_id,
        l.seed_id,
        l.supplier_id,
        l.storage_location_id,
        l.lot_number,
        l.stock_unit_kind,
        l.unit_cost_minor_per_unit,
        l.germination_percent,
        l.acquired_at,
        l.expiry_date,
        l.last_tested_at,
        l.notes,
        l.is_archived,
        l.created_at,
        l.updated_at,
        COALESCE(SUM(t.grams_delta), 0) AS derived_grams,
        COALESCE(SUM(t.packets_delta), 0) AS derived_packets
      FROM seed_lots l
      LEFT JOIN stock_transactions t ON t.seed_lot_id = l.id
      WHERE l.id = ?
      GROUP BY l.id
      ''',
      variables: [Variable.withString(seedLotId)],
      readsFrom: {seedLots, stockTransactions},
    ).watchSingleOrNull().map(
          (row) => row == null ? null : _mapLotWithBalance(row),
        );
  }

  SeedLotWithBalanceRow _mapLotWithBalance(QueryRow row) {
    return SeedLotWithBalanceRow(
      lot: SeedLotRow(
        id: row.read<String>('id'),
        cropId: row.read<String>('crop_id'),
        seedId: row.read<String>('seed_id'),
        supplierId: row.readNullable<String>('supplier_id'),
        storageLocationId: row.readNullable<String>('storage_location_id'),
        lotNumber: row.read<String>('lot_number'),
        stockUnitKind: row.read<String>('stock_unit_kind'),
        unitCostMinorPerUnit: row.readNullable<int>('unit_cost_minor_per_unit'),
        germinationPercent: row.readNullable<double>('germination_percent'),
        acquiredAt: row.read<DateTime>('acquired_at'),
        expiryDate: row.readNullable<DateTime>('expiry_date'),
        lastTestedAt: row.readNullable<DateTime>('last_tested_at'),
        notes: row.readNullable<String>('notes'),
        isArchived: row.read<bool>('is_archived'),
        createdAt: row.read<DateTime>('created_at'),
        updatedAt: row.read<DateTime>('updated_at'),
      ),
      derivedGrams: row.read<int>('derived_grams'),
      derivedPackets: row.read<int>('derived_packets'),
    );
  }

  /// Creates a seed lot metadata row and optionally validates & inserts its
  /// opening stock entry atomically inside one database transaction.
  Future<void> createSeedLotWithOpeningStock({
    required SeedLotsCompanion lot,
    StockTransactionsCompanion? openingTransaction,
  }) {
    return transaction(() async {
      final seed = await (select(seeds)
            ..where((t) => t.id.equals(lot.seedId.value)))
          .getSingle();

      final seedKind = StockUnitKind.fromCode(seed.stockUnitKind);
      final lotKind = StockUnitKind.fromCode(lot.stockUnitKind.value);
      if (seedKind != lotKind) {
        throw UnitMismatchException(seedKind, lotKind);
      }

      if (openingTransaction != null) {
        final delta = _validateAndExtractDelta(openingTransaction, lotKind);
        final occurredAt = openingTransaction.occurredAt.value;
        final createdAt = openingTransaction.createdAt.present
            ? openingTransaction.createdAt.value
            : DateTime.now();

        BalanceTimelineValidator.validate(
          seedLotId: lot.id.value,
          unitKind: lotKind,
          entries: [
            LedgerTimelineEntry(
              id: openingTransaction.id.value,
              occurredAt: occurredAt,
              createdAt: createdAt,
              quantityDelta: delta,
            ),
          ],
        );
      }

      await into(seedLots).insert(lot);
      if (openingTransaction != null) {
        await into(stockTransactions).insert(openingTransaction);
      }
    });
  }

  // --- Stock Transactions (Immutable-Balance Ledger — Single Source of Truth) ---

  Stream<List<StockTransactionRow>> watchTransactions({
    String? cropId,
    String? seedId,
    String? seedLotId,
    int? limit,
  }) {
    final query = select(stockTransactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredAt),
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    if (cropId != null) {
      query.where((t) => t.cropId.equals(cropId));
    }
    if (seedId != null) {
      query.where((t) => t.seedId.equals(seedId));
    }
    if (seedLotId != null) {
      query.where((t) => t.seedLotId.equals(seedLotId));
    }
    if (limit != null) {
      query.limit(limit);
    }
    return query.watch();
  }

  Stream<StockTransactionRow?> watchTransactionById(String transactionId) {
    return (select(stockTransactions)
          ..where((t) => t.id.equals(transactionId)))
        .watchSingleOrNull();
  }

  /// Validates the full chronological running balance of the lot and inserts
  /// the transaction atomically inside ONE database transaction.
  ///
  /// Rejects any addition, usage, adjustment, or backdated entry that would
  /// cause a negative balance on any date.
  Future<void> recordTransaction({
    required StockTransactionsCompanion entry,
  }) {
    return transaction(() async {
      final seedLotId = entry.seedLotId.value;
      final lot = await (select(seedLots)
            ..where((t) => t.id.equals(seedLotId)))
          .getSingle();

      final lotKind = StockUnitKind.fromCode(lot.stockUnitKind);
      final delta = _validateAndExtractDelta(entry, lotKind);
      final now = DateTime.now();
      final createdAt = entry.createdAt.present ? entry.createdAt.value : now;

      final existingEntries = await _loadTimelineEntries(seedLotId, lotKind);
      final candidate = LedgerTimelineEntry(
        id: entry.id.value,
        occurredAt: entry.occurredAt.value,
        createdAt: createdAt,
        quantityDelta: delta,
      );

      BalanceTimelineValidator.validate(
        seedLotId: seedLotId,
        unitKind: lotKind,
        entries: [...existingEntries, candidate],
      );

      await into(stockTransactions).insert(
        entry.copyWith(
          cropId: Value(lot.cropId),
          seedId: Value(lot.seedId),
          createdAt: Value(createdAt),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Validates the full chronological running balance after editing an entry
  /// (covering quantity, type, date/backdating, or lot reassignment) and saves
  /// atomically inside ONE database transaction.
  ///
  /// If the transaction moves between lots, BOTH the source lot and the target
  /// lot timelines are validated inside the same transaction.
  Future<void> updateTransaction({
    required StockTransactionsCompanion entry,
  }) {
    return transaction(() async {
      final txId = entry.id.value;
      final original = await (select(stockTransactions)
            ..where((t) => t.id.equals(txId)))
          .getSingle();

      final targetLotId = entry.seedLotId.value;
      final targetLot = await (select(seedLots)
            ..where((t) => t.id.equals(targetLotId)))
          .getSingle();
      final targetKind = StockUnitKind.fromCode(targetLot.stockUnitKind);
      final newDelta = _validateAndExtractDelta(entry, targetKind);

      final updatedCandidate = LedgerTimelineEntry(
        id: txId,
        occurredAt: entry.occurredAt.value,
        createdAt: original.createdAt,
        quantityDelta: newDelta,
      );

      if (original.seedLotId == targetLotId) {
        final existing = await _loadTimelineEntries(targetLotId, targetKind);
        final projected = existing
            .map((e) => e.id == txId ? updatedCandidate : e)
            .toList();
        BalanceTimelineValidator.validate(
          seedLotId: targetLotId,
          unitKind: targetKind,
          entries: projected,
        );
      } else {
        // Validate source lot without the moved entry.
        final sourceLot = await (select(seedLots)
              ..where((t) => t.id.equals(original.seedLotId)))
            .getSingle();
        final sourceKind = StockUnitKind.fromCode(sourceLot.stockUnitKind);
        final sourceEntries =
            await _loadTimelineEntries(original.seedLotId, sourceKind);
        BalanceTimelineValidator.validate(
          seedLotId: original.seedLotId,
          unitKind: sourceKind,
          entries: sourceEntries.where((e) => e.id != txId),
        );

        // Validate target lot with the moved entry.
        final targetEntries =
            await _loadTimelineEntries(targetLotId, targetKind);
        BalanceTimelineValidator.validate(
          seedLotId: targetLotId,
          unitKind: targetKind,
          entries: [...targetEntries, updatedCandidate],
        );
      }

      await (update(stockTransactions)..where((t) => t.id.equals(txId))).write(
        entry.copyWith(
          cropId: Value(targetLot.cropId),
          seedId: Value(targetLot.seedId),
          createdAt: Value(original.createdAt),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// Validates that deleting [transactionId] never causes a negative balance on
  /// any date for its lot, then deletes it atomically inside ONE DB transaction.
  Future<void> deleteTransaction(String transactionId) {
    return transaction(() async {
      final original = await (select(stockTransactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingle();

      final lot = await (select(seedLots)
            ..where((t) => t.id.equals(original.seedLotId)))
          .getSingle();
      final lotKind = StockUnitKind.fromCode(lot.stockUnitKind);

      final existing = await _loadTimelineEntries(original.seedLotId, lotKind);
      final remaining = existing.where((e) => e.id != transactionId);

      BalanceTimelineValidator.validate(
        seedLotId: original.seedLotId,
        unitKind: lotKind,
        entries: remaining,
      );

      await (delete(stockTransactions)
            ..where((t) => t.id.equals(transactionId)))
          .go();
    });
  }

  StockQuantity _validateAndExtractDelta(
    StockTransactionsCompanion entry,
    StockUnitKind lotKind,
  ) {
    final txKind = StockUnitKind.fromCode(entry.stockUnitKind.value);
    if (lotKind != txKind) {
      throw UnitMismatchException(lotKind, txKind);
    }

    final grams = entry.gramsDelta.present ? entry.gramsDelta.value : null;
    final packets =
        entry.packetsDelta.present ? entry.packetsDelta.value : null;

    return switch (lotKind) {
      StockUnitKind.weight => () {
          if (grams == null || grams == 0 || packets != null) {
            throw ArgumentError(
              'Weight transaction must specify a non-zero gramsDelta and null packetsDelta.',
            );
          }
          return WeightQuantity(grams);
        }(),
      StockUnitKind.packet => () {
          if (packets == null || packets == 0 || grams != null) {
            throw ArgumentError(
              'Packet transaction must specify a non-zero packetsDelta and null gramsDelta.',
            );
          }
          return PacketQuantity(packets);
        }(),
    };
  }

  Future<List<LedgerTimelineEntry>> _loadTimelineEntries(
    String seedLotId,
    StockUnitKind kind,
  ) async {
    final rows = await (select(stockTransactions)
          ..where((t) => t.seedLotId.equals(seedLotId)))
        .get();

    return rows.map((row) {
      final delta = switch (kind) {
        StockUnitKind.weight => WeightQuantity(row.gramsDelta ?? 0),
        StockUnitKind.packet => PacketQuantity(row.packetsDelta ?? 0),
      };
      return LedgerTimelineEntry(
        id: row.id,
        occurredAt: row.occurredAt,
        createdAt: row.createdAt,
        quantityDelta: delta,
      );
    }).toList();
  }

  // --- Suppliers & Storage Locations ---

  Stream<List<SupplierRow>> watchSuppliers() {
    return (select(suppliers)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<void> upsertSupplier(SuppliersCompanion entry) {
    return into(suppliers).insertOnConflictUpdate(entry);
  }

  Stream<List<StorageLocationRow>> watchStorageLocations() {
    return (select(storageLocations)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<void> upsertStorageLocation(StorageLocationsCompanion entry) {
    return into(storageLocations).insertOnConflictUpdate(entry);
  }
}
