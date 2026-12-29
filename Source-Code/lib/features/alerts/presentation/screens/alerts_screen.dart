import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../inventory/presentation/controllers/inventory_providers.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final alertsAsync = ref.watch(alertLotsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Stock & Expiry Alerts')),
      body: alertsAsync.when(
        data: (flagged) {
          if (flagged.isEmpty) {
            return const EmptyStateView(
              icon: Icons.verified_outlined,
              title: 'All clear',
              message:
                  'No expired or expiring seed lots found in your register.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: flagged.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final alert = flagged[index];
              final entry = alert.item;
              final expiryText = entry.expiryDate == null
                  ? 'No expiry date'
                  : 'Expires ${AppFormatters.date(entry.expiryDate!)}';
              return Card(
                child: ListTile(
                  title: Text('Lot ${entry.lotNumber}'),
                  subtitle: Text(
                    '$expiryText • ${entry.balance.format(weightDisplayUnit: settings.defaultUnit)}',
                  ),
                  trailing: StatusBadge(status: alert.status),
                  onTap: () => context.push(
                    AppRoutes.batchDetail(entry.seedId, entry.id),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading alerts: $err')),
      ),
    );
  }
}
