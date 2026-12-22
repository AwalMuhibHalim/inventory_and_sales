enum SalesChannel {
  store('Toko'),
  gojek('Gojek'),
  shopee('Shopee'),
  grab('Grab');

  const SalesChannel(this.label);

  final String label;

  bool get isPlatform => this != SalesChannel.store;

  static SalesChannel fromValue(Object? value) => values.firstWhere(
        (channel) => channel.name == value,
        orElse: () => SalesChannel.store,
      );
}

double platformAdjustedUnitPrice(double basePrice, double commissionRate) {
  if (!basePrice.isFinite ||
      !commissionRate.isFinite ||
      commissionRate < 0 ||
      commissionRate >= 100) {
    throw ArgumentError('Harga atau komisi platform tidak valid');
  }
  return (basePrice / (1 - commissionRate / 100)).roundToDouble();
}

class TransactionItem {
  final String productId;
  String productName;
  double price;
  double? costPrice;
  final int qty;
  double discountAmount;
  String? promoId;
  String? promoName;

  TransactionItem({
    required this.productId,
    required this.productName,
    required this.price,
    this.costPrice,
    required this.qty,
    this.discountAmount = 0,
    this.promoId,
    this.promoName,
  });

  double get subtotal => price * qty - discountAmount;

  Map<String, dynamic> toMap(String transactionId) {
    return {
      'transaction_id': transactionId,
      'product_id': productId,
      'product_name': productName,
      'price': price,
      'cost_price': costPrice,
      'qty': qty,
      'discount_amount': discountAmount,
      'promo_id': promoId,
      'promo_name': promoName,
    };
  }

  factory TransactionItem.fromMap(Map<String, dynamic> map) {
    return TransactionItem(
      productId: map['product_id'] as String,
      productName: map['product_name'] as String,
      price: (map['price'] as num).toDouble(),
      costPrice: (map['cost_price'] as num?)?.toDouble(),
      qty: map['qty'] as int,
      discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0,
      promoId: map['promo_id'] as String?,
      promoName: map['promo_name'] as String?,
    );
  }
}

class SaleTransaction {
  static const modificationWindow = Duration(days: 7);

  final String id;
  final DateTime date;
  final DateTime createdAt;
  double total;
  final double amountPaid;
  double changeDue;
  final SalesChannel salesChannel;
  final double commissionRate;
  double platformFee;
  double discountAmount;
  String? promoId;
  String? promoName;
  final List<TransactionItem> items;

  SaleTransaction({
    required this.id,
    required this.date,
    DateTime? createdAt,
    required this.total,
    this.amountPaid = 0,
    this.changeDue = 0,
    this.salesChannel = SalesChannel.store,
    this.commissionRate = 0,
    this.platformFee = 0,
    this.discountAmount = 0,
    this.promoId,
    this.promoName,
    required this.items,
  }) : createdAt = createdAt ?? DateTime.now();

  bool canModifyAt(DateTime now) => isWithinModificationWindow(date, now);

  static bool isWithinModificationWindow(
      DateTime transactionDate, DateTime now) {
    final elapsed = now.difference(transactionDate);
    return !elapsed.isNegative && elapsed <= modificationWindow;
  }

  double get netTotal => total - platformFee;
  double? get costTotal {
    if (items.any((item) => item.costPrice == null)) return null;
    return items.fold<double>(
      0,
      (sum, item) => sum + item.costPrice! * item.qty,
    );
  }

  double? get estimatedProfit {
    final cost = costTotal;
    return cost == null ? null : netTotal - cost;
  }

  double? get marginPercentage {
    final profit = estimatedProfit;
    return profit == null || netTotal <= 0 ? null : profit / netTotal * 100;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'total': total,
      'amount_paid': amountPaid,
      'change_due': changeDue,
      'sales_channel': salesChannel.name,
      'commission_rate': commissionRate,
      'platform_fee': platformFee,
      'discount_amount': discountAmount,
      'promo_id': promoId,
      'promo_name': promoName,
    };
  }

  factory SaleTransaction.fromMap(
    Map<String, dynamic> map,
    List<TransactionItem> items,
  ) {
    return SaleTransaction(
      id: map['id'] as String,
      date: DateTime.parse(map['date'] as String),
      createdAt: DateTime.parse(
        map['created_at'] as String? ?? map['date'] as String,
      ),
      total: (map['total'] as num).toDouble(),
      amountPaid: (map['amount_paid'] as num?)?.toDouble() ?? 0,
      changeDue: (map['change_due'] as num?)?.toDouble() ?? 0,
      salesChannel: SalesChannel.fromValue(map['sales_channel']),
      commissionRate: (map['commission_rate'] as num?)?.toDouble() ?? 0,
      platformFee: (map['platform_fee'] as num?)?.toDouble() ?? 0,
      discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0,
      promoId: map['promo_id'] as String?,
      promoName: map['promo_name'] as String?,
      items: items,
    );
  }
}
