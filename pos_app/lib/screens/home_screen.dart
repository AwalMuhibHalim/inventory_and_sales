import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/auth_provider.dart';
import '../providers/font_scale_provider.dart';
import '../services/db_helper.dart';
import '../services/scheduled_order_notification_service.dart';
import '../theme/pos_theme.dart';

import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'inventory_screen.dart';
import 'sales_screen.dart';
import 'sales_report_screen.dart';
import 'discount_promos_screen.dart';
import 'user_management_screen.dart';

enum _AppearanceOption { backgroundColor, fontSize, discountPromos }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _backgroundSettingKey = 'home_background_color';
  static const _defaultBackgroundColor = PosTheme.canvas;
  static const _backgroundColors = <Color>[
    PosTheme.canvas,
    Color(0xFFF0F4EF),
    Color(0xFFEAF2F1),
    Color(0xFFF5EFE6),
    Color(0xFFF4EBE8),
    Color(0xFFEFF0F6),
    Color(0xFFF1F4ED),
  ];

  int _index = 0;
  int _historyRevision = 0;
  int _reportRevision = 0;
  int _dashboardRevision = 0;
  Color _backgroundColor = _defaultBackgroundColor;

  @override
  void initState() {
    super.initState();
    _loadBackgroundColor();
    _loadFontScale();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScheduledOrderNotificationService.instance.initialize(context);
      }
    });
  }

  @override
  void dispose() {
    ScheduledOrderNotificationService.instance.dispose();
    super.dispose();
  }

  Future<void> _loadBackgroundColor() async {
    try {
      final saved = await DBHelper.instance.getAppSetting(
        _backgroundSettingKey,
      );
      final color = saved == null ? null : _parseHexColor(saved);
      if (saved != null && color == null) {
        throw const FormatException('Warna latar tersimpan tidak valid.');
      }

      if (mounted && color != null) setState(() => _backgroundColor = color);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Warna latar gagal dimuat: $error')),
        );
      }
    }
  }

  Future<void> _loadFontScale() async {
    final fontScale = context.read<FontScaleProvider>();
    try {
      await fontScale.load();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ukuran teks gagal dimuat: $error')),
        );
      }
    }
  }

  Future<void> _chooseFontScale() async {
    final fontScale = context.read<FontScaleProvider>();
    var selectedScale = fontScale.scale;
    final scale = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Ukuran teks aplikasi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Contoh tampilan',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20 * selectedScale,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Slider(
                value: selectedScale,
                min: FontScaleProvider.minScale,
                max: FontScaleProvider.maxScale,
                divisions: 7,
                label: '${(selectedScale * 100).round()}%',
                onChanged: (value) =>
                    setDialogState(() => selectedScale = value),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Kecil', style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    '${(selectedScale * 100).round()}%',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text('Besar', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => setDialogState(() => selectedScale = 1),
              child: const Text('Normal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedScale),
              child: const Text('Terapkan'),
            ),
          ],
        ),
      ),
    );
    if (scale == null || !mounted) return;

    try {
      await fontScale.setScale(scale);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ukuran teks gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _chooseBackgroundColor() async {
    final controller =
        TextEditingController(text: _colorToHex(_backgroundColor));
    Color? selectedColor = _backgroundColor;
    final color = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Warna latar beranda'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: selectedColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.black12),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Palet warna'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _backgroundColors.map((color) {
                    final selected =
                        color.toARGB32() == selectedColor?.toARGB32();
                    return InkWell(
                      onTap: () => setDialogState(() {
                        selectedColor = color;
                        controller.text = _colorToHex(color);
                      }),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.black12,
                            width: selected ? 3 : 1,
                          ),
                        ),
                        child:
                            selected ? const Icon(Icons.check, size: 18) : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLength: 7,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Warna kustom (HEX)',
                    hintText: '#FFF5ED',
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setDialogState(() {
                    selectedColor = _parseHexColor(value);
                  }),
                ),
                Text(
                  'Contoh: #FFF5ED. Warna diterapkan pada latar beranda dan tersimpan di perangkat ini.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: selectedColor == null
                  ? null
                  : () => Navigator.pop(dialogContext, selectedColor),
              child: const Text('Terapkan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();

    if (color == null || !mounted) return;
    try {
      await DBHelper.instance.setAppSetting(
        _backgroundSettingKey,
        _colorToHex(color),
      );
      if (mounted) setState(() => _backgroundColor = color);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Warna latar gagal disimpan: $error')),
        );
      }
    }
  }

  Color? _parseHexColor(String value) {
    final hex = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(hex)) return null;
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }

  String _colorToHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

  void _onTransactionCompleted() {
    if (!mounted) return;
    setState(() {
      _historyRevision++;
      _reportRevision++;
      _dashboardRevision++;
    });
  }

  Future<void> _logout() async {
    try {
      await context.read<AuthProvider>().logout();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sesi gagal diakhiri: $error')),
        );
      }
    }
  }

  void _selectDestination(int index, {required bool isAdmin}) {
    setState(() {
      _index = index;
      if (isAdmin) {
        if (index == 0) _dashboardRevision++;
        if (index == 3) _historyRevision++;
        if (index == 4) _reportRevision++;
      } else {
        if (index == 1) _historyRevision++;
        if (index == 2) _reportRevision++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final foregroundColor = _backgroundColor.computeLuminance() < 0.35
        ? Colors.white
        : PosTheme.ink;
    final screens = user.isAdmin
        ? [
            DashboardScreen(
              key: ValueKey('dashboard-$_dashboardRevision'),
              backgroundColor: _backgroundColor,
              onCreateTransaction: () =>
                  _selectDestination(2, isAdmin: user.isAdmin),
              onManageInventory: () =>
                  _selectDestination(1, isAdmin: user.isAdmin),
              onManageUsers: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const UserManagementScreen(),
                ),
              ),
            ),
            const InventoryScreen(),
            SalesScreen(onTransactionCompleted: _onTransactionCompleted),
            HistoryScreen(key: ValueKey('history-$_historyRevision')),
            SalesReportScreen(key: ValueKey('report-$_reportRevision')),
          ]
        : [
            SalesScreen(onTransactionCompleted: _onTransactionCompleted),
            HistoryScreen(key: ValueKey('history-$_historyRevision')),
            SalesReportScreen(key: ValueKey('report-$_reportRevision')),
          ];
    final destinations = user.isAdmin
        ? const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Inventory',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale),
              label: 'Penjualan',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Laporan',
            ),
          ]
        : const [
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale),
              label: 'Penjualan',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Laporan',
            ),
          ];
    final selectedIndex = _index < screens.length ? _index : 0;

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
              child: ShadCard(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(
                        Icons.cake_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dessert POS',
                            style: TextStyle(
                              color: foregroundColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${user.username} • ${user.isAdmin ? 'Admin' : 'Kasir'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: foregroundColor.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<_AppearanceOption>(
                      tooltip: 'Atur tampilan',
                      icon: Icon(Icons.tune_rounded, color: foregroundColor),
                      onSelected: (option) {
                        switch (option) {
                          case _AppearanceOption.backgroundColor:
                            _chooseBackgroundColor();
                          case _AppearanceOption.fontSize:
                            _chooseFontScale();
                          case _AppearanceOption.discountPromos:
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const DiscountPromosScreen(),
                              ),
                            );
                        }
                      },
                      itemBuilder: (context) => [
                        if (user.isAdmin)
                          const PopupMenuItem(
                            value: _AppearanceOption.discountPromos,
                            child: Row(
                              children: [
                                Icon(Icons.discount_outlined),
                                SizedBox(width: 12),
                                Text('Master diskon & promo'),
                              ],
                            ),
                          ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: _AppearanceOption.backgroundColor,
                          child: Row(
                            children: [
                              Icon(Icons.palette_outlined),
                              SizedBox(width: 12),
                              Text('Warna latar'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: _AppearanceOption.fontSize,
                          child: Row(
                            children: [
                              Icon(Icons.text_fields_rounded),
                              SizedBox(width: 12),
                              Text('Ukuran teks'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: 'Keluar',
                      onPressed: _logout,
                      icon: Icon(Icons.logout, color: foregroundColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(index: selectedIndex, children: screens),
          ),
          NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStatePropertyAll(
                TextStyle(
                  color: foregroundColor,
                  fontSize: 11,
                ),
              ),
              iconTheme: WidgetStatePropertyAll(
                IconThemeData(color: foregroundColor),
              ),
            ),
            child: NavigationBar(
              backgroundColor: _backgroundColor,
              indicatorColor: Color.lerp(
                _backgroundColor,
                Theme.of(context).colorScheme.primary,
                0.18,
              ),
              selectedIndex: selectedIndex,
              labelBehavior: user.isAdmin
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (index) =>
                  _selectDestination(index, isAdmin: user.isAdmin),
              destinations: destinations,
            ),
          ),
        ],
      ),
    );
  }
}
