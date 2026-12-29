import '../../../../core/utils/stock_quantity.dart';
import 'adjustment_kind.dart';
import 'stock_transaction_type.dart';

class StockTransaction {
  const StockTransaction({
    required this.id,
    required this.cropId,
    required this.seedId,
    required this.seedLotId,
    required this.type,
    required this.quantityDelta,
    this.adjustmentKind,
    this.adjustmentReason,
    this.unitCostMinorPerUnit,
    this.referenceNo,
    this.fieldOrParty,
    required this.occurredAt,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String cropId;
  final String seedId;
  final String seedLotId;
  final StockTransactionType type;
  final StockQuantity quantityDelta;
  final AdjustmentKind? adjustmentKind;
  final String? adjustmentReason;
  final int? unitCostMinorPerUnit;
  final String? referenceNo;
  final String? fieldOrParty;
  final DateTime occurredAt;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  StockUnitKind get unitKind => quantityDelta.kind;
  bool get isInbound => quantityDelta.rawValue >= 0;
}
