import '../stock_transaction.dart';

abstract interface class LedgerRepository {
  Stream<List<StockTransaction>> watchTransactions({
    String? cropId,
    String? seedId,
    String? seedLotId,
    int? limit,
  });

  Stream<StockTransaction?> watchTransactionById(String transactionId);

  Future<void> recordTransaction(StockTransaction transaction);

  Future<void> updateTransaction(StockTransaction transaction);

  Future<void> deleteTransaction(String transactionId);
}
