import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'providers/cart_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/font_scale_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/sync_provider.dart';
import 'screens/login_screen.dart';
import 'services/scheduled_sheet_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await initializeScheduledSheetSync();
  runApp(const POSApp());
}

class POSApp extends StatelessWidget {
  const POSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..initialize()),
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
      child: MaterialApp(
        title: 'POS App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF167A68)),
          scaffoldBackgroundColor: const Color(0xFFF4F7F6),
          appBarTheme: const AppBarTheme(
            centerTitle: false,
            backgroundColor: Color(0xFFF4F7F6),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleTextStyle: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: Color(0xFF17211F)),
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE3EAE7))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE3EAE7))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide:
                    const BorderSide(color: Color(0xFF167A68), width: 1.5)),
          ),
          filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 14))),
          navigationBarTheme: const NavigationBarThemeData(
              backgroundColor: Colors.white,
              indicatorColor: Color(0xFFD9EEE8),
              elevation: 4),
        ),
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          final fontScale = context.watch<FontScaleProvider>().scale;
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: UserTextScaler(mediaQuery.textScaler, fontScale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const AuthGate(),
      ),
    );
  }
}
