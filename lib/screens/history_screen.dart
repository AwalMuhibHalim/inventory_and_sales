import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/transaction.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import 'transaction_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<SaleTransaction>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = DBHelper.instance.getTransactions();
  }

  Future<void> _refresh() async {
    final next = DBHelper.instance.getTransactions();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat transaksi'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang riwayat',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<SaleTransaction>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _EmptyState(
              icon: Icons.error_outline,
              title: 'Riwayat belum dapat dimuat',
              message: '${snapshot.error}',
              action: TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi')),
            );
          }
          final transactions = snapshot.data ?? const <SaleTransaction>[];
          final visible = transactions.where((transaction) {
            final query = _query.trim().toLowerCase();
            if (query.isEmpty) return true;
            return transaction.id.toLowerCase().contains(query) ||
                transaction.items.any(
                    (item) => item.productName.toLowerCase().contains(query));
          }).toList();
          return RefreshIndicator(
            onRefresh: _refresh,
            child: transactions.isEmpty
                ? ListView(children: const [
                    SizedBox(height: 80),
                    _EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'Belum ada transaksi',
                        message: 'Transaksi yang selesai akan muncul di sini.')
                  ])
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    children: [
                      Text('Semua penjualan tersimpan',
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Text(
                          '${transactions.length} transaksi • terbaru ditampilkan lebih dulu',
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 18),
                      TextField(
                        onChanged: (value) => setState(() => _query = value),
                        decoration: const InputDecoration(
                            hintText: 'Cari nomor transaksi atau produk',
                            prefixIcon: Icon(Icons.search),
                            isDense: true),
                      ),
                      const SizedBox(height: 14),
                      if (visible.isEmpty)
                        const _EmptyState(
                            icon: Icons.search_off,
                            title: 'Tidak ada hasil',
                            message: 'Coba kata pencarian lain.')
                      else
                        ...visible.map((transaction) =>
                            _TransactionCard(transaction: transaction)),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({required this.transaction});
  final SaleTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemCount =
        transaction.items.fold<int>(0, (sum, item) => sum + item.qty);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ShadCard(
        width: double.infinity,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    TransactionDetailScreen(transaction: transaction),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                CircleAvatar(
                    radius: 23,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(Icons.receipt_long_outlined,
                        color: theme.colorScheme.primary)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(formatDate(transaction.date),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text(
                          '${transaction.items.length} jenis produk • $itemCount item',
                          style: theme.textTheme.bodyMedium),
                      Text(
                        '${transaction.salesChannel.label} • Komisi ${formatCurrency(transaction.platformFee)} • Bersih ${formatCurrency(transaction.netTotal)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        transaction.costTotal == null
                            ? 'Margin tidak tersedia: HPP belum tercatat'
                            : 'Laba ${formatCurrency(transaction.estimatedProfit!)} • Margin ${transaction.marginPercentage?.toStringAsFixed(1) ?? '—'}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: transaction.costTotal == null
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ])),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('Omzet', style: theme.textTheme.bodySmall),
                  Text(formatCurrency(transaction.total),
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Icon(Icons.chevron_right,
                      size: 18, color: theme.colorScheme.onSurfaceVariant),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {required this.icon,
      required this.title,
      required this.message,
      this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ]),
      );
}
