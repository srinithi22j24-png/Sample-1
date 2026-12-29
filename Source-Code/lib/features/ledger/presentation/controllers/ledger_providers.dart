import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/repository_providers.dart';
import '../../domain/stock_transaction.dart';
import '../../domain/usecases/delete_stock_movement_usecase.dart';
import '../../domain/usecases/derive_balances_usecase.dart';
import '../../domain/usecases/record_stock_movement_usecase.dart';
import '../../domain/usecases/update_stock_movement_usecase.dart';

// --- Use-case providers ---

final recordStockMovementUseCaseProvider =
    Provider<RecordStockMovementUseCase>((ref) {
  return RecordStockMovementUseCase(ref.watch(ledgerRepositoryProvider));
});

final updateStockMovementUseCaseProvider =
    Provider<UpdateStockMovementUseCase>((ref) {
  return UpdateStockMovementUseCase(ref.watch(ledgerRepositoryProvider));
});

final deleteStockMovementUseCaseProvider =
    Provider<DeleteStockMovementUseCase>((ref) {
  return DeleteStockMovementUseCase(ref.watch(ledgerRepositoryProvider));
});

final deriveBalancesUseCaseProvider = Provider<DeriveBalancesUseCase>((ref) {
  return const DeriveBalancesUseCase();
});

// --- Read-only stream providers ---

final allTransactionsProvider = StreamProvider<List<StockTransaction>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTransactions();
});

final recentTransactionsProvider =
    StreamProvider<List<StockTransaction>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTransactions(limit: 10);
});

final transactionByIdProvider =
    StreamProvider.family<StockTransaction?, String>((ref, transactionId) {
  return ref
      .watch(ledgerRepositoryProvider)
      .watchTransactionById(transactionId);
});

final transactionsForCropProvider =
    StreamProvider.family<List<StockTransaction>, String>((ref, cropId) {
  return ref.watch(ledgerRepositoryProvider).watchTransactions(cropId: cropId);
});

final transactionsForSeedProvider =
    StreamProvider.family<List<StockTransaction>, String>((ref, seedId) {
  return ref.watch(ledgerRepositoryProvider).watchTransactions(seedId: seedId);
});

final transactionsForSeedLotProvider =
    StreamProvider.family<List<StockTransaction>, String>((ref, seedLotId) {
  return ref
      .watch(ledgerRepositoryProvider)
      .watchTransactions(seedLotId: seedLotId);
});
