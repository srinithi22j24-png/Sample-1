import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';
import '../controllers/ledger_providers.dart';

class LedgerScreen extends ConsumerWidget {
  const LedgerScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String transactionId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete register entry?'),
        content: const Text(
          'Deletion will be rejected if it would make the balance negative on any date.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(deleteStockMovementUseCaseProvider)(transactionId);
    } on NegativeBalanceException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final txAsync = ref.watch(allTransactionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Stock Register')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.transactionNew),
        icon: const Icon(Icons.add),
        label: const Text('Record Entry'),
      ),
      body: txAsync.when(
        data: (txs) {
          if (txs.isEmpty) {
            return EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Register is empty',
              message:
                  'All purchases, harvests, sowing usage, sales, and adjustments appear here.',
              actionLabel: 'Record Entry',
              onAction: () => context.push(AppRoutes.transactionNew),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: txs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final tx = txs[index];
              final sign = tx.isInbound ? '+' : '-';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Icon(
                    tx.isInbound ? Icons.arrow_downward : Icons.arrow_upward,
                  ),
                ),
                title: Text(tx.type.label),
                subtitle: Text(
                  '${AppFormatters.date(tx.occurredAt)}${tx.fieldOrParty != null ? ' • ${tx.fieldOrParty}' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$sign${tx.quantityDelta.abs().format(weightDisplayUnit: settings.defaultUnit)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          context.push(AppRoutes.transactionEdit(tx.id));
                        } else if (value == 'delete') {
                          _confirmDelete(context, ref, tx.id);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) =>
            Center(child: Text('Failed to load register: $err')),
      ),
    );
  }
}
