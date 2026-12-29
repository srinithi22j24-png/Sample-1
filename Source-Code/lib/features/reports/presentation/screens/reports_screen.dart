import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../inventory/presentation/controllers/inventory_providers.dart';
import '../../../ledger/presentation/controllers/ledger_providers.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final totals = ref.watch(stockBalanceTotalsProvider);
    final txsAsync = ref.watch(allTransactionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Export'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.scale_outlined),
              title: const Text('Weight-Tracked Stock'),
              subtitle: Text(
                totals == null
                    ? 'Calculating...'
                    : totals.weight.format(
                        weightDisplayUnit: settings.defaultUnit,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Packet-Tracked Stock'),
              subtitle: Text(
                totals == null ? 'Calculating...' : totals.packets.format(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.swap_vert),
              title: const Text('Total Ledger Movements'),
              subtitle: txsAsync.when(
                data: (txs) => Text('${txs.length} recorded entries'),
                loading: () => const Text('Loading...'),
                error: (err, _) => Text('Error: $err'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('CSV export will be wired in the export milestone.'),
                ),
              );
            },
            icon: const Icon(Icons.download_outlined),
            label: const Text('Export Register to CSV'),
          ),
        ],
      ),
    );
  }
}
