import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/discount_promo.dart';
import 'package:inventory_and_sales/models/product.dart';
import 'package:inventory_and_sales/models/transaction.dart';
import 'package:inventory_and_sales/providers/cart_provider.dart';

void main() {
  test('applies item and transaction promos to platform-adjusted totals', () {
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
      name: 'Potongan per unit',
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
    cart.setSalesChannel(SalesChannel.shopee, 20);
    cart.setItemPromo(product.id, itemPromo);
    cart.setTransactionPromo(transactionPromo);

    expect(cart.baseTotal, 200);
    expect(cart.subtotal, 250);
    expect(cart.itemsDiscount, 20);
    expect(cart.transactionDiscount, 23);
    expect(cart.discountTotal, 43);
    expect(cart.total, 207);
  });
}
