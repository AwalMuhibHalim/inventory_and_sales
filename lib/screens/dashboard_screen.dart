import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/auth_provider.dart';
import '../providers/inventory_provider.dart';
import '../providers/sync_provider.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import 'backup_restore_screen.dart';
import 'google_sheets_settings_screen.dart';
import 'platform_commission_settings_screen.dart';
import 'thermal_printer_settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.backgroundColor,
    required this.onCreateTransaction,
    required this.onManageInventory,
    required this.onManageUsers,
  });

  final Color backgroundColor;
  final VoidCallback onCreateTransaction;
  final VoidCallback onManageInventory;
  final VoidCallback onManageUsers;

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
    final todays = transactions.where((transaction) {
      final date = transaction.date.toLocal();
      return date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    });

    if (!mounted) return;
    setState(() {
      _todaySales =
          todays.fold(0.0, (sum, transaction) => sum + transaction.total);
      _todayTransactions = todays.length;
    });
  }

  Future<void> _openBackupRestore() async {
    final restored = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
    );
    if (restored != true || !mounted) return;

    final inventory = context.read<InventoryProvider>();
    final sync = context.read<SyncProvider>();
    final auth = context.read<AuthProvider>();
    try {
      await inventory.loadProducts();
      await _loadTodaySummary();
      await sync.loadSettings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Data dipulihkan, tetapi tampilan gagal dimuat ulang: $error'),
          ),
        );
      }
    }

    if (!mounted) return;
    try {
      await auth.logout();
      await auth.initialize();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sesi gagal diperbarui: $error')),
        );
      }
    }
  }

  Future<void> _editLowStockThreshold(int currentThreshold) async {
    final controller = TextEditingController(text: '$currentThreshold');
    String? validationMessage;
    final threshold = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Batas stok menipis'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Produk akan diberi peringatan jika stok tersisa sama dengan '
                'atau kurang dari batas ini.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: 'Batas stok (unit)',
                  hintText: 'Contoh: 5',
                  errorText: validationMessage,
                  border: const OutlineInputBorder(),
                ),
              ),
              const Text('Masukkan angka 0–9999.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final value = int.tryParse(controller.text.trim());
                if (value == null || value > DBHelper.maxLowStockThreshold) {
                  setDialogState(() {
                    validationMessage = 'Batas harus berupa angka 0–9999.';
                  });
                  return;
                }
                Navigator.pop(dialogContext, value);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();

    if (threshold == null || !mounted) return;
    try {
      await context.read<InventoryProvider>().setLowStockThreshold(threshold);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Batas stok gagal disimpan: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final sync = context.watch<SyncProvider>();
    final isDarkBackground = widget.backgroundColor.computeLuminance() < 0.35;
    final headingColor =
        isDarkBackground ? Colors.white : const Color(0xFF36251F);

    return Scaffold(
      backgroundColor: widget.backgroundColor,
      body: RefreshIndicator(
        onRefresh: () async {
          await inventory.loadProducts();
          await _loadTodaySummary();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              'Pantau penjualan, stok, dan transaksi hari ini.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: headingColor.withValues(alpha: 0.78),
                  ),
            ),
            const SizedBox(height: 22),
            Text(
              'Ringkasan usaha',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: headingColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
            ),
            const SizedBox(height: 14),
            _TodaySalesCard(
              sales: _todaySales,
              transactionCount: _todayTransactions,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Transaksi hari ini',
                    value: '$_todayTransactions',
                    icon: Icons.receipt_long_rounded,
                    accent: const Color(0xFF358BB4),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'Total produk',
                    value: '${inventory.totalProducts}',
                    icon: Icons.inventory_2_rounded,
                    accent: const Color(0xFFE69442),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'Total stok',
                    value: '${inventory.totalStock}',
                    icon: Icons.warehouse_rounded,
                    accent: const Color(0xFF8F56AD),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Aksi cepat',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: headingColor,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ShadButton(
                    width: double.infinity,
                    onPressed: widget.onCreateTransaction,
                    leading: const Icon(Icons.add_shopping_cart_rounded),
                    child: const Text('Transaksi baru'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ShadButton.outline(
                    width: double.infinity,
                    onPressed: widget.onManageInventory,
                    leading: const Icon(Icons.inventory_2_outlined),
                    child: const Text('Kelola stok'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Stok menipis',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: headingColor,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _editLowStockThreshold(inventory.lowStockThreshold),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text('≤ ${inventory.lowStockThreshold}'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (inventory.lowStockProducts.isEmpty)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE1F2E9),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      color: Color(0xFF438B63),
                    ),
                  ),
                  title: const Text('Stok aman'),
                  subtitle: Text(
                    'Tidak ada produk dengan stok ≤ ${inventory.lowStockThreshold} unit.',
                  ),
                ),
              )
            else
              ...inventory.lowStockProducts.map(
                (product) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFFE6E0),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFCA5548),
                      ),
                    ),
                    title: Text(product.name),
                    subtitle: Text('SKU: ${product.sku}'),
                    trailing: Text(
                      'Stok ${product.stock}',
                      style: const TextStyle(
                        color: Color(0xFFCA5548),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              'Pengaturan usaha',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: headingColor,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            _SettingCard(
              icon: sync.settings.isConfigured
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined,
              accent: const Color(0xFF438B7A),
              title: sync.settings.isConfigured
                  ? 'Penyimpanan: SQLite + Google Sheets'
                  : 'Penyimpanan: SQLite lokal',
              subtitle: sync.settings.lastSyncStatus ??
                  'Ketuk untuk mengatur konektor Google Sheets',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const GoogleSheetsSettingsScreen(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _SettingCard(
              icon: Icons.devices_rounded,
              accent: const Color(0xFF6486B8),
              title: 'Backup & restore data',
              subtitle: 'Bagikan atau pulihkan seluruh data ke perangkat lain',
              onTap: _openBackupRestore,
            ),
            const SizedBox(height: 8),
            _SettingCard(
              icon: Icons.people_outline_rounded,
              accent: const Color(0xFF8F56AD),
              title: 'Akun pengguna',
              subtitle: 'Kelola akun admin dan kasir',
              onTap: widget.onManageUsers,
            ),
            const SizedBox(height: 8),
            _SettingCard(
              icon: Icons.print_outlined,
              accent: const Color(0xFF2E9C88),
              title: 'Printer struk termal',
              subtitle: 'Pasangkan printer Bluetooth 58 mm atau 80 mm',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ThermalPrinterSettingsScreen(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _SettingCard(
              icon: Icons.storefront_outlined,
              accent: const Color(0xFFDB7890),
              title: 'Komisi e-commerce',
              subtitle: 'Atur tarif Gojek, Shopee, dan Grab',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PlatformCommissionSettingsScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodaySalesCard extends StatelessWidget {
  const _TodaySalesCard({
    required this.sales,
    required this.transactionCount,
  });

  final double sales;
  final int transactionCount;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFCA6676), Color(0xFFE49A7A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFB05D69).withValues(alpha: 0.22),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.trending_up_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PENJUALAN HARI INI',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatCurrency(sales),
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$transactionCount transaksi tercatat',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => ShadCard(
        width: double.infinity,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 13, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 21, color: accent),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: const Color(0xFF6D5A53),
                      height: 1.15,
                    ),
              ),
            ],
          ),
        ),
      );
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ShadCard(
        width: double.infinity,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: accent.withValues(alpha: 0.14),
                    child: Icon(icon, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      );
}
