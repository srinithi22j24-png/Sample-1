import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/unit_converter.dart';

class AppSettings {
  const AppSettings({
    this.farmName = '',
    this.themeMode = ThemeMode.system,
    this.defaultUnit = WeightUnit.kilogram,
    this.expiryWarningDays = AppConstants.defaultExpiryWarningDays,
    this.currencySymbol = AppConstants.defaultCurrencySymbol,
    this.showArchived = false,
  });

  final String farmName;
  final ThemeMode themeMode;
  final WeightUnit defaultUnit;
  final int expiryWarningDays;
  final String currencySymbol;
  final bool showArchived;

  AppSettings copyWith({
    String? farmName,
    ThemeMode? themeMode,
    WeightUnit? defaultUnit,
    int? expiryWarningDays,
    String? currencySymbol,
    bool? showArchived,
  }) {
    return AppSettings(
      farmName: farmName ?? this.farmName,
      themeMode: themeMode ?? this.themeMode,
      defaultUnit: defaultUnit ?? this.defaultUnit,
      expiryWarningDays: expiryWarningDays ?? this.expiryWarningDays,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      showArchived: showArchived ?? this.showArchived,
    );
  }
}
