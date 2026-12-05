import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';

import 'dashboard_screen.dart';
import 'google_sheets_settings_screen.dart';
import 'history_screen.dart';
import 'inventory_screen.dart';
import 'sales_screen.dart';
import 'sales_report_screen.dart';
import 'user_management_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  int _historyRevision = 0;
  int _reportRevision = 0;
  int _dashboardRevision = 0;

  void _onTransactionCompleted() {
    if (!mounted) return;
    setState(() {
      _historyRevision++;
      _reportRevision++;
      _dashboardRevision++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final syncConfigured = context.watch<SyncProvider>().settings.isConfigured;
    final screens = user.isAdmin
        ? [
            DashboardScreen(key: ValueKey('dashboard-$_dashboardRevision')),
            const InventoryScreen(),
            SalesScreen(onTransactionCompleted: _onTransactionCompleted),
            HistoryScreen(key: ValueKey('history-$_historyRevision')),
            SalesReportScreen(key: ValueKey('report-$_reportRevision')),
            const UserManagementScreen(),
          ]
        : [
            SalesScreen(onTransactionCompleted: _onTransactionCompleted),
            HistoryScreen(key: ValueKey('history-$_historyRevision')),
            SalesReportScreen(key: ValueKey('report-$_reportRevision')),
          ];
    final destinations = user.isAdmin
        ? const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Inventory'),
            NavigationDestination(icon: Icon(Icons.point_of_sale_outlined), selectedIcon: Icon(Icons.point_of_sale), label: 'Penjualan'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Riwayat'),
            NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Laporan'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Akun'),
          ]
        : const [
            NavigationDestination(icon: Icon(Icons.point_of_sale_outlined), selectedIcon: Icon(Icons.point_of_sale), label: 'Penjualan'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Riwayat'),
            NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Laporan'),
          ];
    final selectedIndex = _index < screens.length ? _index : 0;
    return Scaffold(
      body: Column(children: [
        SafeArea(bottom: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(children: [
            CircleAvatar(radius: 16, child: Icon(user.isAdmin ? Icons.admin_panel_settings : Icons.person, size: 18)),
            const SizedBox(width: 8),
            Expanded(child: Text('${user.username} • ${user.isAdmin ? 'Admin' : 'Kasir'}', style: const TextStyle(fontWeight: FontWeight.w600))),
            if (user.isAdmin)
              IconButton(
                tooltip: 'Pengaturan Google Sheet',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const GoogleSheetsSettingsScreen(),
                  ),
                ),
                icon: Icon(
                  syncConfigured ? Icons.cloud_done_outlined : Icons.cloud_sync_outlined,
                  color: syncConfigured ? Colors.green : null,
                ),
              ),
            IconButton(tooltip: 'Keluar', onPressed: () => context.read<AuthProvider>().logout(), icon: const Icon(Icons.logout)),
          ]),
        )),
        Expanded(child: IndexedStack(index: selectedIndex, children: screens)),
        NavigationBar(selectedIndex: selectedIndex, onDestinationSelected: (i) => setState(() {
          _index = i;
          if (user.isAdmin) {
            if (i == 0) _dashboardRevision++;
            if (i == 3) _historyRevision++;
            if (i == 4) _reportRevision++;
          } else {
            if (i == 1) _historyRevision++;
            if (i == 2) _reportRevision++;
          }
        }), destinations: destinations),
      ]),
    );
  }
}
