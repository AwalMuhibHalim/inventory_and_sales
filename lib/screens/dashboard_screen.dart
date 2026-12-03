import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/inventory_provider.dart';
import '../providers/sync_provider.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import 'google_sheets_settings_screen.dart';
import 'thermal_printer_settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  double _todaySales = 0;
  int _todayTransactions = 0;

  @override
  void initState() {
    super.initState();
    _loadTodaySummary();
  }

  Future<void> _loadTodaySummary() async {
    final transactions = await DBHelper.instance.getTransactions();
    final now = DateTime.now();
    final todays = transactions.where((t) {
      final date = t.date.toLocal();
      return date.year == now.year && date.month == now.month && date.day == now.day;
    });

    if (!mounted) return;
    setState(() {
      _todaySales = todays.fold(0.0, (sum, t) => sum + t.total);
      _todayTransactions = todays.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final sync = context.watch<SyncProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Ringkasan usaha')),
      body: RefreshIndicator(
        onRefresh: () async {
          await inventory.loadProducts();
          await _loadTodaySummary();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text('Pantau penjualan, stok, dan transaksi hari ini.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.4,
              children: [
                _StatCard(
                  title: 'Penjualan Hari Ini',
                  value: formatCurrency(_todaySales),
                  icon: Icons.trending_up,
                  color: Colors.green,
                ),
                _StatCard(
                  title: 'Transaksi Hari Ini',
                  value: '$_todayTransactions',
                  icon: Icons.receipt,
                  color: Colors.blue,
                ),
                _StatCard(
                  title: 'Total Produk',
                  value: '${inventory.totalProducts}',
                  icon: Icons.inventory_2,
                  color: Colors.orange,
                ),
                _StatCard(
                  title: 'Total Stok',
                  value: '${inventory.totalStock}',
                  icon: Icons.warehouse,
                  color: Colors.purple,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: Icon(
                  sync.settings.isConfigured ? Icons.cloud_done : Icons.cloud_off,
                  color: sync.settings.isConfigured ? Colors.green : Colors.grey,
                ),
                title: Text(
                  sync.settings.isConfigured
                      ? 'Penyimpanan: SQLite + Google Sheet'
                      : 'Penyimpanan: SQLite Lokal',
                ),
                subtitle: Text(
                  sync.settings.lastSyncStatus ??
                      'Ketuk untuk atur konektor Google Sheet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const GoogleSheetsSettingsScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(backgroundColor: Theme.of(context).colorScheme.secondaryContainer, child: Icon(Icons.print_outlined, color: Theme.of(context).colorScheme.secondary)),
                title: const Text('Printer struk termal', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Pasangkan printer Bluetooth 58 mm atau 80 mm'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ThermalPrinterSettingsScreen())),
              ),
            ),
            const SizedBox(height: 24),
            if (inventory.lowStockProducts.isNotEmpty) ...[
              const Text(
                'Stok Menipis (≤ 5)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...inventory.lowStockProducts.map(
                (p) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber, color: Colors.red),
                    title: Text(p.name),
                    subtitle: Text('SKU: ${p.sku}'),
                    trailing: Text(
                      'Stok: ${p.stock}',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 28),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              title,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
