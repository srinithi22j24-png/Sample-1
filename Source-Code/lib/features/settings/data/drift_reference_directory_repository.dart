import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/seed_stock_dao.dart';
import '../domain/directory_models.dart';
import '../domain/repositories/reference_directory_repository.dart';

class DriftReferenceDirectoryRepository
    implements ReferenceDirectoryRepository {
  DriftReferenceDirectoryRepository(this._dao);

  final SeedStockDao _dao;

  @override
  Stream<List<Supplier>> watchSuppliers() {
    return _dao
        .watchSuppliers()
        .map((rows) => rows.map(_mapSupplier).toList());
  }

  @override
  Future<void> saveSupplier(Supplier supplier) {
    return _dao.upsertSupplier(
      SuppliersCompanion(
        id: Value(supplier.id),
        name: Value(supplier.name.trim()),
        phone: Value(supplier.phone),
        address: Value(supplier.address),
        notes: Value(supplier.notes),
        createdAt: Value(supplier.createdAt),
        updatedAt: Value(supplier.updatedAt),
      ),
    );
  }

  @override
  Stream<List<StorageLocation>> watchStorageLocations() {
    return _dao
        .watchStorageLocations()
        .map((rows) => rows.map(_mapLocation).toList());
  }

  @override
  Future<void> saveStorageLocation(StorageLocation location) {
    return _dao.upsertStorageLocation(
      StorageLocationsCompanion(
        id: Value(location.id),
        name: Value(location.name.trim()),
        description: Value(location.description),
        createdAt: Value(location.createdAt),
        updatedAt: Value(location.updatedAt),
      ),
    );
  }

  Supplier _mapSupplier(SupplierRow row) {
    return Supplier(
      id: row.id,
      name: row.name,
      phone: row.phone,
      address: row.address,
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  StorageLocation _mapLocation(StorageLocationRow row) {
    return StorageLocation(
      id: row.id,
      name: row.name,
      description: row.description,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
