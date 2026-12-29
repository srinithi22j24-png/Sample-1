import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../controllers/inventory_providers.dart';

class InventoryListScreen extends ConsumerWidget {
  const InventoryListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summariesAsync = ref.watch(inventorySummariesProvider);
    final query = ref.watch(inventorySearchQueryProvider).trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Seed Stock')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.seedNew),
        icon: const Icon(Icons.add),
        label: const Text('Add Seed'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search crop or variety',
              ),
              onChanged: (value) =>
                  ref.read(inventorySearchQueryProvider.notifier).state = value,
            ),
          ),
          Expanded(
            child: summariesAsync.when(
              data: (summaries) {
                if (summaries.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.grass_outlined,
                    title: query.isEmpty
                        ? 'No seeds in catalog'
                        : 'No matching seeds',
                    message: query.isEmpty
                        ? 'Add crops and varieties to begin tracking seed lots.'
                        : 'Try another crop or variety name.',
                    actionLabel: query.isEmpty ? 'Add Seed' : null,
                    onAction: query.isEmpty
                        ? () => context.push(AppRoutes.seedNew)
                        : null,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: summaries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = summaries[index];
                    return Card(
                      child: ListTile(
                        title: Text(item.seed.displayName),
                        subtitle: Text(
                          '${item.totalQuantity.format(weightDisplayUnit: item.seed.defaultWeightUnit)} • ${item.lotCount} lot(s)',
                        ),
                        trailing: StatusBadge(status: item.status),
                        onTap: () =>
                            context.push(AppRoutes.seedDetail(item.seed.id)),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Failed to load seeds: $err')),
            ),
          ),
        ],
      ),
    );
  }
}
