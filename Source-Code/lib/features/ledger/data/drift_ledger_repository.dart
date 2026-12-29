import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/seed_stock_dao.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../domain/repositories/ledger_repository.dart';
import '../domain/stock_transaction.dart';
import '../domain/stock_transaction_type.dart';

class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this._dao);

  final SeedStockDao _dao;

  @override
  Stream<List<StockTransaction>> watchTransactions({
    String? cropId,
    String? seedId,
    String? seedLotId,
    int? limit,
  }) {
    return _dao
        .watchTransactions(
          cropId: cropId,
          seedId: seedId,
          seedLotId: seedLotId,
          limit: limit,
        )
        .map((rows) => rows.map(_mapRow).toList());
  }

  @override
  Stream<StockTransaction?> watchTransactionById(String transactionId) {
    return _dao
        .watchTransactionById(transactionId)
        .map((row) => row == null ? null : _mapRow(row));
  }

  @override
  Future<void> recordTransaction(StockTransaction transaction) {
    return _dao.recordTransaction(entry: _toCompanion(transaction));
  }

  @override
  Future<void> updateTransaction(StockTransaction transaction) {
    return _dao.updateTransaction(entry: _toCompanion(transaction));
  }

  @override
  Future<void> deleteTransaction(String transactionId) {
    return _dao.deleteTransaction(transactionId);
  }

  StockTransactionsCompanion _toCompanion(StockTransaction transaction) {
    final (gramsDelta, packetsDelta) = switch (transaction.quantityDelta) {
      WeightQuantity(:final grams) => (grams, null),
      PacketQuantity(:final packets) => (null, packets),
    };

    return StockTransactionsCompanion(
      id: Value(transaction.id),
      cropId: Value(transaction.cropId),
      seedId: Value(transaction.seedId),
      seedLotId: Value(transaction.seedLotId),
      stockUnitKind: Value(transaction.unitKind.code),
      txType: Value(transaction.type.code),
      gramsDelta: Value(gramsDelta),
      packetsDelta: Value(packetsDelta),
      unitCostMinorPerUnit: Value(transaction.unitCostMinorPerUnit),
      referenceNo: Value(transaction.referenceNo),
      fieldOrParty: Value(transaction.fieldOrParty),
      occurredAt: Value(transaction.occurredAt),
      notes: Value(transaction.notes),
      createdAt: Value(transaction.createdAt),
      updatedAt: Value(transaction.updatedAt),
    );
  }

  StockTransaction _mapRow(StockTransactionRow row) {
    final kind = StockUnitKind.fromCode(row.stockUnitKind);
    final delta = switch (kind) {
      StockUnitKind.weight => WeightQuantity(row.gramsDelta ?? 0),
      StockUnitKind.packet => PacketQuantity(row.packetsDelta ?? 0),
    };

    return StockTransaction(
      id: row.id,
      cropId: row.cropId,
      seedId: row.seedId,
      seedLotId: row.seedLotId,
      type: StockTransactionType.fromCode(row.txType),
      quantityDelta: delta,
      unitCostMinorPerUnit: row.unitCostMinorPerUnit,
      referenceNo: row.referenceNo,
      fieldOrParty: row.fieldOrParty,
      occurredAt: row.occurredAt,
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
