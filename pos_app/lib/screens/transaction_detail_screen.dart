import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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
          ShadCard(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDate(transaction.date),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  transaction.salesChannel.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                if (transaction.discountAmount > 0)
                  _paymentLine(
                    'Subtotal sebelum diskon',
                    transaction.total + transaction.discountAmount,
                  ),
                if (transaction.discountAmount > 0)
                  _paymentLine('Diskon', transaction.discountAmount),
                _paymentLine('Total transaksi', transaction.total),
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
              ],
            ),
          ),
          const SizedBox(height: 12),
          ShadCard(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Item transaksi',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                ...transaction.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.productName),
                              if (item.discountAmount > 0)
                                Text(
                                  'Diskon ${item.promoName ?? ''}: -${formatCurrency(item.discountAmount)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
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
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total transaksi',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                if (!transaction.salesChannel.isPlatform) ...[
                  const SizedBox(height: 8),
                  _paymentLine('Dibayar', transaction.amountPaid),
                  _paymentLine('Kembalian', transaction.changeDue),
                ],
              ],
            ),
          ),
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
