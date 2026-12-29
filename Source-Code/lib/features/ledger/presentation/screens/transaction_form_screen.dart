import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../../inventory/domain/seed_models.dart';
import '../../../inventory/presentation/controllers/inventory_providers.dart';
import '../../domain/stock_transaction.dart';
import '../../domain/stock_transaction_type.dart';
import '../../domain/usecases/record_stock_movement_usecase.dart';
import '../../domain/usecases/update_stock_movement_usecase.dart';
import '../controllers/ledger_providers.dart';

class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.initialType,
    this.initialSeedId,
    this.initialBatchId,
    this.editTransactionId,
  });

  final StockTransactionType? initialType;
  final String? initialSeedId;
  final String? initialBatchId;
  final String? editTransactionId;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _qtyController = TextEditingController();
  final _partyController = TextEditingController();
  final _notesController = TextEditingController();

  late StockTransactionType _type;
  WeightUnit _weightUnit = WeightUnit.kilogram;
  String? _selectedLotId;
  DateTime _occurredAt = DateTime.now();
  StockTransaction? _existingTx;
  bool _initializedFromExisting = false;
  bool _saving = false;
  String? _errorText;

  bool get _isEdit => widget.editTransactionId != null;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType ?? StockTransactionType.purchaseIn;
    _selectedLotId = widget.initialBatchId;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _partyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _prefillFromExisting(StockTransaction tx) {
    if (_initializedFromExisting) return;
    _initializedFromExisting = true;
    _existingTx = tx;
    _type = tx.type;
    _selectedLotId = tx.seedLotId;
    _occurredAt = tx.occurredAt;
    _partyController.text = tx.fieldOrParty ?? '';
    _notesController.text = tx.notes ?? '';

    final displayQty = tx.type == StockTransactionType.adjustment
        ? tx.quantityDelta
        : tx.quantityDelta.abs();
    switch (displayQty) {
      case WeightQuantity(:final grams):
        _weightUnit = WeightUnit.gram;
        _qtyController.text = '$grams';
      case PacketQuantity(:final packets):
        _qtyController.text = '$packets';
    }
  }

  StockQuantity _parseQuantity(SeedLotWithBalance entry, String raw) {
    return switch (entry.unitKind) {
      StockUnitKind.weight => WeightQuantity.parse(raw, _weightUnit),
      StockUnitKind.packet => PacketQuantity.parse(raw),
    };
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _occurredAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _occurredAt.hour,
          _occurredAt.minute,
          _occurredAt.second,
        );
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final lots = ref.read(allSeedLotsStreamProvider).valueOrNull ?? const [];
    final entry = lots.where((b) => b.id == _selectedLotId).firstOrNull;
    if (entry == null) {
      setState(() => _errorText = 'Please select a seed lot.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final parsedQty = _parseQuantity(entry, _qtyController.text);
      if (_isEdit && _existingTx != null) {
        await ref.read(updateStockMovementUseCaseProvider)(
          UpdateStockMovementParams(
            existingTransaction: _existingTx!,
            targetLot: entry.lot,
            type: _type,
            quantity: parsedQty,
            fieldOrParty: _partyController.text,
            occurredAt: _occurredAt,
            notes: _notesController.text,
          ),
        );
      } else {
        await ref.read(recordStockMovementUseCaseProvider)(
          RecordStockMovementParams(
            transactionId: const Uuid().v4(),
            lot: entry.lot,
            type: _type,
            quantity: parsedQty,
            fieldOrParty: _partyController.text,
            occurredAt: _occurredAt,
            notes: _notesController.text,
          ),
        );
      }
      if (mounted) context.pop();
    } on FormatException catch (e) {
      setState(() => _errorText = e.message);
    } on DomainValidationException catch (e) {
      setState(() => _errorText = e.message);
    } on UnitMismatchException catch (e) {
      setState(() => _errorText = e.toString());
    } on NegativeBalanceException catch (e) {
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEdit) {
      final existingAsync =
          ref.watch(transactionByIdProvider(widget.editTransactionId!));
      if (existingAsync.isLoading && !_initializedFromExisting) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      final existing = existingAsync.valueOrNull;
      if (existing == null && !_initializedFromExisting) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Entry')),
          body: const Center(child: Text('Transaction not found.')),
        );
      }
      if (existing != null) {
        _prefillFromExisting(existing);
      }
    }

    final lotsAsync = ref.watch(allSeedLotsStreamProvider);
    final lots = lotsAsync.valueOrNull ?? const [];
    final selectedLot = lots.where((l) => l.id == _selectedLotId).firstOrNull;
    final isWeight =
        selectedLot == null || selectedLot.unitKind == StockUnitKind.weight;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Stock Movement' : 'Record Stock Movement'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<StockTransactionType>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Movement type'),
              items: StockTransactionType.values
                  .map(
                    (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _type = value);
              },
            ),
            const SizedBox(height: 12),
            lotsAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return const Text(
                    'No seed lots exist yet. Add a seed and lot first.',
                  );
                }
                return DropdownButtonFormField<String>(
                  value: _selectedLotId,
                  decoration: const InputDecoration(labelText: 'Seed lot *'),
                  items: items
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.id,
                          child: Text(
                            'Lot ${entry.lotNumber} (${entry.balance.format()})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _selectedLotId = value;
                    _errorText = null;
                  }),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Select a lot' : null,
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Error loading lots: $err'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Entry date'),
              subtitle: Text(AppFormatters.date(_occurredAt)),
              trailing: TextButton(
                onPressed: _pickDate,
                child: const Text('Change'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _qtyController,
                    decoration: InputDecoration(
                      labelText: isWeight
                          ? 'Quantity (${_weightUnit.shortLabel}) *'
                          : 'Whole packets *',
                    ),
                    keyboardType: TextInputType.numberWithOptions(
                      signed: _type == StockTransactionType.adjustment,
                      decimal: isWeight && _weightUnit != WeightUnit.gram,
                    ),
                    validator: (v) {
                      if (selectedLot == null) return 'Select a lot first';
                      try {
                        final parsed = _parseQuantity(selectedLot, v ?? '');
                        if (parsed.isZero) return 'Enter a non-zero value';
                        if (_type != StockTransactionType.adjustment &&
                            parsed.isNegative) {
                          return 'Enter a positive value';
                        }
                        return null;
                      } on FormatException catch (e) {
                        return e.message;
                      }
                    },
                  ),
                ),
                if (isWeight) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<WeightUnit>(
                      value: _weightUnit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                      items: const [
                        DropdownMenuItem(value: WeightUnit.gram, child: Text('g')),
                        DropdownMenuItem(
                          value: WeightUnit.kilogram,
                          child: Text('kg'),
                        ),
                        DropdownMenuItem(
                          value: WeightUnit.quintal,
                          child: Text('qtl'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _weightUnit = value);
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _partyController,
              decoration: const InputDecoration(
                labelText: 'Plot / buyer / supplier (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Notes'),
              maxLines: 2,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving...'
                    : (_isEdit ? 'Save Changes' : 'Save Entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
