import 'package:drift/drift.dart';

@DataClassName('StorageLocationRow')
@TableIndex(name: 'idx_storage_locations_name', columns: {#name}, unique: true)
class StorageLocations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
