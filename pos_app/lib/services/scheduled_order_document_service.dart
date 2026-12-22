import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/scheduled_order.dart';
import '../utils/formatters.dart';

class ScheduledOrderDocumentService {
  static Future<Uint8List> createPdf(ScheduledOrder order) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text('Rincian Pemesanan Terjadwal'),
          ),
          pw.Text('Nomor pesanan: ${order.id}'),
          pw.Text('Nama pemesan: ${order.customerName}'),
          pw.Text('Status: ${_statusLabel(order.status)}'),
          pw.Text('Jatuh tempo: ${_dateTime(order.dueAt)}'),
          pw.SizedBox(height: 16),
          pw.Text(
            'Daftar produk',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Produk', 'Jumlah', 'Harga', 'Subtotal'],
            data: order.items
                .map(
                  (item) => [
                    item.productName,
                    '${item.qty}',
                    formatCurrency(item.price),
                    formatCurrency(item.subtotal),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.grey300,
            ),
            cellPadding: const pw.EdgeInsets.all(6),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(0.8),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(1.4),
            },
          ),
          pw.SizedBox(height: 16),
          if (order.discountAmount > 0)
            _line(
              'Subtotal sebelum diskon',
              formatCurrency(order.total + order.discountAmount),
            ),
          if (order.discountAmount > 0)
            _line(
              'Diskon promo${order.promoName == null ? '' : ' (${order.promoName})'}',
              '-${formatCurrency(order.discountAmount)}',
            ),
          _line('Subtotal produk', formatCurrency(order.total)),
          _line('Biaya pengiriman', formatCurrency(order.shippingCost)),
          pw.Divider(),
          _line(
            'Total pembayaran',
            formatCurrency(order.grandTotal),
            bold: true,
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Informasi pengiriman',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(order.shippingAddress.isEmpty ? '-' : order.shippingAddress),
          pw.SizedBox(height: 18),
          pw.Text(
            'Informasi pembayaran',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            order.accountNumber.isEmpty
                ? 'Rekening belum ditentukan'
                : '${order.bankName}\n'
                    'Nomor rekening: ${order.accountNumber}\n'
                    'Atas nama: ${order.accountHolder}',
          ),
          if (order.notes.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Catatan',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text(order.notes),
          ],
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
    return pdf.save();
  }

  static Future<void> print(ScheduledOrder order) async {
    final bytes = await createPdf(order);
    await Printing.layoutPdf(
      name: filename(order),
      onLayout: (_) async => bytes,
    );
  }

  static Future<void> exportPdf(ScheduledOrder order) async {
    await Printing.sharePdf(
      bytes: await createPdf(order),
      filename: filename(order),
    );
  }

  static String filename(ScheduledOrder order) =>
      'pesanan-terjadwal-${order.id}.pdf';

  static pw.Widget _line(String label, String value, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );

  static String _statusLabel(String status) => switch (status) {
        'completed' => 'Selesai',
        'cancelled' => 'Dibatalkan',
        _ => 'Menunggu',
      };

  static String _dateTime(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }
}
