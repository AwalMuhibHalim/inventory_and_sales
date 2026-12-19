import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/scheduled_order.dart';

void main() {
  test('scheduled order persists delivery and selected account snapshot', () {
    final order = ScheduledOrder(
      id: 'order-1',
      customerName: 'Nadia',
      shippingCost: 15000,
      shippingAddress: 'Jl. Mawar No. 8',
      bankAccountId: 'account-1',
      bankName: 'Bank Contoh',
      accountHolder: 'Toko POS',
      accountNumber: '1234567890',
      dueAt: DateTime(2026, 12, 20, 10),
      createdAt: DateTime(2026, 12, 19, 10),
      total: 85000,
      items: const [],
    );

    final restored = ScheduledOrder.fromMap(order.toMap());

    expect(restored.customerName, 'Nadia');
    expect(restored.shippingCost, 15000);
    expect(restored.shippingAddress, 'Jl. Mawar No. 8');
    expect(restored.bankAccountId, 'account-1');
    expect(restored.bankName, 'Bank Contoh');
    expect(restored.accountHolder, 'Toko POS');
    expect(restored.accountNumber, '1234567890');
    expect(restored.grandTotal, 100000);
  });
}
