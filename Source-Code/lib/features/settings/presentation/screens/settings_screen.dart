import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/utils/unit_converter.dart';
import '../controllers/settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: const Text('Theme'),
            subtitle: Text(settings.themeMode.name),
            trailing: DropdownButton<ThemeMode>(
              value: settings.themeMode,
              onChanged: (mode) {
                if (mode != null) controller.setThemeMode(mode);
              },
              items: const [
                DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.scale_outlined),
            title: const Text('Default Display Unit'),
            trailing: DropdownButton<WeightUnit>(
              value: settings.defaultUnit,
              onChanged: (unit) {
                if (unit != null) controller.setDefaultUnit(unit);
              },
              items: const [
                DropdownMenuItem(value: WeightUnit.gram, child: Text('Grams (g)')),
                DropdownMenuItem(value: WeightUnit.kilogram, child: Text('Kilograms (kg)')),
                DropdownMenuItem(value: WeightUnit.quintal, child: Text('Quintals (qtl)')),
              ],
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.archive_outlined),
            title: const Text('Show archived seeds & lots'),
            value: settings.showArchived,
            onChanged: controller.setShowArchived,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.warehouse_outlined),
            title: const Text('Storage Locations'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.locations),
          ),
          ListTile(
            leading: const Icon(Icons.store_outlined),
            title: const Text('Suppliers & Sources'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.suppliers),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Backup & Restore'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.backup),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Audit Log'),
            subtitle: const Text('Review edits and deletions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.auditLog),
          ),
        ],
      ),
    );
  }
}
