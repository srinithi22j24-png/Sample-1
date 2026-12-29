import 'package:drift/drift.dart';

import 'crops_table.dart';
import 'seeds_table.dart';
import 'storage_locations_table.dart';
import 'suppliers_table.dart';

/// Physical seed lot metadata ONLY.
///
/// Balances are NEVER stored or edited on this table; every lot balance is
/// strictly derived from `stock_transactions` (`SUM(grams_delta)` for weight
/// lots or `SUM(packets_delta)` for packet lots).
@DataClassName('SeedLotRow')
@TableIndex(name: 'idx_seed_lots_crop_expiry', columns: {#cropId, #expiryDate})
@TableIndex(name: 'idx_seed_lots_seed_expiry', columns: {#seedId, #expiryDate})
@TableIndex(name: 'idx_seed_lots_lot_number', columns: {#lotNumber})
@TableIndex(name: 'idx_seed_lots_supplier', columns: {#supplierId})
@TableIndex(name: 'idx_seed_lots_location', columns: {#storageLocationId})
@TableIndex(name: 'idx_seed_lots_archived', columns: {#isArchived})
class SeedLots extends Table {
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
  TextColumn get supplierId => text().nullable().references(
        Suppliers,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get storageLocationId => text().nullable().references(
        StorageLocations,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get lotNumber => text().withLength(min: 1, max: 80)();
  TextColumn get stockUnitKind => text().withDefault(const Constant('weight'))();
  IntColumn get unitCostMinorPerUnit => integer().nullable()();
  RealColumn get germinationPercent => real().nullable()();
  DateTimeColumn get acquiredAt => dateTime()();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  DateTimeColumn get lastTestedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        "CHECK (stock_unit_kind IN ('weight', 'packet'))",
        'CHECK (germination_percent IS NULL OR (germination_percent >= 0 AND germination_percent <= 100))',
      ];
}
