import 'package:drift/drift.dart';

import 'crops_table.dart';

@DataClassName('SeedRow')
@TableIndex(
  name: 'idx_seeds_crop_variety',
  columns: {#cropId, #varietyName},
  unique: true,
)
@TableIndex(name: 'idx_seeds_archived', columns: {#isArchived})
class Seeds extends Table {
  TextColumn get id => text()();
  TextColumn get cropId => text().references(
        Crops,
        #id,
        onDelete: KeyAction.restrict,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get varietyName => text().withLength(min: 1, max: 120)();
  TextColumn get stockUnitKind => text().withDefault(const Constant('weight'))();
  TextColumn get defaultUnit => text().withDefault(const Constant('kg'))();
  IntColumn get lowStockThresholdGrams => integer().nullable()();
  IntColumn get lowStockThresholdPackets => integer().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        "CHECK (stock_unit_kind IN ('weight', 'packet'))",
        "CHECK ((stock_unit_kind = 'weight' AND low_stock_threshold_grams IS NOT NULL AND low_stock_threshold_grams >= 0 AND low_stock_threshold_packets IS NULL) OR (stock_unit_kind = 'packet' AND low_stock_threshold_packets IS NOT NULL AND low_stock_threshold_packets >= 0 AND low_stock_threshold_grams IS NULL))",
      ];
}
