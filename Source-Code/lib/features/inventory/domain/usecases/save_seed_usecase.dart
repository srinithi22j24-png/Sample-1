import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../repositories/inventory_repository.dart';

class SaveSeedParams {
  const SaveSeedParams({
    required this.seedId,
    required this.cropName,
    required this.varietyName,
    required this.unitKind,
    this.defaultWeightUnit = WeightUnit.kilogram,
    required this.lowStockThreshold,
    this.notes,
  });

  final String seedId;
  final String cropName;
  final String varietyName;
  final StockUnitKind unitKind;
  final WeightUnit defaultWeightUnit;
  final StockQuantity lowStockThreshold;
  final String? notes;
}

class SaveSeedUseCase {
  const SaveSeedUseCase(this._repository);

  final InventoryRepository _repository;

  Future<void> call(SaveSeedParams params) {
    final crop = params.cropName.trim();
    final variety = params.varietyName.trim();
    if (crop.isEmpty) {
      throw const DomainValidationException('Crop name is required.');
    }
    if (variety.isEmpty) {
      throw const DomainValidationException('Variety name is required.');
    }
    if (params.lowStockThreshold.kind != params.unitKind) {
      throw UnitMismatchException(
        params.unitKind,
        params.lowStockThreshold.kind,
      );
    }
    if (params.lowStockThreshold.isNegative) {
      throw const DomainValidationException(
        'Low-stock threshold cannot be negative.',
      );
    }

    final cleanNotes = params.notes?.trim();
    return _repository.saveSeedWithCropName(
      seedId: params.seedId,
      cropName: crop,
      varietyName: variety,
      unitKind: params.unitKind,
      defaultWeightUnit: params.defaultWeightUnit,
      lowStockThreshold: params.lowStockThreshold,
      notes: (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
    );
  }
}
