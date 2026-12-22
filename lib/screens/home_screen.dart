import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/appearance_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/font_scale_provider.dart';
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
  static const _chromeAnimationDuration = Duration(milliseconds: 220);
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
  bool _chromeVisible = true;
  Timer? _chromeTimer;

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
    _chromeTimer?.cancel();
    ScheduledOrderNotificationService.instance.dispose();
    super.dispose();
  }

  Future<void> _loadBackgroundColor() async {
    try {
      await context.read<AppearanceProvider>().load();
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
    final appearance = context.read<AppearanceProvider>();
    final controller = TextEditingController(
      text: AppearanceProvider.colorToHex(appearance.backgroundColor),
    );
    Color? selectedColor = appearance.backgroundColor;
    final color = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Warna latar aplikasi'),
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
                        controller.text = AppearanceProvider.colorToHex(color);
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
                    selectedColor = AppearanceProvider.parseHexColor(value);
                  }),
                ),
                Text(
                  'Contoh: #FFF5ED. Warna diterapkan ke semua layar dan tersimpan di perangkat ini.',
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
      await appearance.setBackgroundColor(color);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Warna latar gagal disimpan: $error')),
        );
      }
    }
  }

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
    _chromeTimer?.cancel();
    setState(() {
      _chromeVisible = true;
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

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical ||
        notification is! UserScrollNotification) {
      return false;
    }

    _chromeTimer?.cancel();
    if (notification.direction == ScrollDirection.idle) {
      _chromeTimer = Timer(const Duration(milliseconds: 850), () {
        if (mounted && !_chromeVisible) {
          setState(() => _chromeVisible = true);
        }
      });
    } else if (_chromeVisible) {
      setState(() => _chromeVisible = false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final backgroundColor = context.watch<AppearanceProvider>().backgroundColor;
    final foregroundColor =
        backgroundColor.computeLuminance() < 0.35 ? Colors.white : PosTheme.ink;
    final screens = user.isAdmin
        ? [
            DashboardScreen(
              key: ValueKey('dashboard-$_dashboardRevision'),
              backgroundColor: backgroundColor,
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
      backgroundColor: backgroundColor,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: AnimatedSize(
              duration: _chromeAnimationDuration,
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: _chromeAnimationDuration,
                transitionBuilder: (child, animation) => SizeTransition(
                  sizeFactor: animation,
                  axisAlignment: -1,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.08),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                ),
                child: _chromeVisible
                    ? Padding(
                        key: const ValueKey('header-visible'),
                        padding: const EdgeInsets.fromLTRB(12, 3, 8, 3),
                        child: ShadCard(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 2,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                child: Icon(
                                  Icons.cake_rounded,
                                  size: 19,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 9),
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
                                        color: foregroundColor.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<_AppearanceOption>(
                                tooltip: 'Atur tampilan',
                                icon: Icon(
                                  Icons.tune_rounded,
                                  color: foregroundColor,
                                ),
                                onSelected: (option) {
                                  switch (option) {
                                    case _AppearanceOption.backgroundColor:
                                      _chooseBackgroundColor();
                                    case _AppearanceOption.fontSize:
                                      _chooseFontScale();
                                    case _AppearanceOption.discountPromos:
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const DiscountPromosScreen(),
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
                                        Text('Warna latar semua layar'),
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
                                icon: Icon(
                                  Icons.logout,
                                  color: foregroundColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox(
                        key: ValueKey('header-hidden'),
                      ),
              ),
            ),
          ),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: IndexedStack(index: selectedIndex, children: screens),
            ),
          ),
          AnimatedSize(
            duration: _chromeAnimationDuration,
            curve: Curves.easeInOut,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: _chromeAnimationDuration,
              transitionBuilder: (child, animation) => SizeTransition(
                sizeFactor: animation,
                axisAlignment: 1,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.08),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
              ),
              child: _chromeVisible
                  ? NavigationBarTheme(
                      key: const ValueKey('navigation-visible'),
                      data: NavigationBarThemeData(
                        height: 64,
                        labelTextStyle: WidgetStatePropertyAll(
                          TextStyle(
                            color: foregroundColor,
                            fontSize: 10,
                          ),
                        ),
                        iconTheme: WidgetStatePropertyAll(
                          IconThemeData(color: foregroundColor),
                        ),
                      ),
                      child: NavigationBar(
                        backgroundColor: backgroundColor,
                        indicatorColor: Color.lerp(
                          backgroundColor,
                          Theme.of(context).colorScheme.primary,
                          0.18,
                        ),
                        selectedIndex: selectedIndex,
                        labelBehavior: user.isAdmin
                            ? NavigationDestinationLabelBehavior
                                .onlyShowSelected
                            : NavigationDestinationLabelBehavior.alwaysShow,
                        onDestinationSelected: (index) =>
                            _selectDestination(index, isAdmin: user.isAdmin),
                        destinations: destinations,
                      ),
                    )
                  : SizedBox(
                      key: const ValueKey('navigation-hidden'),
                      height: MediaQuery.paddingOf(context).bottom,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
