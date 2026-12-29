import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../ledger/domain/stock_transaction.dart';
import '../../../ledger/domain/stock_transaction_type.dart';
import '../repositories/inventory_repository.dart';
import '../seed_models.dart';

class CreateSeedLotParams {
  const CreateSeedLotParams({
    required this.lotId,
    required this.openingTransactionId,
    required this.seed,
    required this.lotNumber,
    required this.openingQuantity,
    this.supplierId,
    this.storageLocationId,
    this.unitCostMinorPerUnit,
    this.germinationPercent,
    required this.acquiredAt,
    this.expiryDate,
    this.notes,
  });

  final String lotId;
  final String openingTransactionId;
  final Seed seed;
  final String lotNumber;
  final StockQuantity openingQuantity;
  final String? supplierId;
  final String? storageLocationId;
  final int? unitCostMinorPerUnit;
  final double? germinationPercent;
  final DateTime acquiredAt;
  final DateTime? expiryDate;
  final String? notes;
}

class CreateSeedLotUseCase {
  const CreateSeedLotUseCase(this._repository);

  final InventoryRepository _repository;

  Future<void> call(CreateSeedLotParams params) {
    final lotNumber = params.lotNumber.trim();
    if (lotNumber.isEmpty) {
      throw const DomainValidationException('Lot number is required.');
    }
    if (params.openingQuantity.kind != params.seed.unitKind) {
      throw UnitMismatchException(
        params.seed.unitKind,
        params.openingQuantity.kind,
      );
    }
    if (params.openingQuantity.isNegative) {
      throw const DomainValidationException(
        'Opening stock cannot be negative.',
      );
    }
    final germination = params.germinationPercent;
    if (germination != null && (germination < 0 || germination > 100)) {
      throw const DomainValidationException(
        'Germination percentage must be between 0 and 100.',
      );
    }

    final cleanNotes = params.notes?.trim();
    final notesValue =
        (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes;

    final lot = SeedLot(
      id: params.lotId,
      cropId: params.seed.cropId,
      seedId: params.seed.id,
      supplierId: params.supplierId,
      storageLocationId: params.storageLocationId,
      lotNumber: lotNumber,
      unitKind: params.seed.unitKind,
      unitCostMinorPerUnit: params.unitCostMinorPerUnit,
      germinationPercent: germination,
      acquiredAt: params.acquiredAt,
      expiryDate: params.expiryDate,
      notes: notesValue,
      createdAt: params.acquiredAt,
      updatedAt: params.acquiredAt,
    );

    final openingTx = params.openingQuantity.isPositive
        ? StockTransaction(
            id: params.openingTransactionId,
            cropId: params.seed.cropId,
            seedId: params.seed.id,
            seedLotId: lot.id,
            type: StockTransactionType.openingIn,
            quantityDelta: params.openingQuantity,
            unitCostMinorPerUnit: params.unitCostMinorPerUnit,
            occurredAt: params.acquiredAt,
            notes: notesValue,
            createdAt: params.acquiredAt,
            updatedAt: params.acquiredAt,
          )
        : null;

    return _repository.createSeedLot(
      lot: lot,
      openingTransaction: openingTx,
    );
  }
}
