import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/transaction.dart';

void main() {
  test('calculates net revenue, profit, and margin after platform commission',
      () {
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

    expect(platformAdjustedUnitPrice(10000, 20), 12500);
    expect(transaction.netTotal, 10000);
    expect(transaction.costTotal, 8000);
    expect(transaction.estimatedProfit, 2000);
    expect(transaction.marginPercentage, 20);
  });

  test('does not report a margin when a legacy item has no cost snapshot', () {
    final transaction = SaleTransaction.fromMap(
      {
        'id': 'old-tx',
        'date': '2025-01-01T10:00:00.000',
        'total': 10000,
      },
      [
        TransactionItem.fromMap({
          'product_id': 'p-1',
          'product_name': 'Legacy product',
          'price': 10000,
          'qty': 1,
          'cost_price': null,
        }),
      ],
    );

    expect(transaction.netTotal, 10000);
    expect(transaction.costTotal, isNull);
    expect(transaction.estimatedProfit, isNull);
    expect(transaction.marginPercentage, isNull);
  });
}
