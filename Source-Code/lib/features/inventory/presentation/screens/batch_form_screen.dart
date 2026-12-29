import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../domain/seed_models.dart';
import '../../domain/usecases/create_seed_lot_usecase.dart';
import '../controllers/inventory_providers.dart';

class BatchFormScreen extends ConsumerStatefulWidget {
  const BatchFormScreen({super.key, required this.seedId});

  final String seedId;

  @override
  ConsumerState<BatchFormScreen> createState() => _BatchFormScreenState();
}

class _BatchFormScreenState extends ConsumerState<BatchFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lotController = TextEditingController();
  final _openingQtyController = TextEditingController(text: '0');
  final _germinationController = TextEditingController();
  WeightUnit _weightUnit = WeightUnit.kilogram;
  bool _saving = false;
  String? _errorText;

  @override
  void dispose() {
    _lotController.dispose();
    _openingQtyController.dispose();
    _germinationController.dispose();
    super.dispose();
  }

  StockQuantity _parseOpeningQty(Seed seed, String raw) {
    final text = raw.trim().isEmpty ? '0' : raw.trim();
    return switch (seed.unitKind) {
      StockUnitKind.weight => WeightQuantity.parse(text, _weightUnit),
      StockUnitKind.packet => PacketQuantity.parse(text),
    };
  }

  Future<void> _save(Seed seed) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final qty = _parseOpeningQty(seed, _openingQtyController.text);
      final germination =
          double.tryParse(_germinationController.text.trim());
      const uuid = Uuid();

      await ref.read(createSeedLotUseCaseProvider)(
        CreateSeedLotParams(
          lotId: uuid.v4(),
          openingTransactionId: uuid.v4(),
          seed: seed,
          lotNumber: _lotController.text,
          openingQuantity: qty,
          germinationPercent: germination,
          acquiredAt: DateTime.now(),
        ),
      );
      if (mounted) context.pop();
    } on FormatException catch (e) {
      setState(() => _errorText = e.message);
    } on DomainValidationException catch (e) {
      setState(() => _errorText = e.message);
    } on UnitMismatchException catch (e) {
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seedAsync = ref.watch(seedByIdProvider(widget.seedId));

    return seedAsync.when(
      data: (seed) {
        if (seed == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Add Seed Lot')),
            body: const Center(child: Text('Seed variety not found.')),
          );
        }

        final isWeight = seed.unitKind == StockUnitKind.weight;
        return Scaffold(
          appBar: AppBar(title: const Text('Add Seed Lot')),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${seed.displayName} • Tracked by ${seed.unitKind.label}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _lotController,
                  decoration:
                      const InputDecoration(labelText: 'Lot / batch number *'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter a lot number' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _openingQtyController,
                  decoration: InputDecoration(
                    labelText: isWeight
                        ? 'Opening weight (${_weightUnit.shortLabel})'
                        : 'Opening packets (whole number)',
                  ),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: isWeight && _weightUnit != WeightUnit.gram,
                  ),
                  validator: (v) {
                    try {
                      final parsed = _parseOpeningQty(seed, v ?? '0');
                      if (parsed.isNegative) return 'Must be zero or greater';
                      return null;
                    } on FormatException catch (e) {
                      return e.message;
                    }
                  },
                ),
                if (isWeight) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<WeightUnit>(
                    value: _weightUnit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: const [
                      DropdownMenuItem(
                        value: WeightUnit.gram,
                        child: Text('Grams (g)'),
                      ),
                      DropdownMenuItem(
                        value: WeightUnit.kilogram,
                        child: Text('Kilograms (kg)'),
                      ),
                      DropdownMenuItem(
                        value: WeightUnit.quintal,
                        child: Text('Quintals (qtl)'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _weightUnit = value);
                    },
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _germinationController,
                  decoration: const InputDecoration(
                    labelText: 'Germination % (optional)',
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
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
                  onPressed: _saving ? null : () => _save(seed),
                  child: Text(_saving ? 'Saving...' : 'Save Lot'),
                ),
              ],
            ),
          ),
        );
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Add Seed Lot')),
        body: Center(child: Text('Error: $err')),
      ),
    );
  }
}
