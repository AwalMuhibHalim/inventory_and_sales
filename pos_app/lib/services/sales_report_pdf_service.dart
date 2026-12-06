import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/transaction.dart';
import '../utils/formatters.dart';

class SalesReportPdfService {
  static Future<void> export({
    required DateTime start,
    required DateTime end,
    required String periodLabel,
    required String searchQuery,
    required List<SaleTransaction> transactions,
    required double target,
  }) async {
    final revenue = transactions.fold<double>(
        0, (total, transaction) => total + transaction.total);
    final platformFees = transactions.fold<double>(
        0, (total, transaction) => total + transaction.platformFee);
    final netRevenue = transactions.fold<double>(
        0, (total, transaction) => total + transaction.netTotal);
    final hasCompleteCost = transactions.isNotEmpty &&
        transactions.every((transaction) => transaction.costTotal != null);
    final costTotal = hasCompleteCost
        ? transactions.fold<double>(
            0, (total, transaction) => total + transaction.costTotal!)
        : null;
    final estimatedProfit = costTotal == null ? null : netRevenue - costTotal;
    final marginPercentage = estimatedProfit == null || netRevenue <= 0
        ? null
        : estimatedProfit / netRevenue * 100;
    final units = transactions.fold<int>(
      0,
      (total, transaction) =>
          total +
          transaction.items.fold<int>(0, (count, item) => count + item.qty),
    );
    final achievement = target <= 0 ? 0.0 : revenue / target;
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text('Laporan Penjualan'),
          ),
          pw.Text('Periode: $periodLabel'),
          pw.Text('Tanggal: ${formatDate(start)} — ${formatDate(end)}'),
          pw.Text(
            'Filter transaksi: ${searchQuery.trim().isEmpty ? 'Semua transaksi' : searchQuery.trim()}',
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const ['Ringkasan', 'Nilai'],
            data: [
              ['Omzet', formatCurrency(revenue)],
              ['Komisi platform', formatCurrency(platformFees)],
              ['Pendapatan bersih', formatCurrency(netRevenue)],
              [
                'Total HPP',
                transactions.isEmpty
                    ? '—'
                    : costTotal == null
                        ? 'Tidak lengkap - HPP beberapa transaksi belum tersimpan'
                        : formatCurrency(costTotal),
              ],
              [
                'Laba estimasi',
                transactions.isEmpty
                    ? '—'
                    : estimatedProfit == null
                        ? 'Tidak tersedia - HPP belum lengkap'
                        : formatCurrency(estimatedProfit),
              ],
              [
                'Margin estimasi',
                marginPercentage == null
                    ? '—'
                    : '${marginPercentage.toStringAsFixed(1)}%',
              ],
              ['Jumlah transaksi', '${transactions.length}'],
              ['Unit terjual', '$units'],
              ['Target periode', formatCurrency(target)],
              [
                'Pencapaian target',
                '${(achievement * 100).toStringAsFixed(0)}%'
              ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellPadding: const pw.EdgeInsets.all(6),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Rincian transaksi',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: const [
              'ID / tanggal / saluran',
              'Produk dan jumlah',
              'Omzet',
              'Komisi',
              'Bersih',
              'HPP / laba / margin'
            ],
            data: transactions.isEmpty
                ? [
                    [
                      'Tidak ada transaksi pada filter ini',
                      '-',
                      formatCurrency(0),
                      formatCurrency(0),
                      formatCurrency(0),
                      '—',
                    ],
                  ]
                : transactions.map((transaction) {
                    final items = transaction.items
                        .map(
                          (item) =>
                              '${item.productName} (${item.qty}x @ ${formatCurrency(item.price)})',
                        )
                        .join('\n');
                    return [
                      '${transaction.id}\n${formatDate(transaction.date)}\n${transaction.salesChannel.label}',
                      items.isEmpty ? '-' : items,
                      formatCurrency(transaction.total),
                      formatCurrency(transaction.platformFee),
                      formatCurrency(transaction.netTotal),
                      transaction.estimatedProfit == null
                          ? 'HPP belum tersedia'
                          : '${formatCurrency(transaction.costTotal!)}\n'
                              '${formatCurrency(transaction.estimatedProfit!)}\n'
                              '${transaction.marginPercentage?.toStringAsFixed(1) ?? '—'}%',
                    ];
                  }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellPadding: const pw.EdgeInsets.all(6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2.4),
              2: pw.FlexColumnWidth(1.1),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(1.2),
              5: pw.FlexColumnWidth(1.8),
            },
          ),
        ],
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
      ),
    );

    final filename =
        'laporan-penjualan-${start.year}${start.month.toString().padLeft(2, '0')}${start.day.toString().padLeft(2, '0')}-'
        '${end.year}${end.month.toString().padLeft(2, '0')}${end.day.toString().padLeft(2, '0')}.pdf';
    await Printing.sharePdf(bytes: await pdf.save(), filename: filename);
  }
}
