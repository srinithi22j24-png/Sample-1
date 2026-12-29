import '../repositories/inventory_repository.dart';

class ArchiveSeedUseCase {
  const ArchiveSeedUseCase(this._repository);

  final InventoryRepository _repository;

  Future<void> call(String seedId, {required bool archived}) {
    return _repository.setSeedArchived(seedId, archived: archived);
  }
}
