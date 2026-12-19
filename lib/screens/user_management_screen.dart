import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/app_user.dart';
import '../providers/auth_provider.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  late Future<List<AppUser>> _cashiers;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _cashiers = context.read<AuthProvider>().cashiers;

  Future<void> _addCashier() async {
    final formKey = GlobalKey<FormState>();
    final username = TextEditingController();
    final password = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tambah akun kasir'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                  controller: username,
                  decoration: const InputDecoration(labelText: 'Nama pengguna'),
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Minimal 3 karakter'
                      : null),
              TextFormField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Kata sandi'),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'Minimal 6 karakter'
                      : null),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Buat akun')),
        ],
      ),
    );
    if (result != true || !mounted) {
      username.dispose();
      password.dispose();
      return;
    }
    try {
      await context
          .read<AuthProvider>()
          .createCashier(username.text, password.text);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Akun kasir berhasil dibuat')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membuat akun: $error')));
      }
    } finally {
      username.dispose();
      password.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Akun Kasir'), actions: [
          IconButton(
              onPressed: _addCashier,
              icon: const Icon(Icons.person_add_alt_1),
              tooltip: 'Tambah kasir')
        ]),
        body: FutureBuilder<List<AppUser>>(
          future: _cashiers,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Gagal memuat akun: ${snapshot.error}'));
            }
            final users = snapshot.data ?? [];
            if (users.isEmpty) {
              return const Center(child: Text('Belum ada akun kasir.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) => ShadCard(
                width: double.infinity,
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(
                      Icons.person_outline,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: Text(
                    users[index].username,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Kasir'),
                ),
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _addCashier,
            icon: const Icon(Icons.add),
            label: const Text('Tambah Kasir')),
      );
}
