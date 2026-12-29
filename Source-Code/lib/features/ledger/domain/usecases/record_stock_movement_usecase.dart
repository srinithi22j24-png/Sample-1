import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../inventory/domain/seed_models.dart';
import '../repositories/ledger_repository.dart';
import '../stock_transaction.dart';
import '../stock_transaction_type.dart';

class RecordStockMovementParams {
  const RecordStockMovementParams({
    required this.transactionId,
    required this.lot,
    required this.type,
    required this.quantity,
    this.unitCostMinorPerUnit,
    this.referenceNo,
    this.fieldOrParty,
    required this.occurredAt,
    this.notes,
  });

  final String transactionId;
  final SeedLot lot;
  final StockTransactionType type;
  final StockQuantity quantity;
  final int? unitCostMinorPerUnit;
  final String? referenceNo;
  final String? fieldOrParty;
  final DateTime occurredAt;
  final String? notes;
}

class RecordStockMovementUseCase {
  const RecordStockMovementUseCase(this._repository);

  final LedgerRepository _repository;

  Future<void> call(RecordStockMovementParams params) {
    if (params.quantity.kind != params.lot.unitKind) {
      throw UnitMismatchException(params.lot.unitKind, params.quantity.kind);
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

    return _repository.recordTransaction(
      StockTransaction(
        id: params.transactionId,
        cropId: params.lot.cropId,
        seedId: params.lot.seedId,
        seedLotId: params.lot.id,
        type: params.type,
        quantityDelta: signedDelta,
        unitCostMinorPerUnit: params.unitCostMinorPerUnit,
        referenceNo: (refNo == null || refNo.isEmpty) ? null : refNo,
        fieldOrParty: (party == null || party.isEmpty) ? null : party,
        occurredAt: params.occurredAt,
        notes: (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
        createdAt: params.occurredAt,
        updatedAt: params.occurredAt,
      ),
    );
  }
}
