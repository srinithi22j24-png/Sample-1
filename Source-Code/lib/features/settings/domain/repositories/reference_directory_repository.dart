import '../directory_models.dart';

abstract interface class ReferenceDirectoryRepository {
  Stream<List<Supplier>> watchSuppliers();
  Future<void> saveSupplier(Supplier supplier);

  Stream<List<StorageLocation>> watchStorageLocations();
  Future<void> saveStorageLocation(StorageLocation location);
}
