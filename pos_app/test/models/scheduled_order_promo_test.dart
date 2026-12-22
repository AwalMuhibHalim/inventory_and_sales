import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/scheduled_order.dart';

void main() {
  test('scheduled order preserves item and transaction promo snapshots', () {
    final order = ScheduledOrder(
      id: 'order-1',
      customerName: 'Nadia',
      dueAt: DateTime(2026, 12, 24),
      createdAt: DateTime(2026, 12, 22),
      total: 162,
      discountAmount: 38,
      transactionDiscount: 18,
      promoId: 'transaction-promo',
      promoName: 'Promo akhir tahun',
      items: const [
        ScheduledOrderItem(
          productId: 'product-1',
          productName: 'Produk',
          price: 100,
          qty: 2,
          discountAmount: 20,
          promoId: 'item-promo',
          promoName: 'Potongan per item',
        ),
      ],
    );

    final restored = ScheduledOrder.fromMap(order.toMap());

    expect(restored.total, 162);
    expect(restored.discountAmount, 38);
    expect(restored.transactionDiscount, 18);
    expect(restored.promoId, 'transaction-promo');
    expect(restored.items.single.subtotal, 180);
    expect(restored.items.single.discountAmount, 20);
    expect(restored.items.single.promoName, 'Potongan per item');
  });
}
