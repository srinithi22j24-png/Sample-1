import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_state_view.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers & Sources')),
      body: const EmptyStateView(
        icon: Icons.store_outlined,
        title: 'No suppliers added',
        message: 'Save dealers, cooperatives, or farm-saved seed sources.',
      ),
    );
  }
}
