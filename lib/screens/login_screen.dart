import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/auth_provider.dart';
import '../providers/inventory_provider.dart';
import '../providers/sync_provider.dart';
import 'backup_restore_screen.dart';
import 'home_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.user != null) {
      return const HomeScreen();
    }
    return LoginScreen(isSetup: auth.needsSetup);
  }
}

class LoginScreen extends StatefulWidget {
  final bool isSetup;
  const LoginScreen({super.key, required this.isSetup});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      if (widget.isSetup) {
        await auth.createFirstAdmin(_username.text, _password.text);
      } else {
        await auth.login(_username.text, _password.text);
      }
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final restored = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
    );
    if (restored != true || !mounted) {
      return;
    }

    final auth = context.read<AuthProvider>();
    final inventory = context.read<InventoryProvider>();
    final sync = context.read<SyncProvider>();
    try {
      await auth.initialize();
      await inventory.loadProducts();
      await sync.loadSettings();
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = 'Data pulih, tetapi tampilan gagal dimuat ulang: $error',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ShadCard(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.cake_rounded,
                        size: 36,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.isSetup ? 'Siapkan toko Anda' : 'Selamat datang',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.isSetup
                          ? 'Buat akun admin untuk mulai mengelola POS.'
                          : 'Masuk untuk melanjutkan ke Dessert POS.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    if (widget.isSetup) ...[
                      const SizedBox(height: 8),
                      const Text(
                          'Akun admin pertama akan mengelola akun kasir.',
                          textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: 20),
                    TextField(
                        controller: _username,
                        autofocus: true,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                            labelText: 'Nama pengguna',
                            border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(
                        controller: _password,
                        obscureText: true,
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(
                            labelText: 'Kata sandi (minimal 6 karakter)',
                            border: OutlineInputBorder())),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 18),
                    ShadButton(
                      width: double.infinity,
                      onPressed: _busy ? null : _submit,
                      leading: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : null,
                      child: Text(
                        widget.isSetup ? 'Buat akun admin' : 'Masuk',
                      ),
                    ),
                    if (widget.isSetup) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _busy ? null : _restoreBackup,
                        icon: const Icon(Icons.settings_backup_restore_rounded),
                        label: const Text('Pulihkan backup perangkat lain'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
