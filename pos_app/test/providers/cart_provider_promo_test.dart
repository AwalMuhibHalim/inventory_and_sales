import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/discount_promo.dart';
import 'package:inventory_and_sales/models/product.dart';
import 'package:inventory_and_sales/providers/cart_provider.dart';

void main() {
  test('calculates stacked item and transaction discounts for an order', () {
    final cart = CartProvider();
    final product = Product(
      id: 'product-1',
      name: 'Produk',
      sku: 'P-1',
      category: 'Dessert',
      price: 100,
      stock: 5,
    );
    final now = DateTime.now();
    final itemPromo = DiscountPromo(
      id: 'item-promo',
      name: 'Potongan per item',
      scope: DiscountPromoScope.item,
      type: DiscountPromoType.nominal,
      value: 10,
      startsAt: now.subtract(const Duration(days: 1)),
      endsAt: now.add(const Duration(days: 1)),
      isActive: true,
    );
    final transactionPromo = DiscountPromo(
      id: 'transaction-promo',
      name: 'Promo transaksi',
      scope: DiscountPromoScope.transaction,
      type: DiscountPromoType.percentage,
      value: 10,
      startsAt: now.subtract(const Duration(days: 1)),
      endsAt: now.add(const Duration(days: 1)),
      isActive: true,
    );

    cart.addProduct(product);
    cart.incrementQty(product.id);
    cart.setItemPromo(product.id, itemPromo);
    cart.setTransactionPromo(transactionPromo);

    expect(cart.lineDiscount(cart.lines.single), 20);
    expect(cart.itemsDiscount, 20);
    expect(cart.transactionDiscount, 18);
    expect(cart.discountTotal, 38);
    expect(cart.total, 162);
  });
}
