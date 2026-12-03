import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/cart_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/sync_provider.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const POSApp());
}

class POSApp extends StatelessWidget {
  const POSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..initialize()),
        ChangeNotifierProvider(create: (_) => SyncProvider()..loadSettings()),
        ChangeNotifierProxyProvider<SyncProvider, InventoryProvider>(
          create: (_) => InventoryProvider()..loadProducts(),
          update: (_, sync, inv) => (inv ?? InventoryProvider())..attachSync(sync),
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
          colorSchemeSeed: const Color(0xFF2E7D32),
          appBarTheme: const AppBarTheme(centerTitle: true),
        ),
        home: const AuthGate(),
      ),
    );
  }
}
