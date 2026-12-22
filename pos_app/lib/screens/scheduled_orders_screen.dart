import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/scheduled_order.dart';
import '../models/transaction.dart';
import '../providers/inventory_provider.dart';
import '../providers/sync_provider.dart';
import '../services/db_helper.dart';
import '../services/scheduled_order_document_service.dart';
import '../utils/formatters.dart';
import 'bank_accounts_screen.dart';

class ScheduledOrdersScreen extends StatefulWidget {
  const ScheduledOrdersScreen({
    super.key,
    this.onTransactionCompleted,
  });

  final VoidCallback? onTransactionCompleted;

  @override
  State<ScheduledOrdersScreen> createState() => _ScheduledOrdersScreenState();
}

class _ScheduledOrdersScreenState extends State<ScheduledOrdersScreen> {
  late Future<List<ScheduledOrder>> _future;
  final Set<String> _updatingOrderIds = {};

  @override
  void initState() {
    super.initState();
    _future = DBHelper.instance.getScheduledOrders();
  }

  Future<void> _refresh() async {
    final next = DBHelper.instance.getScheduledOrders();
    setState(() => _future = next);
    await next;
  }

  Future<void> _setStatus(ScheduledOrder order, String status) async {
    if (_updatingOrderIds.contains(order.id)) return;
    setState(() => _updatingOrderIds.add(order.id));
    try {
      if (status == 'completed') {
        final SaleTransaction transaction;
        try {
          transaction =
              await DBHelper.instance.completeScheduledOrder(order.id);
        } catch (error) {
          _showActionError('Pesanan gagal diselesaikan', error);
          return;
        }
        if (!mounted) return;

        widget.onTransactionCompleted?.call();
        unawaited(
          context.read<SyncProvider>().syncTransactionInBackground(transaction),
        );
        Object? inventoryRefreshError;
        try {
          await context.read<InventoryProvider>().loadProducts();
        } catch (error) {
          inventoryRefreshError = error;
        }
        try {
          await _refresh();
        } catch (error) {
          _showActionError('Daftar pesanan gagal dimuat ulang', error);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pesanan selesai dan masuk ke riwayat transaksi.'),
          ),
        );
        if (inventoryRefreshError != null) {
          _showActionError(
            'Transaksi tersimpan, tetapi stok di tampilan gagal diperbarui',
            inventoryRefreshError,
          );
        }
        return;
      }

      await DBHelper.instance.updateScheduledOrderStatus(order.id, status);
      if (!mounted) return;
      await _refresh();
    } catch (error) {
      _showActionError('Pesanan gagal diperbarui', error);
    } finally {
      if (mounted) {
        setState(() => _updatingOrderIds.remove(order.id));
      }
    }
  }

  Future<void> _printOrder(ScheduledOrder order) async {
    try {
      await ScheduledOrderDocumentService.print(order);
    } catch (error) {
      _showActionError('Cetak pesanan gagal', error);
    }
  }

  Future<void> _exportPdf(ScheduledOrder order) async {
    try {
      await ScheduledOrderDocumentService.exportPdf(order);
    } catch (error) {
      _showActionError('PDF pesanan gagal dibuat', error);
    }
  }

  Future<void> _shareOrder(ScheduledOrder order) async {
    final itemLines = order.items
        .map(
          (item) =>
              '- ${item.productName} x${item.qty}: ${formatCurrency(item.subtotal)}',
        )
        .join('\n');
    late ShareResult result;
    try {
      result = await SharePlus.instance.share(
        ShareParams(
          subject: 'Pemesanan ${order.customerName}',
          text: [
            'RINCIAN PEMESANAN TERJADWAL',
            'Pemesan: ${order.customerName}',
            'Status: ${_statusLabel(order.status)}',
            'Jatuh tempo: ${formatDate(order.dueAt)}',
            '',
            'Produk:',
            itemLines.isEmpty ? '-' : itemLines,
            '',
            'Subtotal: ${formatCurrency(order.total)}',
            'Biaya pengiriman: ${formatCurrency(order.shippingCost)}',
            'Total: ${formatCurrency(order.grandTotal)}',
            'Alamat pengiriman: ${order.shippingAddress}',
            if (order.accountNumber.isNotEmpty)
              'Rekening: ${order.bankName} • ${order.accountNumber} (a.n. ${order.accountHolder})',
            if (order.notes.isNotEmpty) 'Catatan: ${order.notes}',
          ].join('\n'),
        ),
      );
    } catch (error) {
      _showActionError('Rincian pesanan gagal dibagikan', error);
      return;
    }
    if (!mounted) return;
    final message = switch (result.status) {
      ShareResultStatus.success => 'Rincian pesanan dibagikan.',
      ShareResultStatus.dismissed => 'Menu berbagi ditutup.',
      ShareResultStatus.unavailable => 'Menu berbagi tidak tersedia.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _statusLabel(String status) => switch (status) {
        'completed' => 'Selesai',
        'cancelled' => 'Dibatalkan',
        _ => 'Menunggu',
      };

  void _showActionError(String action, Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action: $error')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pemesanan terjadwal'),
        actions: [
          IconButton(
            tooltip: 'Master data rekening',
            icon: const Icon(Icons.account_balance_outlined),
            onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => const BankAccountsScreen(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<ScheduledOrder>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final orders = snapshot.data ?? const <ScheduledOrder>[];
          if (orders.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada pemesanan terjadwal.\nBuat dari Keranjang dengan tombol "Jadwalkan pemesanan".',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: orders.map((order) {
                final pending = order.status == 'pending';
                final updating = _updatingOrderIds.contains(order.id);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                order.customerName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(
                                order.status == 'pending'
                                    ? 'Menunggu'
                                    : order.status == 'completed'
                                        ? 'Selesai'
                                        : 'Dibatalkan',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Jatuh tempo: ${formatDate(order.dueAt)} '
                          '${order.dueAt.hour.toString().padLeft(2, '0')}:${order.dueAt.minute.toString().padLeft(2, '0')}',
                        ),
                        Text(
                            'Subtotal pesanan: ${formatCurrency(order.total)}'),
                        if (order.discountAmount > 0)
                          Text(
                            'Diskon promo${order.promoName == null ? '' : ' (${order.promoName})'}: -${formatCurrency(order.discountAmount)}',
                          ),
                        Text(
                          'Biaya pengiriman: ${formatCurrency(order.shippingCost)}',
                        ),
                        Text(
                          'Total: ${formatCurrency(order.grandTotal)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (order.shippingAddress.isNotEmpty)
                          Text('Alamat: ${order.shippingAddress}'),
                        if (order.accountNumber.isNotEmpty) ...[
                          Text(
                            'Rekening: ${order.bankName} • ${order.accountNumber}',
                          ),
                          Text('Atas nama: ${order.accountHolder}'),
                        ],
                        Text('${order.items.length} jenis produk'),
                        if (order.notes.isNotEmpty)
                          Text('Catatan: ${order.notes}'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Cetak pesanan',
                              onPressed: () => _printOrder(order),
                              icon: const Icon(Icons.print_outlined),
                            ),
                            IconButton(
                              tooltip: 'Bagikan rincian',
                              onPressed: () => _shareOrder(order),
                              icon: const Icon(Icons.share_outlined),
                            ),
                            IconButton(
                              tooltip: 'Buat PDF',
                              onPressed: () => _exportPdf(order),
                              icon: const Icon(Icons.picture_as_pdf_outlined),
                            ),
                          ],
                        ),
                        if (pending) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: updating
                                      ? null
                                      : () => _setStatus(order, 'cancelled'),
                                  child: const Text('Batalkan'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: updating
                                      ? null
                                      : () => _setStatus(order, 'completed'),
                                  child: updating
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text('Selesai'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    );
  }
}
