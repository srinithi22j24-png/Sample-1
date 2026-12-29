import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/utils/formatters.dart';
import '../../../ledger/domain/stock_transaction_type.dart';
import '../../../ledger/presentation/controllers/ledger_providers.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';
import '../controllers/inventory_providers.dart';

class BatchDetailScreen extends ConsumerWidget {
  const BatchDetailScreen({
    super.key,
    required this.seedId,
    required this.batchId,
  });

  final String seedId;
  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final lotAsync = ref.watch(seedLotByIdProvider(batchId));
    final txAsync = ref.watch(transactionsForSeedLotProvider(batchId));

    return Scaffold(
      appBar: AppBar(title: const Text('Lot Detail')),
      body: lotAsync.when(
        data: (entry) {
          if (entry == null) {
            return const Center(child: Text('Seed lot not found.'));
          }
          final lot = entry.lot;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lot ${lot.lotNumber}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Derived Balance: ${entry.balance.format(weightDisplayUnit: settings.defaultUnit)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (lot.expiryDate != null) ...[
                        const SizedBox(height: 4),
                        Text('Expires: ${AppFormatters.date(lot.expiryDate!)}'),
                      ],
                      if (lot.germinationPercent != null) ...[
                        const SizedBox(height: 4),
                        Text('Germination: ${lot.germinationPercent}%'),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push(
                        '${AppRoutes.transactionNew}?type=${StockTransactionType.purchaseIn.code}&seedId=$seedId&batchId=$batchId',
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Stock In'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        '${AppRoutes.transactionNew}?type=${StockTransactionType.sowingOut.code}&seedId=$seedId&batchId=$batchId',
                      ),
                      icon: const Icon(Icons.remove),
                      label: const Text('Stock Out'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Lot History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              txAsync.when(
                data: (txs) {
                  if (txs.isEmpty) {
                    return const Text('No movements recorded for this lot.');
                  }
                  return Column(
                    children: txs.map((tx) {
                      final sign = tx.isInbound ? '+' : '-';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(tx.type.label),
                        subtitle: Text(AppFormatters.date(tx.occurredAt)),
                        trailing: Text(
                          '$sign${tx.quantityDelta.abs().format(weightDisplayUnit: settings.defaultUnit)}',
                        ),
                        onTap: () =>
                            context.push(AppRoutes.transactionEdit(tx.id)),
                      );
                    }).toList(),
                  );
                },
                loading: () => const CircularProgressIndicator(),
                error: (err, _) => Text('Error: $err'),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }
}
