import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/stock_status.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';
import '../controllers/inventory_providers.dart';

class SeedDetailScreen extends ConsumerWidget {
  const SeedDetailScreen({super.key, required this.seedId});

  final String seedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final seedAsync = ref.watch(seedByIdProvider(seedId));
    final lotsAsync = ref.watch(seedLotsForSeedProvider(seedId));

    return seedAsync.when(
      data: (seed) {
        if (seed == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Seed Detail')),
            body: const Center(child: Text('Seed variety not found.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(seed.displayName),
            actions: [
              IconButton(
                tooltip: 'Edit Seed',
                onPressed: () => context.push(AppRoutes.seedEdit(seed.id)),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push(AppRoutes.batchNew(seed.id)),
            icon: const Icon(Icons.add),
            label: const Text('Add Lot'),
          ),
          body: lotsAsync.when(
            data: (lots) {
              if (lots.isEmpty) {
                return EmptyStateView(
                  icon: Icons.inventory_outlined,
                  title: 'No seed lots yet',
                  message:
                      'Add a seed lot to start tracking ${seed.unitKind.label.toLowerCase()} and expiry dates.',
                  actionLabel: 'Add Lot',
                  onAction: () => context.push(AppRoutes.batchNew(seed.id)),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: lots.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final entry = lots[index];
                  final status = StockStatusEvaluator.evaluateLot(
                    currentQuantity: entry.balance,
                    expiryDate: entry.expiryDate,
                    warningWindowDays: settings.expiryWarningDays,
                  );
                  final expiryLabel = entry.expiryDate == null
                      ? 'No expiry'
                      : 'Exp ${AppFormatters.date(entry.expiryDate!)}';
                  return Card(
                    child: ListTile(
                      title: Text('Lot ${entry.lotNumber}'),
                      subtitle: Text(
                        '${entry.balance.format(weightDisplayUnit: seed.defaultWeightUnit)} • $expiryLabel',
                      ),
                      trailing: StatusBadge(status: status),
                      onTap: () => context.push(
                        AppRoutes.batchDetail(seed.id, entry.id),
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) =>
                Center(child: Text('Failed to load lots: $err')),
          ),
        );
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Seed Detail')),
        body: Center(child: Text('Error: $err')),
      ),
    );
  }
}
