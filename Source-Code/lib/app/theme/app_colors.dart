import 'package:flutter/material.dart';

abstract final class AppColors {
  // Primary agricultural green palette
  static const Color seedGreen = Color(0xFF2E6B3E);
  static const Color harvestAmber = Color(0xFFC27C1A);
  static const Color soilBrown = Color(0xFF6B4F35);

  // Semantic stock status colors (light mode)
  static const Color inStock = Color(0xFF2E7D32);
  static const Color lowStock = Color(0xFFD97706);
  static const Color expiringSoon = Color(0xFFE65100);
  static const Color expired = Color(0xFFB91C1C);
  static const Color outOfStock = Color(0xFF64748B);
}
