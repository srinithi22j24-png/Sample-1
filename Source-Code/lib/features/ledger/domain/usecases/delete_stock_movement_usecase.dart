import '../repositories/ledger_repository.dart';

class DeleteStockMovementUseCase {
  const DeleteStockMovementUseCase(this._repository);

  final LedgerRepository _repository;

  Future<void> call(String transactionId) {
    return _repository.deleteTransaction(transactionId);
  }
}
