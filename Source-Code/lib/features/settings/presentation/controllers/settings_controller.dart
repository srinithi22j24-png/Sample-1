import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/unit_converter.dart';
import '../../domain/app_settings.dart';

abstract final class _Keys {
  static const String farmName = 'settings_farm_name';
  static const String themeMode = 'settings_theme_mode';
  static const String defaultUnit = 'settings_default_unit';
  static const String expiryWarningDays = 'settings_expiry_warning_days';
  static const String currencySymbol = 'settings_currency_symbol';
  static const String showArchived = 'settings_show_archived';
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main().',
  );
});

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final rawTheme = prefs.getString(_Keys.themeMode);
    final themeMode = switch (rawTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    return AppSettings(
      farmName: prefs.getString(_Keys.farmName) ?? '',
      themeMode: themeMode,
      defaultUnit: WeightUnit.fromCode(
        prefs.getString(_Keys.defaultUnit) ?? AppConstants.defaultUnitCode,
      ),
      expiryWarningDays: prefs.getInt(_Keys.expiryWarningDays) ??
          AppConstants.defaultExpiryWarningDays,
      currencySymbol: prefs.getString(_Keys.currencySymbol) ??
          AppConstants.defaultCurrencySymbol,
      showArchived: prefs.getBool(_Keys.showArchived) ?? false,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_Keys.themeMode, mode.name);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setFarmName(String name) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final trimmed = name.trim();
    await prefs.setString(_Keys.farmName, trimmed);
    state = state.copyWith(farmName: trimmed);
  }

  Future<void> setDefaultUnit(WeightUnit unit) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_Keys.defaultUnit, unit.code);
    state = state.copyWith(defaultUnit: unit);
  }

  Future<void> setExpiryWarningDays(int days) async {
    final safeDays = days.clamp(1, 365);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_Keys.expiryWarningDays, safeDays);
    state = state.copyWith(expiryWarningDays: safeDays);
  }

  Future<void> setShowArchived(bool value) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_Keys.showArchived, value);
    state = state.copyWith(showArchived: value);
  }
}
