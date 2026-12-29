import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/alerts/presentation/screens/alerts_screen.dart';
import '../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../features/inventory/presentation/screens/batch_detail_screen.dart';
import '../features/inventory/presentation/screens/batch_form_screen.dart';
import '../features/inventory/presentation/screens/inventory_list_screen.dart';
import '../features/inventory/presentation/screens/seed_detail_screen.dart';
import '../features/inventory/presentation/screens/seed_form_screen.dart';
import '../features/ledger/domain/stock_transaction_type.dart';
import '../features/ledger/presentation/screens/ledger_screen.dart';
import '../features/ledger/presentation/screens/transaction_form_screen.dart';
import '../features/reports/presentation/screens/reports_screen.dart';
import '../features/settings/presentation/screens/audit_log_screen.dart';
import '../features/settings/presentation/screens/backup_screen.dart';
import '../features/settings/presentation/screens/locations_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/settings/presentation/screens/suppliers_screen.dart';

abstract final class AppRoutes {
  static const String home = '/';
  static const String stock = '/stock';
  static const String seedNew = '/stock/new';
  static const String register = '/register';
  static const String transactionNew = '/register/new';
  static const String reports = '/reports';
  static const String alerts = '/alerts';
  static const String settings = '/settings';
  static const String locations = '/settings/locations';
  static const String suppliers = '/settings/suppliers';
  static const String backup = '/settings/backup';
  static const String auditLog = '/settings/audit-log';

  static String seedDetail(String seedId) => '/stock/$seedId';
  static String transactionEdit(String transactionId) =>
      '/register/$transactionId/edit';
  static String seedEdit(String seedId) => '/stock/$seedId/edit';
  static String batchNew(String seedId) => '/stock/$seedId/batches/new';
  static String batchDetail(String seedId, String batchId) =>
      '/stock/$seedId/batches/$batchId';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.stock,
                builder: (context, state) => const InventoryListScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const SeedFormScreen(),
                  ),
                  GoRoute(
                    path: ':seedId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => SeedDetailScreen(
                      seedId: state.pathParameters['seedId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => SeedFormScreen(
                          seedId: state.pathParameters['seedId'],
                        ),
                      ),
                      GoRoute(
                        path: 'batches/new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => BatchFormScreen(
                          seedId: state.pathParameters['seedId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'batches/:batchId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => BatchDetailScreen(
                          seedId: state.pathParameters['seedId']!,
                          batchId: state.pathParameters['batchId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.register,
                builder: (context, state) => const LedgerScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final typeParam = state.uri.queryParameters['type'];
                      final seedId = state.uri.queryParameters['seedId'];
                      final batchId = state.uri.queryParameters['batchId'];
                      return TransactionFormScreen(
                        initialType: StockTransactionType.tryParse(typeParam),
                        initialSeedId: seedId,
                        initialBatchId: batchId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':txId/edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => TransactionFormScreen(
                      editTransactionId: state.pathParameters['txId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.reports,
                builder: (context, state) => const ReportsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.alerts,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AlertsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'locations',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const LocationsScreen(),
          ),
          GoRoute(
            path: 'suppliers',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const SuppliersScreen(),
          ),
          GoRoute(
            path: 'backup',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const BackupScreen(),
          ),
          GoRoute(
            path: 'audit-log',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const AuditLogScreen(),
          ),
        ],
      ),
    ],
  );
});

class _AppShellScaffold extends StatelessWidget {
  const _AppShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Register',
          ),
          NavigationDestination(
            icon: Icon(Icons.assessment_outlined),
            selectedIcon: Icon(Icons.assessment),
            label: 'Reports',
          ),
        ],
      ),
    );
  }
}
