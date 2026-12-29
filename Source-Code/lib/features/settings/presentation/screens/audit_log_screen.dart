import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/database_provider.dart';

final _auditLogProvider =
    FutureProvider.autoDispose<List<_AuditLogEntry>>((ref) async {
  final database = ref.watch(appDatabaseProvider);
  final rows = await database.customSelect('''
    SELECT id, entity, record_id, operation, old_values, new_values, changed_at
    FROM audit_log
    ORDER BY id DESC
  ''').get();
  return rows
      .map(
        (row) => _AuditLogEntry(
          entity: row.read<String>('entity'),
          recordId: row.read<String>('record_id'),
          operation: row.read<String>('operation'),
          oldValues: row.read<String>('old_values'),
          newValues: row.readNullable<String>('new_values'),
          changedAt: DateTime.parse(row.read<String>('changed_at')).toLocal(),
        ),
      )
      .toList();
});

class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auditLog = ref.watch(_auditLogProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit Log'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(_auditLogProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: auditLog.when(
        data: (entries) {
          if (entries.isEmpty) {
            return const Center(
              child: Text('No edits or deletions have been recorded.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _AuditLogTile(
              entry: entries[index],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load the audit log: $error'),
          ),
        ),
      ),
    );
  }
}

class _AuditLogTile extends StatelessWidget {
  const _AuditLogTile({required this.entry});

  final _AuditLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final isDeletion = entry.operation == 'DELETE';
    final entityName = entry.entity
        .split('_')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
    final timestamp = DateFormat.yMMMd().add_jm().format(entry.changedAt);

    return Card(
      child: ExpansionTile(
        leading: Icon(isDeletion ? Icons.delete_outline : Icons.edit_outlined),
        title: Text('$entityName ${isDeletion ? 'deleted' : 'edited'}'),
        subtitle: Text('${entry.recordId} · $timestamp'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Snapshot(label: 'Old values', json: entry.oldValues),
          const SizedBox(height: 12),
          if (entry.newValues case final values?)
            _Snapshot(label: 'New values', json: values)
          else
            const Text('New values: Record deleted'),
        ],
      ),
    );
  }
}

class _Snapshot extends StatelessWidget {
  const _Snapshot({required this.label, required this.json});

  final String label;
  final String json;

  @override
  Widget build(BuildContext context) {
    final formatted = const JsonEncoder.withIndent('  ').convert(
      jsonDecode(json),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        SelectableText(formatted),
      ],
    );
  }
}

class _AuditLogEntry {
  const _AuditLogEntry({
    required this.entity,
    required this.recordId,
    required this.operation,
    required this.oldValues,
    required this.newValues,
    required this.changedAt,
  });

  final String entity;
  final String recordId;
  final String operation;
  final String oldValues;
  final String? newValues;
  final DateTime changedAt;
}
