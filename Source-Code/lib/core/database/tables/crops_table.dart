import 'package:drift/drift.dart';

@DataClassName('CropRow')
@TableIndex(name: 'idx_crops_name', columns: {#name}, unique: true)
@TableIndex(name: 'idx_crops_archived_name', columns: {#isArchived, #name})
class Crops extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get category => text().nullable()();
  TextColumn get stockUnitKind => text().withDefault(const Constant('weight'))();
  TextColumn get defaultUnit => text().withDefault(const Constant('kg'))();
  TextColumn get notes => text().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        "CHECK (stock_unit_kind IN ('weight', 'packet'))",
      ];
}
