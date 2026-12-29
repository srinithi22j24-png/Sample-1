enum AdjustmentKind {
  spoilage('spoilage', 'Spoilage', true),
  loss('loss', 'Loss', true),
  physicalCount('physical_count', 'Physical Count Correction', false);

  const AdjustmentKind(this.code, this.label, this.isAlwaysOutbound);

  final String code;
  final String label;
  final bool isAlwaysOutbound;

  static AdjustmentKind fromCode(String code) {
    return AdjustmentKind.values.firstWhere(
      (value) => value.code == code,
      orElse: () => AdjustmentKind.physicalCount,
    );
  }

  static AdjustmentKind? tryParse(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final value in AdjustmentKind.values) {
      if (value.code == code) return value;
    }
    return null;
  }
}
