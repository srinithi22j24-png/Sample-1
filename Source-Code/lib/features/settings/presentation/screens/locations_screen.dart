import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_state_view.dart';

class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Storage Locations')),
      body: const EmptyStateView(
        icon: Icons.warehouse_outlined,
        title: 'No storage locations yet',
        message: 'Add godowns, sheds, or drums to organize your seed lots.',
      ),
    );
  }
}
