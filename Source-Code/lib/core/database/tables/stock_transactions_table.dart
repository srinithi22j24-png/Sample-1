import 'package:drift/drift.dart';

import 'crops_table.dart';
import 'seed_lots_table.dart';
import 'seeds_table.dart';

/// Immutable-balance stock movement ledger.
/// Named `stock_transactions` in SQLite to avoid the reserved keyword `TRANSACTION`.
/// Weight deltas (`grams_delta`) and packet deltas (`packets_delta`) are stored
/// as separate mutually-exclusive INTEGER columns so they can never be summed together.
/// Adjustment entries (`tx_type = 'adjustment'`) require both `adjustment_kind`
/// (`spoilage | loss | physical_count`) and a non-empty `adjustment_reason`.
@DataClassName('StockTransactionRow')
@TableIndex(
  name: 'idx_stock_tx_lot_occurred',
  columns: {#seedLotId, #occurredAt},
)
@TableIndex(
  name: 'idx_stock_tx_seed_occurred',
  columns: {#seedId, #occurredAt},
)
@TableIndex(
  name: 'idx_stock_tx_crop_occurred',
  columns: {#cropId, #occurredAt},
)
@TableIndex(
  name: 'idx_stock_tx_type_occurred',
  columns: {#txType, #occurredAt},
)
class StockTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get cropId => text().references(
        Crops,
        #id,
        onDelete: KeyAction.restrict,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get seedId => text().references(
        Seeds,
        #id,
        onDelete: KeyAction.restrict,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get seedLotId => text().references(
        SeedLots,
        #id,
        onDelete: KeyAction.restrict,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get stockUnitKind => text().withDefault(const Constant('weight'))();
  TextColumn get txType => text()();
  IntColumn get gramsDelta => integer().nullable()();
  IntColumn get packetsDelta => integer().nullable()();
  TextColumn get adjustmentKind => text().nullable()();
  TextColumn get adjustmentReason => text().nullable()();
  IntColumn get unitCostMinorPerUnit => integer().nullable()();
  TextColumn get referenceNo => text().nullable()();
  TextColumn get fieldOrParty => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        "CHECK (stock_unit_kind IN ('weight', 'packet'))",
        "CHECK ((stock_unit_kind = 'weight' AND grams_delta IS NOT NULL AND grams_delta != 0 AND packets_delta IS NULL) OR (stock_unit_kind = 'packet' AND packets_delta IS NOT NULL AND packets_delta != 0 AND grams_delta IS NULL))",
        "CHECK (adjustment_kind IS NULL OR adjustment_kind IN ('spoilage', 'loss', 'physical_count'))",
        "CHECK ((tx_type != 'adjustment' AND adjustment_kind IS NULL AND adjustment_reason IS NULL) OR (tx_type = 'adjustment' AND adjustment_kind IS NOT NULL AND adjustment_reason IS NOT NULL AND length(trim(adjustment_reason)) > 0))",
        "CHECK (adjustment_kind IS NULL OR adjustment_kind = 'physical_count' OR COALESCE(grams_delta, packets_delta) < 0)",
      ];
}
