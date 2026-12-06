import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/transaction.dart';
import 'package:inventory_and_sales/utils/receipt_formatter.dart';

void main() {
  final transaction = SaleTransaction(
    id: 'tx-1',
    date: DateTime(2026, 1, 1),
    total: 12500,
    salesChannel: SalesChannel.shopee,
    commissionRate: 20,
    platformFee: 2500,
    items: [
      TransactionItem(
        productId: 'p-1',
        productName: 'Product',
        price: 12500,
        costPrice: 8000,
        qty: 1,
      ),
    ],
  );

  test('customer receipt summary contains no internal financial details', () {
    final lines = ReceiptFormatter.summary(
      transaction,
      mode: ReceiptPrintMode.customer,
    );
    final labels = lines.map((line) => line.label.toLowerCase()).join(' ');

    expect(labels, contains('total'));
    expect(labels, isNot(contains('omzet')));
    expect(labels, isNot(contains('komisi')));
    expect(labels, isNot(contains('hpp')));
    expect(labels, isNot(contains('laba')));
    expect(labels, isNot(contains('margin')));
  });

  test('internal cashier summary includes platform fee and margin details', () {
    final lines = ReceiptFormatter.summary(
      transaction,
      mode: ReceiptPrintMode.internal,
    );
    final labels = lines.map((line) => line.label.toLowerCase()).join(' ');

    expect(labels, contains('omzet'));
    expect(labels, contains('komisi'));
    expect(labels, contains('pendapatan bersih'));
    expect(labels, contains('hpp'));
    expect(labels, contains('laba estimasi'));
    expect(labels, contains('margin estimasi'));
  });
}
