import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_stock_register/core/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('records changed old/new values and deletion time', () async {
    await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(id: 'supplier-1', name: 'Original'),
        );

    await (database.update(database.suppliers)
          ..where((supplier) => supplier.id.equals('supplier-1')))
        .write(const SuppliersCompanion(name: Value('Updated')));

    var entries = await database
        .customSelect('SELECT * FROM audit_log ORDER BY id')
        .get();
    expect(entries, hasLength(1));
    expect(entries.first.read<String>('entity'), 'suppliers');
    expect(entries.first.read<String>('operation'), 'UPDATE');
    expect(entries.first.read<String>('record_id'), 'supplier-1');
    expect(
      (jsonDecode(entries.first.read<String>('old_values'))
          as Map<String, dynamic>)['name'],
      'Original',
    );
    expect(
      (jsonDecode(entries.first.read<String>('new_values'))
          as Map<String, dynamic>)['name'],
      'Updated',
    );
    expect(
      DateTime.tryParse(entries.first.read<String>('changed_at')),
      isNotNull,
    );

    await (database.delete(database.suppliers)
          ..where((supplier) => supplier.id.equals('supplier-1')))
        .go();

    entries = await database
        .customSelect('SELECT * FROM audit_log ORDER BY id')
        .get();
    expect(entries, hasLength(2));
    expect(entries.last.read<String>('operation'), 'DELETE');
    expect(
      (jsonDecode(entries.last.read<String>('old_values'))
          as Map<String, dynamic>)['name'],
      'Updated',
    );
    expect(entries.last.readNullable<String>('new_values'), isNull);
    expect(
      DateTime.tryParse(entries.last.read<String>('changed_at')),
      isNotNull,
    );
  });

  test('does not log updates that leave the record unchanged', () async {
    await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(id: 'supplier-1', name: 'Unchanged'),
        );

    await (database.update(database.suppliers)
          ..where((supplier) => supplier.id.equals('supplier-1')))
        .write(const SuppliersCompanion(name: Value('Unchanged')));

    final entries = await database
        .customSelect('SELECT * FROM audit_log')
        .get();
    expect(entries, isEmpty);
  });
}
