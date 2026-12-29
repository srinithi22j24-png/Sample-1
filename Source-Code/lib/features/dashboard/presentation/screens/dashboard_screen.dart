import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../inventory/presentation/controllers/inventory_providers.dart';
import '../../../ledger/domain/stock_transaction_type.dart';
import '../../../ledger/presentation/controllers/ledger_providers.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final seedsAsync = ref.watch(seedsStreamProvider);
    final totals = ref.watch(stockBalanceTotalsProvider);
    final recentTxAsync = ref.watch(recentTransactionsProvider);

    final title = settings.farmName.isEmpty
        ? 'Seed Stock Register'
        : settings.farmName;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Alerts',
            onPressed: () => context.push(AppRoutes.alerts),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(seedsStreamProvider);
          ref.invalidate(allSeedLotsStreamProvider);
          ref.invalidate(recentTransactionsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _QuickActionsRow(
              onStockIn: () => context.push(
                '${AppRoutes.transactionNew}?type=${StockTransactionType.purchaseIn.code}',
              ),
              onStockOut: () => context.push(
                '${AppRoutes.transactionNew}?type=${StockTransactionType.sowingOut.code}',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    label: 'Total Weight',
                    value: totals == null
                        ? '—'
                        : totals.weight.format(
                            weightDisplayUnit: settings.defaultUnit,
                          ),
                    icon: Icons.scale_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _KpiCard(
                    label: 'Total Packets',
                    value: totals == null ? '—' : totals.packets.format(),
                    icon: Icons.inventory_2_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _KpiCard(
              label: 'Seed Varieties',
              value: seedsAsync.maybeWhen(
                data: (items) => '${items.length}',
                orElse: () => '—',
              ),
              icon: Icons.grass,
            ),
            const SizedBox(height: 24),
            Text(
              'Recent Register Entries',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            recentTxAsync.when(
              data: (txs) {
                if (txs.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'No stock movements yet',
                    message:
                        'Add your first seed variety and record an opening stock entry to start your register.',
                    actionLabel: 'Add Seed',
                    onAction: () => context.push(AppRoutes.seedNew),
                  );
                }
                return Column(
                  children: txs.map((tx) {
                    final formattedQty = tx.quantityDelta
                        .abs()
                        .format(weightDisplayUnit: settings.defaultUnit);
                    final sign = tx.isInbound ? '+' : '-';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        child: Icon(
                          tx.isInbound
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                        ),
                      ),
                      title: Text(tx.type.label),
                      subtitle: Text(
                        tx.fieldOrParty ?? tx.notes ?? 'Lot ${tx.seedLotId}',
                      ),
                      trailing: Text(
                        '$sign$formattedQty',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Text('Failed to load register: $err'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.onStockIn,
    required this.onStockOut,
  });

  final VoidCallback onStockIn;
  final VoidCallback onStockOut;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: onStockIn,
            icon: const Icon(Icons.add),
            label: const Text('Stock In'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onStockOut,
            icon: const Icon(Icons.remove),
            label: const Text('Stock Out'),
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(value, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
