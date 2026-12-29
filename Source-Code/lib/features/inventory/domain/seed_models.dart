import '../../../../core/utils/stock_quantity.dart';
import '../../../../core/utils/unit_converter.dart';

class Crop {
  const Crop({
    required this.id,
    required this.name,
    this.category,
    this.unitKind = StockUnitKind.weight,
    this.defaultWeightUnit = WeightUnit.kilogram,
    this.notes,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? category;
  final StockUnitKind unitKind;
  final WeightUnit defaultWeightUnit;
  final String? notes;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class Seed {
  const Seed({
    required this.id,
    required this.cropId,
    required this.cropName,
    required this.varietyName,
    required this.unitKind,
    this.defaultWeightUnit = WeightUnit.kilogram,
    required this.lowStockThreshold,
    this.notes,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String cropId;
  final String cropName;
  final String varietyName;
  final StockUnitKind unitKind;
  final WeightUnit defaultWeightUnit;
  final StockQuantity lowStockThreshold;
  final String? notes;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayName => '$cropName – $varietyName';
}

/// Seed lot metadata only.
/// Balances are never stored on [SeedLot]; use [SeedLotWithBalance] which
/// carries the balance derived from transaction history.
class SeedLot {
  const SeedLot({
    required this.id,
    required this.cropId,
    required this.seedId,
    this.supplierId,
    this.storageLocationId,
    required this.lotNumber,
    required this.unitKind,
    this.unitCostMinorPerUnit,
    this.germinationPercent,
    required this.acquiredAt,
    this.expiryDate,
    this.lastTestedAt,
    this.notes,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String cropId;
  final String seedId;
  final String? supplierId;
  final String? storageLocationId;
  final String lotNumber;
  final StockUnitKind unitKind;
  final int? unitCostMinorPerUnit;
  final double? germinationPercent;
  final DateTime acquiredAt;
  final DateTime? expiryDate;
  final DateTime? lastTestedAt;
  final String? notes;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Immutable read model pairing a [SeedLot] with its derived ledger balance.
class SeedLotWithBalance {
  const SeedLotWithBalance({
    required this.lot,
    required this.balance,
  });

  final SeedLot lot;
  final StockQuantity balance;

  String get id => lot.id;
  String get cropId => lot.cropId;
  String get seedId => lot.seedId;
  String get lotNumber => lot.lotNumber;
  StockUnitKind get unitKind => lot.unitKind;
  DateTime? get expiryDate => lot.expiryDate;
}
