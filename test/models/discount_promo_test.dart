import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/discount_promo.dart';

void main() {
  final startsAt = DateTime(2026, 12, 1);
  final endsAt = DateTime(2026, 12, 31, 23, 59, 59);

  test('calculates nominal and percentage discounts without exceeding price',
      () {
    final nominal = DiscountPromo(
      id: 'nominal',
      name: 'Potongan',
      scope: DiscountPromoScope.item,
      type: DiscountPromoType.nominal,
      value: 5000,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: true,
    );
    final percentage = DiscountPromo(
      id: 'percentage',
      name: 'Persen',
      scope: DiscountPromoScope.transaction,
      type: DiscountPromoType.percentage,
      value: 12.5,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: true,
    );

    expect(nominal.discountFor(3000), 3000);
    expect(nominal.discountFor(10000), 5000);
    expect(percentage.discountFor(10000), 1250);
  });

  test('requires an active promo within its inclusive validity period', () {
    final promo = DiscountPromo(
      id: 'promo',
      name: 'Promo',
      scope: DiscountPromoScope.item,
      type: DiscountPromoType.percentage,
      value: 10,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: true,
    );

    expect(promo.isAvailableAt(startsAt), isTrue);
    expect(promo.isAvailableAt(endsAt), isTrue);
    expect(promo.isAvailableAt(startsAt.subtract(const Duration(seconds: 1))),
        isFalse);
    expect(
      DiscountPromo.fromMap({...promo.toMap(), 'is_active': 0})
          .isAvailableAt(startsAt),
      isFalse,
    );
  });
}
