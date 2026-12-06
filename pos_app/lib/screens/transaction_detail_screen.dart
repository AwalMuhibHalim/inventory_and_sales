import 'package:flutter/material.dart';

import '../models/transaction.dart';
import '../utils/formatters.dart';
import '../services/receipt_service.dart';
import '../services/thermal_printer_service.dart';
import '../utils/receipt_formatter.dart';

class TransactionDetailScreen extends StatelessWidget {
  final SaleTransaction transaction;

  const TransactionDetailScreen({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
        actions: [
          PopupMenuButton<ReceiptPrintMode>(
            tooltip: 'Cetak Bluetooth',
            icon: const Icon(Icons.bluetooth),
            onSelected: (mode) => _run(
              context,
              (transaction) => ThermalPrinterService.printTransaction(
                transaction,
                mode: mode,
              ),
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: ReceiptPrintMode.customer,
                child: Text('Struk pelanggan'),
              ),
              PopupMenuItem(
                value: ReceiptPrintMode.internal,
                child: Text('Rincian kasir (omzet, komisi, margin)'),
              ),
            ],
          ),
          IconButton(
              tooltip: 'Cetak struk',
              icon: const Icon(Icons.print_outlined),
              onPressed: () => _run(context, ReceiptService.print)),
          IconButton(
              tooltip: 'Bagikan PDF',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => _run(context, ReceiptService.share)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            formatDate(transaction.date),
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Text('Saluran penjualan: ${transaction.salesChannel.label}'),
          _paymentLine('Omzet', transaction.total),
          _paymentLine('Komisi platform', transaction.platformFee),
          _paymentLine('Pendapatan bersih', transaction.netTotal),
          if (transaction.costTotal != null)
            _paymentLine('Total HPP', transaction.costTotal!),
          if (transaction.estimatedProfit != null)
            _paymentLine('Laba estimasi', transaction.estimatedProfit!),
          if (transaction.marginPercentage != null)
            _paymentLine(
              'Margin estimasi',
              transaction.marginPercentage!,
              suffix: '%',
            ),
          const Divider(height: 24),
          ...transaction.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(item.productName),
                  ),
                  Expanded(
                    flex: 1,
                    child: Text(
                      'x${item.qty}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      formatCurrency(item.subtotal),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total omzet',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                formatCurrency(transaction.total),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!transaction.salesChannel.isPlatform) ...[
            _paymentLine('Dibayar', transaction.amountPaid),
            _paymentLine('Kembalian', transaction.changeDue),
          ],
        ],
      ),
    );
  }

  Widget _paymentLine(String label, double amount, {String suffix = ''}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label),
          Text(
              '${suffix == '%' ? amount.toStringAsFixed(1) : formatCurrency(amount)}$suffix')
        ]),
      );

  Future<void> _run(BuildContext context,
      Future<void> Function(SaleTransaction) action) async {
    try {
      await action(transaction);
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Struk gagal diproses: $error')));
    }
  }
}
