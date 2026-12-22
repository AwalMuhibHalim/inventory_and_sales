import 'dart:math';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/transaction.dart';
import '../utils/receipt_formatter.dart';
import 'receipt_settings_service.dart';
import 'thermal_printer_service.dart';

class ReceiptService {
  static String _money(double value) => 'Rp ${value.toStringAsFixed(0)}';

  static Future<Uint8List> createPdf(
    SaleTransaction transaction, {
    ReceiptPrintMode mode = ReceiptPrintMode.customer,
  }) async {
    final pdf = pw.Document();
    final thankYouMessage = await ReceiptSettingsService.thankYouMessage();
    final summaryLines =
        ReceiptFormatter.summary(transaction, mode: mode).length;
    final thankYouLineCount = thankYouMessage.split('\n').fold<int>(
        0, (total, line) => total + max(1, (line.length / 30).ceil()));
    final height = max(
      300.0,
      190.0 +
          transaction.items.length * 34.0 +
          summaryLines * 14.0 +
          thankYouLineCount * 12.0,
    );
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat(226.77, height, marginAll: 12),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            mode == ReceiptPrintMode.customer
                ? 'STRUK PENJUALAN'
                : 'RINCIAN KASIR',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('No: ${transaction.id}',
              style: const pw.TextStyle(fontSize: 7)),
          pw.Text('Tanggal: ${transaction.date.toLocal()}',
              style: const pw.TextStyle(fontSize: 7)),
          pw.Divider(),
          ...transaction.items.map((item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(item.productName,
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('${item.qty} x ${_money(item.price)}',
                                style: const pw.TextStyle(fontSize: 8)),
                            pw.Text(_money(item.subtotal),
                                style: const pw.TextStyle(fontSize: 8)),
                          ]),
                      if (item.discountAmount > 0)
                        pw.Text(
                          'Diskon ${item.promoName ?? ''}: -${_money(item.discountAmount)}',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                    ]),
              )),
          pw.Divider(),
          ..._summaryLines(transaction, mode),
          pw.SizedBox(height: 12),
          pw.Text(
            thankYouMessage,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    ));
    return pdf.save();
  }

  static List<pw.Widget> _summaryLines(
    SaleTransaction transaction,
    ReceiptPrintMode mode,
  ) =>
      ReceiptFormatter.summary(transaction, mode: mode)
          .map((line) => _line(line.label, line.value, bold: line.bold))
          .toList();

  static pw.Widget _line(String label, String value, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label,
                  style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight:
                          bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
              pw.Text(value,
                  style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight:
                          bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
            ]),
      );

  static String _filename(SaleTransaction transaction) =>
      'struk-${transaction.id}.pdf';

  static Future<void> print(
    SaleTransaction transaction, {
    ReceiptPrintMode mode = ReceiptPrintMode.customer,
  }) async {
    final bytes = await createPdf(transaction, mode: mode);
    await Printing.layoutPdf(
        name: _filename(transaction), onLayout: (_) async => bytes);
  }

  static Future<void> printThermal(
    SaleTransaction transaction, {
    ReceiptPrintMode mode = ReceiptPrintMode.customer,
  }) =>
      ThermalPrinterService.printTransaction(transaction, mode: mode);

  static Future<void> share(
    SaleTransaction transaction, {
    ReceiptPrintMode mode = ReceiptPrintMode.customer,
  }) async {
    final bytes = await createPdf(transaction, mode: mode);
    await Printing.sharePdf(bytes: bytes, filename: _filename(transaction));
  }
}
