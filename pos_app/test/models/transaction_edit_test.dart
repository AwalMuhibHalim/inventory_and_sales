import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/transaction.dart';

void main() {
  group('transaction modification window', () {
    final createdAt = DateTime(2026, 12, 21, 10);

    test('allows modifications through the one-week boundary', () {
      expect(
        SaleTransaction.isWithinModificationWindow(
          createdAt,
          createdAt.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    });

    test('rejects modifications after one week and before transaction date', () {
      expect(
        SaleTransaction.isWithinModificationWindow(
          createdAt,
          createdAt.add(const Duration(days: 7, milliseconds: 1)),
        ),
        isFalse,
      );
      expect(
        SaleTransaction.isWithinModificationWindow(
          createdAt,
          createdAt.subtract(const Duration(seconds: 1)),
        ),
        isFalse,
      );
    });
  });
}
