import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../utils/stock_status.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      StockStatus.inStock => AppColors.inStock,
      StockStatus.lowStock => AppColors.lowStock,
      StockStatus.expiringSoon => AppColors.expiringSoon,
      StockStatus.expired => AppColors.expired,
      StockStatus.outOfStock => AppColors.outOfStock,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
