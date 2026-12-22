enum DiscountPromoScope {
  item,
  transaction;

  String get label =>
      this == DiscountPromoScope.item ? 'Per item' : 'Per transaksi';

  static DiscountPromoScope fromValue(Object? value) =>
      values.firstWhere((scope) => scope.name == value);
}

enum DiscountPromoType {
  percentage,
  nominal;

  String get label =>
      this == DiscountPromoType.percentage ? 'Persentase' : 'Nominal';

  static DiscountPromoType fromValue(Object? value) =>
      values.firstWhere((type) => type.name == value);
}

class DiscountPromo {
  const DiscountPromo({
    required this.id,
    required this.name,
    required this.scope,
    required this.type,
    required this.value,
    required this.startsAt,
    required this.endsAt,
    required this.isActive,
  });

  final String id;
  final String name;
  final DiscountPromoScope scope;
  final DiscountPromoType type;
  final double value;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isActive;

  bool isAvailableAt(DateTime date) =>
      isActive && !date.isBefore(startsAt) && !date.isAfter(endsAt);

  double discountFor(double amount) {
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError.value(amount, 'amount', 'Nominal tidak valid');
    }
    final discount = type == DiscountPromoType.percentage
        ? (amount * value / 100).roundToDouble()
        : value;
    return discount.clamp(0, amount).toDouble();
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'scope': scope.name,
        'type': type.name,
        'value': value,
        'starts_at': startsAt.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
        'is_active': isActive ? 1 : 0,
      };

  factory DiscountPromo.fromMap(Map<String, Object?> map) => DiscountPromo(
        id: map['id']! as String,
        name: map['name']! as String,
        scope: DiscountPromoScope.fromValue(map['scope']),
        type: DiscountPromoType.fromValue(map['type']),
        value: (map['value']! as num).toDouble(),
        startsAt: DateTime.parse(map['starts_at']! as String),
        endsAt: DateTime.parse(map['ends_at']! as String),
        isActive: map['is_active'] == 1 || map['is_active'] == true,
      );
}
