import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../inventory/domain/seed_models.dart';
import '../repositories/ledger_repository.dart';
import '../stock_transaction.dart';
import '../stock_transaction_type.dart';

class UpdateStockMovementParams {
  const UpdateStockMovementParams({
    required this.existingTransaction,
    required this.targetLot,
    required this.type,
    required this.quantity,
    this.unitCostMinorPerUnit,
    this.referenceNo,
    this.fieldOrParty,
    required this.occurredAt,
    this.notes,
  });

  final StockTransaction existingTransaction;
  final SeedLot targetLot;
  final StockTransactionType type;
  final StockQuantity quantity;
  final int? unitCostMinorPerUnit;
  final String? referenceNo;
  final String? fieldOrParty;
  final DateTime occurredAt;
  final String? notes;
}

class UpdateStockMovementUseCase {
  const UpdateStockMovementUseCase(this._repository);

  final LedgerRepository _repository;

  Future<void> call(UpdateStockMovementParams params) {
    if (params.quantity.kind != params.targetLot.unitKind) {
      throw UnitMismatchException(
        params.targetLot.unitKind,
        params.quantity.kind,
      );
    }
    if (params.quantity.isZero) {
      throw const DomainValidationException('Quantity must be non-zero.');
    }
    if (params.type != StockTransactionType.adjustment &&
        params.quantity.isNegative) {
      throw const DomainValidationException(
        'Enter a positive quantity for this movement type.',
      );
    }

    final signedDelta = params.type.toSignedDelta(params.quantity);
    final party = params.fieldOrParty?.trim();
    final refNo = params.referenceNo?.trim();
    final cleanNotes = params.notes?.trim();

    return _repository.updateTransaction(
      StockTransaction(
        id: params.existingTransaction.id,
        cropId: params.targetLot.cropId,
        seedId: params.targetLot.seedId,
        seedLotId: params.targetLot.id,
        type: params.type,
        quantityDelta: signedDelta,
        unitCostMinorPerUnit: params.unitCostMinorPerUnit,
        referenceNo: (refNo == null || refNo.isEmpty) ? null : refNo,
        fieldOrParty: (party == null || party.isEmpty) ? null : party,
        occurredAt: params.occurredAt,
        notes: (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
        createdAt: params.existingTransaction.createdAt,
        updatedAt: DateTime.now(),
      ),
    );
  }
}
