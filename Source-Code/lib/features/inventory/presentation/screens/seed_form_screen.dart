import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/stock_exceptions.dart';
import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../domain/usecases/save_seed_usecase.dart';
import '../controllers/inventory_providers.dart';

class SeedFormScreen extends ConsumerStatefulWidget {
  const SeedFormScreen({super.key, this.seedId});

  final String? seedId;

  @override
  ConsumerState<SeedFormScreen> createState() => _SeedFormScreenState();
}

class _SeedFormScreenState extends ConsumerState<SeedFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cropController = TextEditingController();
  final _varietyController = TextEditingController();
  final _thresholdController = TextEditingController(text: '0');
  final _notesController = TextEditingController();

  StockUnitKind _unitKind = StockUnitKind.weight;
  WeightUnit _weightUnit = WeightUnit.kilogram;
  bool _saving = false;
  String? _errorText;

  @override
  void dispose() {
    _cropController.dispose();
    _varietyController.dispose();
    _thresholdController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  StockQuantity _parseThreshold(String raw) {
    final text = raw.trim().isEmpty ? '0' : raw.trim();
    return switch (_unitKind) {
      StockUnitKind.weight => WeightQuantity.parse(text, _weightUnit),
      StockUnitKind.packet => PacketQuantity.parse(text),
    };
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final threshold = _parseThreshold(_thresholdController.text);
      await ref.read(saveSeedUseCaseProvider)(
        SaveSeedParams(
          seedId: widget.seedId ?? const Uuid().v4(),
          cropName: _cropController.text,
          varietyName: _varietyController.text,
          unitKind: _unitKind,
          defaultWeightUnit: _weightUnit,
          lowStockThreshold: threshold,
          notes: _notesController.text,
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
    final isEdit = widget.seedId != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Seed' : 'Add Seed')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _cropController,
              decoration: const InputDecoration(labelText: 'Crop name *'),
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a crop name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _varietyController,
              decoration: const InputDecoration(labelText: 'Variety name *'),
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a variety name' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<StockUnitKind>(
              value: _unitKind,
              decoration: const InputDecoration(labelText: 'Tracked by'),
              items: const [
                DropdownMenuItem(
                  value: StockUnitKind.weight,
                  child: Text('Weight (stored as whole grams)'),
                ),
                DropdownMenuItem(
                  value: StockUnitKind.packet,
                  child: Text('Packets (whole numbers only)'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _unitKind = value;
                    _errorText = null;
                  });
                }
              },
            ),
            if (_unitKind == StockUnitKind.weight) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<WeightUnit>(
                value: _weightUnit,
                decoration:
                    const InputDecoration(labelText: 'Default display unit'),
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
              controller: _thresholdController,
              decoration: InputDecoration(
                labelText: _unitKind == StockUnitKind.weight
                    ? 'Low-stock alert threshold (${_weightUnit.shortLabel})'
                    : 'Low-stock alert threshold (whole packets)',
              ),
              keyboardType: TextInputType.numberWithOptions(
                decimal: _unitKind == StockUnitKind.weight &&
                    _weightUnit != WeightUnit.gram,
              ),
              validator: (v) {
                try {
                  final parsed = _parseThreshold(v ?? '0');
                  if (parsed.isNegative) return 'Must be zero or greater';
                  return null;
                } on FormatException catch (e) {
                  return e.message;
                }
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Notes'),
              maxLines: 3,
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
              child: Text(_saving ? 'Saving...' : 'Save Seed'),
            ),
          ],
        ),
      ),
    );
  }
}
