import 'package:drift/drift.dart';

typedef MigrationStep = Future<void> Function(Migrator m);

/// Centralized registry of sequential, versioned SQLite schema migrations.
///
/// Every bump of [currentSchemaVersion] must add a matching entry in [_steps]
/// so upgrades from any older version advance cleanly one step at a time.
abstract final class DatabaseMigrations {
  static const int currentSchemaVersion = 6;

  static final Map<int, MigrationStep> _steps = Map.unmodifiable({
    2: _migrateToV2,
    3: _migrateToV3,
    4: _migrateToV4,
    5: _migrateToV5,
    6: _migrateToV6,
  });

  static const Map<String, List<String>> _auditedColumns = {
    'crops': [
      'id',
      'name',
      'category',
      'stock_unit_kind',
      'default_unit',
      'notes',
      'is_archived',
      'created_at',
      'updated_at',
    ],
    'seeds': [
      'id',
      'crop_id',
      'variety_name',
      'stock_unit_kind',
      'default_unit',
      'low_stock_threshold_grams',
      'low_stock_threshold_packets',
      'notes',
      'is_archived',
      'created_at',
      'updated_at',
    ],
    'seed_lots': [
      'id',
      'crop_id',
      'seed_id',
      'supplier_id',
      'storage_location_id',
      'lot_number',
      'stock_unit_kind',
      'unit_cost_minor_per_unit',
      'germination_percent',
      'acquired_at',
      'expiry_date',
      'last_tested_at',
      'notes',
      'is_archived',
      'created_at',
      'updated_at',
    ],
    'stock_transactions': [
      'id',
      'crop_id',
      'seed_id',
      'seed_lot_id',
      'stock_unit_kind',
      'tx_type',
      'grams_delta',
      'packets_delta',
      'adjustment_kind',
      'adjustment_reason',
      'unit_cost_minor_per_unit',
      'reference_no',
      'field_or_party',
      'occurred_at',
      'notes',
      'created_at',
      'updated_at',
    ],
    'suppliers': [
      'id',
      'name',
      'phone',
      'address',
      'notes',
      'created_at',
      'updated_at',
    ],
    'storage_locations': [
      'id',
      'name',
      'description',
      'created_at',
      'updated_at',
    ],
  };

  /// Lists all registered target migration versions in ascending order.
  static List<int> get registeredVersions {
    final versions = _steps.keys.toList()..sort();
    return List.unmodifiable(versions);
  }

  static Future<void> run(Migrator m, int from, int to) async {
    for (var target = from + 1; target <= to; target++) {
      final step = _steps[target];
      if (step == null) {
        throw StateError(
          'Missing database migration step for schema v$target '
          '(upgrading from v$from to v$to).',
        );
      }
      await step(m);
    }
  }

  static Future<void> installAuditLog(GeneratedDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS audit_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        record_id TEXT NOT NULL,
        operation TEXT NOT NULL CHECK (operation IN ('UPDATE', 'DELETE')),
        old_values TEXT NOT NULL,
        new_values TEXT,
        changed_at TEXT NOT NULL
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_log_changed_at ON audit_log (changed_at DESC, id DESC)',
    );

