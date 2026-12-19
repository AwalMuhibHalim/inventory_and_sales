import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'providers/appearance_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/font_scale_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/sync_provider.dart';
import 'screens/login_screen.dart';
import 'services/backup_restore_service.dart';
import 'services/db_helper.dart';
import 'services/scheduled_sheet_sync.dart';
import 'theme/pos_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await initializeScheduledSheetSync();
  try {
    await scheduleDailyAutomaticBackup();
  } catch (error) {
    debugPrint('Gagal menjadwalkan backup otomatis: $error');
  }
  try {
    await BackupRestoreService().migrateLegacyAutomaticBackupToSharedStorage();
  } catch (error) {
    debugPrint('Gagal memindahkan backup lama ke Downloads: $error');
    try {
      await DBHelper.instance.setAppSetting(
        BackupRestoreService.automaticBackupStatusSetting,
        'Gagal memindahkan backup lama ke Downloads: $error',
      );
    } catch (statusError) {
      debugPrint('Gagal menyimpan status migrasi backup: $statusError');
    }
  }
  runApp(const POSApp());
}

class POSApp extends StatelessWidget {
  const POSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..initialize()),
        ChangeNotifierProvider(create: (_) => AppearanceProvider()),
        ChangeNotifierProvider(create: (_) => FontScaleProvider()),
        ChangeNotifierProvider(create: (_) => SyncProvider()..loadSettings()),
        ChangeNotifierProxyProvider<SyncProvider, InventoryProvider>(
          create: (_) => InventoryProvider()..loadProducts(),
          update: (_, sync, inv) =>
              (inv ?? InventoryProvider())..attachSync(sync),
        ),
        ChangeNotifierProxyProvider<SyncProvider, CartProvider>(
          create: (_) => CartProvider(),
          update: (_, sync, cart) => (cart ?? CartProvider())..attachSync(sync),
        ),
      ],
      child: const _POSMaterialApp(),
    );
  }
}

class _POSMaterialApp extends StatelessWidget {
  const _POSMaterialApp();

  @override
  Widget build(BuildContext context) {
    final backgroundColor = context.watch<AppearanceProvider>().backgroundColor;
    final fontScale = context.watch<FontScaleProvider>().scale;

    return MaterialApp(
      title: 'POS App',
      debugShowCheckedModeBanner: false,
      theme: PosTheme.light(backgroundColor: backgroundColor),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return ShadTheme(
          data: PosTheme.components(backgroundColor: backgroundColor),
          child: MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: UserTextScaler(mediaQuery.textScaler, fontScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const AuthGate(),
    );
  }
}
