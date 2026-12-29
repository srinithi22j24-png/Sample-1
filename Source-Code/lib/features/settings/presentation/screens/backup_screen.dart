import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_state_view.dart';

class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: const EmptyStateView(
        icon: Icons.backup_outlined,
        title: 'Local Backup & Restore',
        message:
            'JSON backup export and validated restore will be implemented in the offline backup milestone.',
      ),
    );
  }
}
