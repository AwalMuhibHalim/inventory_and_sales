import '../models/transaction.dart';
import 'formatters.dart';

enum ReceiptPrintMode { customer, internal }

class ReceiptSummaryLine {
  const ReceiptSummaryLine(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;
}

class ReceiptFormatter {
  static List<ReceiptSummaryLine> summary(
    SaleTransaction transaction, {
    required ReceiptPrintMode mode,
  }) {
    if (mode == ReceiptPrintMode.customer) {
      return [
        if (transaction.discountAmount > 0)
          ReceiptSummaryLine(
            'Subtotal',
            formatCurrency(transaction.total + transaction.discountAmount),
          ),
        if (transaction.discountAmount > 0)
          ReceiptSummaryLine(
            'Diskon',
            '-${formatCurrency(transaction.discountAmount)}',
          ),
        ReceiptSummaryLine('TOTAL', formatCurrency(transaction.total),
            bold: true),
        if (!transaction.salesChannel.isPlatform) ...[
          ReceiptSummaryLine('Tunai', formatCurrency(transaction.amountPaid)),
          ReceiptSummaryLine('Kembali', formatCurrency(transaction.changeDue)),
        ],
      ];
    }

    return [
      ReceiptSummaryLine('Saluran', transaction.salesChannel.label),
      if (transaction.discountAmount > 0)
        ReceiptSummaryLine(
          'Subtotal',
          formatCurrency(transaction.total + transaction.discountAmount),
        ),
      if (transaction.discountAmount > 0)
        ReceiptSummaryLine(
          'Diskon',
          '-${formatCurrency(transaction.discountAmount)}',
        ),
      ReceiptSummaryLine('Omzet', formatCurrency(transaction.total),
          bold: true),
      if (transaction.salesChannel.isPlatform) ...[
        ReceiptSummaryLine(
          'Komisi',
          '${transaction.commissionRate.toStringAsFixed(2)}%',
        ),
        ReceiptSummaryLine(
          'Biaya platform',
          formatCurrency(transaction.platformFee),
        ),
        ReceiptSummaryLine(
          'Pendapatan bersih',
          formatCurrency(transaction.netTotal),
          bold: true,
        ),
      ],
      if (transaction.costTotal == null) ...[
        const ReceiptSummaryLine('HPP / laba / margin', 'Belum tersedia'),
      ] else ...[
        ReceiptSummaryLine('HPP', formatCurrency(transaction.costTotal!)),
        ReceiptSummaryLine(
          'Laba estimasi',
          formatCurrency(transaction.estimatedProfit!),
        ),
        ReceiptSummaryLine(
          'Margin estimasi',
          '${transaction.marginPercentage?.toStringAsFixed(1) ?? '—'}%',
        ),
      ],
      if (!transaction.salesChannel.isPlatform) ...[
        ReceiptSummaryLine('Tunai', formatCurrency(transaction.amountPaid)),
        ReceiptSummaryLine('Kembali', formatCurrency(transaction.changeDue)),
      ],
    ];
  }
}
