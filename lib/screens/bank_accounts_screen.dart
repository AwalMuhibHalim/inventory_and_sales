import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/bank_account.dart';
import '../services/db_helper.dart';

class BankAccountsScreen extends StatefulWidget {
  const BankAccountsScreen({super.key});

  @override
  State<BankAccountsScreen> createState() => _BankAccountsScreenState();
}

class _BankAccountsScreenState extends State<BankAccountsScreen> {
  late Future<List<BankAccount>> _future;

  @override
  void initState() {
    super.initState();
    _future = DBHelper.instance.getBankAccounts();
  }

  Future<void> _refresh() async {
    final next = DBHelper.instance.getBankAccounts();
    setState(() => _future = next);
    await next;
  }

  Future<void> _editAccount([BankAccount? account]) async {
    final bankController = TextEditingController(text: account?.bankName);
    final holderController =
        TextEditingController(text: account?.accountHolder);
    final numberController =
        TextEditingController(text: account?.accountNumber);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(account == null ? 'Tambah rekening' : 'Edit rekening'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: bankController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama bank'),
                validator: _required,
              ),
              TextFormField(
                controller: holderController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama pemilik'),
                validator: _required,
              ),
              TextFormField(
                controller: numberController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nomor rekening'),
                validator: _required,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    final bankName = bankController.text.trim();
    final accountHolder = holderController.text.trim();
    final accountNumber = numberController.text.trim();
    bankController.dispose();
    holderController.dispose();
    numberController.dispose();

    if (saved != true || !mounted) return;
    try {
      await DBHelper.instance.saveBankAccount(
        BankAccount(
          id: account?.id ?? const Uuid().v4(),
          bankName: bankName,
          accountHolder: accountHolder,
          accountNumber: accountNumber,
        ),
      );
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rekening gagal disimpan: $error')),
        );
      }
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi' : null;

  Future<void> _deleteAccount(BankAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus rekening?'),
        content: Text(
          'Rekening ${account.bankName} • ${account.accountNumber} akan dihapus dari master data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DBHelper.instance.deleteBankAccount(account.id);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rekening gagal dihapus: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Master data rekening')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _editAccount,
          icon: const Icon(Icons.add),
          label: const Text('Tambah rekening'),
        ),
        body: FutureBuilder<List<BankAccount>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Text('Gagal memuat master rekening: ${snapshot.error}'),
              );
            }
            final accounts = snapshot.data ?? const <BankAccount>[];
            if (accounts.isEmpty) {
              return const Center(
                child: Text(
                    'Belum ada rekening. Tambahkan rekening untuk dipakai pada pesanan.'),
              );
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                itemCount: accounts.length,
                itemBuilder: (context, index) {
                  final account = accounts[index];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.account_balance_outlined),
                      ),
                      title: Text(
                          '${account.bankName} • ${account.accountNumber}'),
                      subtitle: Text('Pemilik: ${account.accountHolder}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') _editAccount(account);
                          if (value == 'delete') _deleteAccount(account);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
}