    for (final entry in _auditedColumns.entries) {
      final table = entry.key;
      final columns = entry.value;
      final oldValues = columns
          .map((column) => "'$column', OLD.\"$column\"")
          .join(', ');
      final newValues = columns
          .map((column) => "'$column', NEW.\"$column\"")
          .join(', ');
      final changedColumns = columns
          .map((column) => 'OLD.\"$column\" IS NOT NEW.\"$column\"')
          .join(' OR ');

      await db.customStatement('''
        CREATE TRIGGER IF NOT EXISTS audit_${table}_update
        AFTER UPDATE ON "$table"
        WHEN $changedColumns
        BEGIN
          INSERT INTO audit_log (
            entity, record_id, operation, old_values, new_values, changed_at
          ) VALUES (
            '$table',
            CAST(NEW."id" AS TEXT),
            'UPDATE',
            json_object($oldValues),
            json_object($newValues),
            strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          );
        END
      ''');
      await db.customStatement('''
        CREATE TRIGGER IF NOT EXISTS audit_${table}_delete
        AFTER DELETE ON "$table"
        BEGIN
          INSERT INTO audit_log (
            entity, record_id, operation, old_values, new_values, changed_at
          ) VALUES (
            '$table',
            CAST(OLD."id" AS TEXT),
            'DELETE',
            json_object($oldValues),
            NULL,
            strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          );
        END
      ''');
    }
  }

  static Future<void> _migrateToV6(Migrator m) {
    // Install database triggers so every write path records the same snapshots.
    return installAuditLog(m.database);
  }

  /// v1 -> v2:
  /// - Creates normalized `crops` table and backfills unique crop names from `seeds`.
  /// - Rebuilds `seeds` with `crop_id` FK -> `crops(id)` and unique `(crop_id, variety_name)`.
  /// - Replaces `seed_batches` with `seed_lots` (`crop_id`, `seed_id`, `supplier_id`,
  ///   `storage_location_id` FKs, CHECK constraints, and indexes).
  /// - Rebuilds `stock_transactions` with `crop_id` and `seed_lot_id` FKs,
  ///   `updated_at` timestamp, non-zero delta CHECK constraint, and indexes.
  /// - Adds `updated_at` timestamps and indexes to `suppliers` and `storage_locations`.
  static Future<void> _migrateToV2(Migrator m) async {
    final db = m.database;

    // 1. Add updated_at timestamps to lookup tables (SQLite-safe default + backfill).
    await db.customStatement(
      'ALTER TABLE suppliers ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
    );
    await db.customStatement(
      'UPDATE suppliers SET updated_at = created_at',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_suppliers_name ON suppliers (name)',
    );

    await db.customStatement(
      'ALTER TABLE storage_locations ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
    );
    await db.customStatement(
      'UPDATE storage_locations SET updated_at = created_at',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_storage_locations_name ON storage_locations (name)',
    );

    // 2. Create `crops` table and backfill distinct crops from legacy `seeds`.
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS crops (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
        category TEXT,
        default_unit TEXT NOT NULL DEFAULT 'kg',
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER))
      )
    ''');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_crops_name ON crops (name)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_crops_archived_name ON crops (is_archived, name)',
    );

    await db.customStatement('''
      INSERT OR IGNORE INTO crops (id, name, default_unit, is_archived, created_at, updated_at)
      SELECT
        'crop_' || lower(hex(randomblob(12))),
        trim(crop_name),
        MIN(default_unit),
        0,
        MIN(created_at),
        MAX(updated_at)
      FROM seeds
      WHERE trim(crop_name) != ''
      GROUP BY lower(trim(crop_name))
    ''');

    // 3. Rebuild `seeds` with `crop_id` FK referencing `crops(id)`.
    await db.customStatement('''
      CREATE TABLE seeds_v2 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        variety_name TEXT NOT NULL CHECK (length(variety_name) BETWEEN 1 AND 120),
        default_unit TEXT NOT NULL DEFAULT 'kg',
        bag_weight_grams INTEGER,
        low_stock_threshold_grams INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (low_stock_threshold_grams >= 0),
        CHECK (bag_weight_grams IS NULL OR bag_weight_grams > 0)
      )
    ''');
    await db.customStatement('''
      INSERT INTO seeds_v2 (
        id, crop_id, variety_name, default_unit, bag_weight_grams,
        low_stock_threshold_grams, notes, is_archived, created_at, updated_at
      )
      SELECT
        s.id,
        c.id,
        trim(s.variety_name),
        s.default_unit,
        s.bag_weight_grams,
        s.low_stock_threshold_grams,
        s.notes,
        s.is_archived,
        s.created_at,
        s.updated_at
      FROM seeds s
      INNER JOIN crops c ON lower(trim(c.name)) = lower(trim(s.crop_name))
    ''');

    // 4. Create `seed_lots` and copy rows from legacy `seed_batches`.
    await db.customStatement('''
      CREATE TABLE seed_lots (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds_v2 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        supplier_id TEXT REFERENCES suppliers (id) ON DELETE SET NULL ON UPDATE CASCADE,
        storage_location_id TEXT REFERENCES storage_locations (id) ON DELETE SET NULL ON UPDATE CASCADE,
        lot_number TEXT NOT NULL CHECK (length(lot_number) BETWEEN 1 AND 80),
        initial_qty_grams INTEGER NOT NULL DEFAULT 0,
        current_qty_grams INTEGER NOT NULL DEFAULT 0,
        unit_cost_minor_per_kg INTEGER,
        germination_percent REAL,
        acquired_at INTEGER NOT NULL,
        expiry_date INTEGER,
        last_tested_at INTEGER,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (initial_qty_grams >= 0),
        CHECK (germination_percent IS NULL OR (germination_percent >= 0 AND germination_percent <= 100))
      )
    ''');
    await db.customStatement('''
      INSERT INTO seed_lots (
        id, crop_id, seed_id, supplier_id, storage_location_id, lot_number,
        initial_qty_grams, current_qty_grams, unit_cost_minor_per_kg,
        germination_percent, acquired_at, expiry_date, last_tested_at,
        notes, is_archived, created_at, updated_at
      )
      SELECT
        b.id,
        s2.crop_id,
        b.seed_id,
        b.supplier_id,
        b.storage_location_id,
        trim(b.lot_number),
        b.initial_qty_grams,
        b.current_qty_grams,
        b.unit_cost_minor_per_kg,
        b.germination_percent,
        b.acquired_at,
        b.expiry_date,
        b.last_tested_at,
        b.notes,
        b.is_archived,
        b.created_at,
        b.updated_at
      FROM seed_batches b
      INNER JOIN seeds_v2 s2 ON s2.id = b.seed_id
    ''');

    // 5. Rebuild `stock_transactions` with `crop_id`, `seed_lot_id`, and `updated_at`.
    await db.customStatement('''
      CREATE TABLE stock_transactions_v2 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds_v2 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_lot_id TEXT NOT NULL REFERENCES seed_lots (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        tx_type TEXT NOT NULL,
        qty_delta_grams INTEGER NOT NULL,
        unit_cost_minor_per_kg INTEGER,
        reference_no TEXT,
        field_or_party TEXT,
        occurred_at INTEGER NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (qty_delta_grams != 0)
      )
    ''');
    await db.customStatement('''
      INSERT INTO stock_transactions_v2 (
        id, crop_id, seed_id, seed_lot_id, tx_type, qty_delta_grams,
        unit_cost_minor_per_kg, reference_no, field_or_party, occurred_at,
        notes, created_at, updated_at
      )
      SELECT
        t.id,
        s2.crop_id,
        t.seed_id,
        t.batch_id,
        t.tx_type,
        t.qty_delta_grams,
        t.unit_cost_minor_per_kg,
        t.reference_no,
        t.field_or_party,
        t.occurred_at,
        t.notes,
        t.created_at,
        t.created_at
      FROM stock_transactions t
      INNER JOIN seeds_v2 s2 ON s2.id = t.seed_id
      WHERE t.qty_delta_grams != 0
    ''');

    // 6. Swap tables cleanly (drop dependents first).
    await db.customStatement('DROP TABLE stock_transactions');
    await db.customStatement('DROP TABLE seed_batches');
    await db.customStatement('DROP TABLE seeds');
    await db.customStatement('ALTER TABLE seeds_v2 RENAME TO seeds');
    await db.customStatement(
      'ALTER TABLE stock_transactions_v2 RENAME TO stock_transactions',
    );

    // 7. Create indexes matching the v2 Drift table annotations.
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_seeds_crop_variety ON seeds (crop_id, variety_name)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seeds_archived ON seeds (is_archived)',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_crop_expiry ON seed_lots (crop_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_seed_expiry ON seed_lots (seed_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_lot_number ON seed_lots (lot_number)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_supplier ON seed_lots (supplier_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_location ON seed_lots (storage_location_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_archived ON seed_lots (is_archived)',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_lot_occurred ON stock_transactions (seed_lot_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_seed_occurred ON stock_transactions (seed_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_crop_occurred ON stock_transactions (crop_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_type_occurred ON stock_transactions (tx_type, occurred_at)',
    );
  }

  /// v2 -> v3:
  /// - Enforces strict separation between whole-gram weight balances and
  ///   whole-number packet balances with mutually exclusive INTEGER columns
  ///   and SQLite CHECK constraints on `crops`, `seeds`, `seed_lots`, and
  ///   `stock_transactions`.
  /// - Migrates all existing v2 rows as `stock_unit_kind = 'weight'`.
  static Future<void> _migrateToV3(Migrator m) async {
    final db = m.database;

    // 1. Add stock_unit_kind to `crops`.
    await db.customStatement(
      "ALTER TABLE crops ADD COLUMN stock_unit_kind TEXT NOT NULL DEFAULT 'weight' "
      "CHECK (stock_unit_kind IN ('weight', 'packet'))",
    );

    // 2. Rebuild `seeds` with separate gram / packet threshold columns.
    await db.customStatement('''
      CREATE TABLE seeds_v3 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        variety_name TEXT NOT NULL CHECK (length(variety_name) BETWEEN 1 AND 120),
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        default_unit TEXT NOT NULL DEFAULT 'kg',
        low_stock_threshold_grams INTEGER,
        low_stock_threshold_packets INTEGER,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (
          (stock_unit_kind = 'weight' AND low_stock_threshold_grams IS NOT NULL AND low_stock_threshold_grams >= 0 AND low_stock_threshold_packets IS NULL)
          OR
          (stock_unit_kind = 'packet' AND low_stock_threshold_packets IS NOT NULL AND low_stock_threshold_packets >= 0 AND low_stock_threshold_grams IS NULL)
        )
      )
    ''');
    await db.customStatement('''
      INSERT INTO seeds_v3 (
        id, crop_id, variety_name, stock_unit_kind, default_unit,
        low_stock_threshold_grams, low_stock_threshold_packets,
        notes, is_archived, created_at, updated_at
      )
      SELECT
        id, crop_id, variety_name, 'weight', default_unit,
        low_stock_threshold_grams, NULL,
        notes, is_archived, created_at, updated_at
      FROM seeds
    ''');

    // 3. Rebuild `seed_lots` with mutually exclusive grams / packets columns.
    await db.customStatement('''
      CREATE TABLE seed_lots_v3 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds_v3 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        supplier_id TEXT REFERENCES suppliers (id) ON DELETE SET NULL ON UPDATE CASCADE,
        storage_location_id TEXT REFERENCES storage_locations (id) ON DELETE SET NULL ON UPDATE CASCADE,
        lot_number TEXT NOT NULL CHECK (length(lot_number) BETWEEN 1 AND 80),
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        initial_grams INTEGER,
        current_grams INTEGER,
        initial_packets INTEGER,
        current_packets INTEGER,
        unit_cost_minor_per_unit INTEGER,
        germination_percent REAL,
        acquired_at INTEGER NOT NULL,
        expiry_date INTEGER,
        last_tested_at INTEGER,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (
          (stock_unit_kind = 'weight' AND initial_grams IS NOT NULL AND initial_grams >= 0 AND current_grams IS NOT NULL AND initial_packets IS NULL AND current_packets IS NULL)
          OR
          (stock_unit_kind = 'packet' AND initial_packets IS NOT NULL AND initial_packets >= 0 AND current_packets IS NOT NULL AND initial_grams IS NULL AND current_grams IS NULL)
        ),
        CHECK (germination_percent IS NULL OR (germination_percent >= 0 AND germination_percent <= 100))
      )
    ''');
    await db.customStatement('''
      INSERT INTO seed_lots_v3 (
        id, crop_id, seed_id, supplier_id, storage_location_id, lot_number,
        stock_unit_kind, initial_grams, current_grams, initial_packets, current_packets,
        unit_cost_minor_per_unit, germination_percent, acquired_at, expiry_date,
        last_tested_at, notes, is_archived, created_at, updated_at
      )
      SELECT
        id, crop_id, seed_id, supplier_id, storage_location_id, lot_number,
        'weight', initial_qty_grams, current_qty_grams, NULL, NULL,
        unit_cost_minor_per_kg, germination_percent, acquired_at, expiry_date,
        last_tested_at, notes, is_archived, created_at, updated_at
      FROM seed_lots
    ''');

    // 4. Rebuild `stock_transactions` with mutually exclusive grams_delta / packets_delta.
    await db.customStatement('''
      CREATE TABLE stock_transactions_v3 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds_v3 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_lot_id TEXT NOT NULL REFERENCES seed_lots_v3 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        tx_type TEXT NOT NULL,
        grams_delta INTEGER,
        packets_delta INTEGER,
        unit_cost_minor_per_unit INTEGER,
        reference_no TEXT,
        field_or_party TEXT,
        occurred_at INTEGER NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (
          (stock_unit_kind = 'weight' AND grams_delta IS NOT NULL AND grams_delta != 0 AND packets_delta IS NULL)
          OR
          (stock_unit_kind = 'packet' AND packets_delta IS NOT NULL AND packets_delta != 0 AND grams_delta IS NULL)
        )
      )
    ''');
    await db.customStatement('''
      INSERT INTO stock_transactions_v3 (
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, unit_cost_minor_per_unit, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      )
      SELECT
        id, crop_id, seed_id, seed_lot_id, 'weight', tx_type,
        qty_delta_grams, NULL, unit_cost_minor_per_kg, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      FROM stock_transactions
    ''');

    // 5. Swap tables cleanly (drop dependents first).
    await db.customStatement('DROP TABLE stock_transactions');
    await db.customStatement('DROP TABLE seed_lots');
    await db.customStatement('DROP TABLE seeds');
    await db.customStatement('ALTER TABLE seeds_v3 RENAME TO seeds');
    await db.customStatement('ALTER TABLE seed_lots_v3 RENAME TO seed_lots');
    await db.customStatement(
      'ALTER TABLE stock_transactions_v3 RENAME TO stock_transactions',
    );

    // 6. Recreate indexes.
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_seeds_crop_variety ON seeds (crop_id, variety_name)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seeds_archived ON seeds (is_archived)',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_crop_expiry ON seed_lots (crop_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_seed_expiry ON seed_lots (seed_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_lot_number ON seed_lots (lot_number)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_supplier ON seed_lots (supplier_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_location ON seed_lots (storage_location_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_archived ON seed_lots (is_archived)',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_lot_occurred ON stock_transactions (seed_lot_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_seed_occurred ON stock_transactions (seed_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_crop_occurred ON stock_transactions (crop_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_type_occurred ON stock_transactions (tx_type, occurred_at)',
    );
  }

  /// v3 -> v4:
  /// - Removes all stored/editable balance columns (`initial_grams`,
  ///   `current_grams`, `initial_packets`, `current_packets`) from `seed_lots`.
  /// - Before dropping them, inserts a one-time reconciliation transaction for
  ///   any v3 lot whose cached balance differs from its transaction sum so no
  ///   historical balance is lost.
  /// - Rebuilds `stock_transactions` referencing the new `seed_lots` table and
  ///   recreates all indexes.
  static Future<void> _migrateToV4(Migrator m) async {
    final db = m.database;

    // 1. Preserve any unlogged v3 weight balance differences as transactions.
    await db.customStatement('''
      INSERT INTO stock_transactions (
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, unit_cost_minor_per_unit, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      )
      SELECT
        'mig_v4_' || lower(hex(randomblob(12))),
        l.crop_id,
        l.seed_id,
        l.id,
        'weight',
        CASE WHEN COALESCE(tx.tx_count, 0) = 0 THEN 'opening_in' ELSE 'adjustment' END,
        l.current_grams - COALESCE(tx.sum_grams, 0),
        NULL,
        l.unit_cost_minor_per_unit,
        'MIGRATION-V4',
        NULL,
        l.updated_at,
        'Preserved balance during v4 ledger-only migration',
        l.updated_at,
        l.updated_at
      FROM seed_lots l
      LEFT JOIN (
        SELECT
          seed_lot_id,
          COUNT(*) AS tx_count,
          COALESCE(SUM(grams_delta), 0) AS sum_grams
        FROM stock_transactions
        GROUP BY seed_lot_id
      ) tx ON tx.seed_lot_id = l.id
      WHERE l.stock_unit_kind = 'weight'
        AND (l.current_grams - COALESCE(tx.sum_grams, 0)) != 0
    ''');

    // 2. Preserve any unlogged v3 packet balance differences as transactions.
    await db.customStatement('''
      INSERT INTO stock_transactions (
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, unit_cost_minor_per_unit, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      )
      SELECT
        'mig_v4_' || lower(hex(randomblob(12))),
        l.crop_id,
        l.seed_id,
        l.id,
        'packet',
        CASE WHEN COALESCE(tx.tx_count, 0) = 0 THEN 'opening_in' ELSE 'adjustment' END,
        NULL,
        l.current_packets - COALESCE(tx.sum_packets, 0),
        l.unit_cost_minor_per_unit,
        'MIGRATION-V4',
        NULL,
        l.updated_at,
        'Preserved balance during v4 ledger-only migration',
        l.updated_at,
        l.updated_at
      FROM seed_lots l
      LEFT JOIN (
        SELECT
          seed_lot_id,
          COUNT(*) AS tx_count,
          COALESCE(SUM(packets_delta), 0) AS sum_packets
        FROM stock_transactions
        GROUP BY seed_lot_id
      ) tx ON tx.seed_lot_id = l.id
      WHERE l.stock_unit_kind = 'packet'
        AND (l.current_packets - COALESCE(tx.sum_packets, 0)) != 0
    ''');

    // 3. Rebuild `seed_lots` without any balance columns.
    await db.customStatement('''
      CREATE TABLE seed_lots_v4 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        supplier_id TEXT REFERENCES suppliers (id) ON DELETE SET NULL ON UPDATE CASCADE,
        storage_location_id TEXT REFERENCES storage_locations (id) ON DELETE SET NULL ON UPDATE CASCADE,
        lot_number TEXT NOT NULL CHECK (length(lot_number) BETWEEN 1 AND 80),
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        unit_cost_minor_per_unit INTEGER,
        germination_percent REAL,
        acquired_at INTEGER NOT NULL,
        expiry_date INTEGER,
        last_tested_at INTEGER,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (germination_percent IS NULL OR (germination_percent >= 0 AND germination_percent <= 100))
      )
    ''');
    await db.customStatement('''
      INSERT INTO seed_lots_v4 (
        id, crop_id, seed_id, supplier_id, storage_location_id, lot_number,
        stock_unit_kind, unit_cost_minor_per_unit, germination_percent,
        acquired_at, expiry_date, last_tested_at, notes, is_archived,
        created_at, updated_at
      )
      SELECT
        id, crop_id, seed_id, supplier_id, storage_location_id, lot_number,
        stock_unit_kind, unit_cost_minor_per_unit, germination_percent,
        acquired_at, expiry_date, last_tested_at, notes, is_archived,
        created_at, updated_at
      FROM seed_lots
    ''');

    // 4. Rebuild `stock_transactions` referencing `seed_lots_v4`.
    await db.customStatement('''
      CREATE TABLE stock_transactions_v4 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_lot_id TEXT NOT NULL REFERENCES seed_lots_v4 (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        tx_type TEXT NOT NULL,
        grams_delta INTEGER,
        packets_delta INTEGER,
        unit_cost_minor_per_unit INTEGER,
        reference_no TEXT,
        field_or_party TEXT,
        occurred_at INTEGER NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (
          (stock_unit_kind = 'weight' AND grams_delta IS NOT NULL AND grams_delta != 0 AND packets_delta IS NULL)
          OR
          (stock_unit_kind = 'packet' AND packets_delta IS NOT NULL AND packets_delta != 0 AND grams_delta IS NULL)
        )
      )
    ''');
    await db.customStatement('''
      INSERT INTO stock_transactions_v4 (
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, unit_cost_minor_per_unit, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      )
      SELECT
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, unit_cost_minor_per_unit, reference_no,
        field_or_party, occurred_at, notes, created_at, updated_at
      FROM stock_transactions
    ''');

    // 5. Swap tables cleanly (drop dependents first).
    await db.customStatement('DROP TABLE stock_transactions');
    await db.customStatement('DROP TABLE seed_lots');
    await db.customStatement('ALTER TABLE seed_lots_v4 RENAME TO seed_lots');
    await db.customStatement(
      'ALTER TABLE stock_transactions_v4 RENAME TO stock_transactions',
    );

    // 6. Recreate indexes.
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_crop_expiry ON seed_lots (crop_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_seed_expiry ON seed_lots (seed_id, expiry_date)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_lot_number ON seed_lots (lot_number)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_supplier ON seed_lots (supplier_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_location ON seed_lots (storage_location_id)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_seed_lots_archived ON seed_lots (is_archived)',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_lot_occurred ON stock_transactions (seed_lot_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_seed_occurred ON stock_transactions (seed_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_crop_occurred ON stock_transactions (crop_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_type_occurred ON stock_transactions (tx_type, occurred_at)',
    );
  }

  /// v4 -> v5:
  /// - Adds `adjustment_kind` (`spoilage | loss | physical_count`) and
  ///   mandatory `adjustment_reason` columns with CHECK constraints to
  ///   `stock_transactions`.
  /// - Backfills any existing `adjustment` rows as `physical_count` with a
  ///   non-empty reason so existing data satisfies the new constraints.
  static Future<void> _migrateToV5(Migrator m) async {
    final db = m.database;

    await db.customStatement('''
      CREATE TABLE stock_transactions_v5 (
        id TEXT NOT NULL PRIMARY KEY,
        crop_id TEXT NOT NULL REFERENCES crops (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_id TEXT NOT NULL REFERENCES seeds (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        seed_lot_id TEXT NOT NULL REFERENCES seed_lots (id) ON DELETE RESTRICT ON UPDATE CASCADE,
        stock_unit_kind TEXT NOT NULL DEFAULT 'weight' CHECK (stock_unit_kind IN ('weight', 'packet')),
        tx_type TEXT NOT NULL,
        grams_delta INTEGER,
        packets_delta INTEGER,
        adjustment_kind TEXT,
        adjustment_reason TEXT,
        unit_cost_minor_per_unit INTEGER,
        reference_no TEXT,
        field_or_party TEXT,
        occurred_at INTEGER NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', 'now') AS INTEGER)),
        CHECK (
          (stock_unit_kind = 'weight' AND grams_delta IS NOT NULL AND grams_delta != 0 AND packets_delta IS NULL)
          OR
          (stock_unit_kind = 'packet' AND packets_delta IS NOT NULL AND packets_delta != 0 AND grams_delta IS NULL)
        ),
        CHECK (adjustment_kind IS NULL OR adjustment_kind IN ('spoilage', 'loss', 'physical_count')),
        CHECK (
          (tx_type != 'adjustment' AND adjustment_kind IS NULL AND adjustment_reason IS NULL)
          OR
          (tx_type = 'adjustment' AND adjustment_kind IS NOT NULL AND adjustment_reason IS NOT NULL AND length(trim(adjustment_reason)) > 0)
        ),
        CHECK (adjustment_kind IS NULL OR adjustment_kind = 'physical_count' OR COALESCE(grams_delta, packets_delta) < 0)
      )
    ''');

    await db.customStatement('''
      INSERT INTO stock_transactions_v5 (
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta, adjustment_kind, adjustment_reason,
        unit_cost_minor_per_unit, reference_no, field_or_party, occurred_at,
        notes, created_at, updated_at
      )
      SELECT
        id, crop_id, seed_id, seed_lot_id, stock_unit_kind, tx_type,
        grams_delta, packets_delta,
        CASE WHEN tx_type = 'adjustment' THEN 'physical_count' ELSE NULL END,
        CASE
          WHEN tx_type = 'adjustment'
            THEN COALESCE(NULLIF(trim(notes), ''), 'Legacy adjustment (pre-v5)')
          ELSE NULL
        END,
        unit_cost_minor_per_unit, reference_no, field_or_party, occurred_at,
        notes, created_at, updated_at
      FROM stock_transactions
    ''');

    await db.customStatement('DROP TABLE stock_transactions');
    await db.customStatement(
      'ALTER TABLE stock_transactions_v5 RENAME TO stock_transactions',
    );

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_lot_occurred ON stock_transactions (seed_lot_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_seed_occurred ON stock_transactions (seed_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_crop_occurred ON stock_transactions (crop_id, occurred_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_stock_tx_type_occurred ON stock_transactions (tx_type, occurred_at)',
    );
  }
}
