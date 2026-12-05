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
        pageFormat: PdfPageFormat.a4,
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
              ['Total penjualan', formatCurrency(revenue)],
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
              'ID transaksi',
              'Tanggal',
              'Produk dan jumlah',
              'Total'
            ],
            data: transactions.isEmpty
                ? [
                    [
                      '-',
                      '-',
                      'Tidak ada transaksi pada filter ini',
                      formatCurrency(0)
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
                      transaction.id,
                      formatDate(transaction.date),
                      items.isEmpty ? '-' : items,
                      formatCurrency(transaction.total),
                    ];
                  }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellPadding: const pw.EdgeInsets.all(6),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.7),
              1: pw.FlexColumnWidth(1.5),
              2: pw.FlexColumnWidth(2.4),
              3: pw.FlexColumnWidth(1.4),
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
