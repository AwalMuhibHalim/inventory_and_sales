import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/transaction.dart';

void main() {
  group('transaction modification window', () {
    final transactionDate = DateTime(2026, 12, 14, 10);

    test('allows changes through the one-week boundary', () {
      expect(
        SaleTransaction.isWithinModificationWindow(
          transactionDate,
          transactionDate.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    });

    test('rejects changes after one week and before transaction date', () {
      expect(
        SaleTransaction.isWithinModificationWindow(
          transactionDate,
          transactionDate.add(const Duration(days: 7, milliseconds: 1)),
        ),
        isFalse,
      );
      expect(
        SaleTransaction.isWithinModificationWindow(
          transactionDate,
          transactionDate.subtract(const Duration(seconds: 1)),
        ),
        isFalse,
      );
    });
  });
}
