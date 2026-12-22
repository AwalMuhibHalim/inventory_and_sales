import 'dart:convert';

class ScheduledOrderItem {
  final String productId;
  final String productName;
  final double price;
  final int qty;
  final double discountAmount;
  final String? promoId;
  final String? promoName;

  const ScheduledOrderItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.qty,
    this.discountAmount = 0,
    this.promoId,
    this.promoName,
  });

  double get subtotal => price * qty - discountAmount;

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'productName': productName,
        'price': price,
        'qty': qty,
        'discountAmount': discountAmount,
        'promoId': promoId,
        'promoName': promoName,
      };

  factory ScheduledOrderItem.fromMap(Map<String, dynamic> map) =>
      ScheduledOrderItem(
        productId: map['productId'] as String,
        productName: map['productName'] as String,
        price: (map['price'] as num).toDouble(),
        qty: map['qty'] as int,
        discountAmount: (map['discountAmount'] as num?)?.toDouble() ?? 0,
        promoId: map['promoId'] as String?,
        promoName: map['promoName'] as String?,
      );
}

class ScheduledOrder {
  final String id;
  final String customerName;
  final double shippingCost;
  final String shippingAddress;
  final String? bankAccountId;
  final String bankName;
  final String accountHolder;
  final String accountNumber;
  final DateTime dueAt;
  final DateTime createdAt;
  final String status;
  final String notes;
  final double total;
  final String salesChannel;
  final double commissionRate;
  final double discountAmount;
  final double transactionDiscount;
  final String? promoId;
  final String? promoName;
  final bool reminderSent;
  final List<ScheduledOrderItem> items;

  const ScheduledOrder({
    required this.id,
    required this.customerName,
    this.shippingCost = 0,
    this.shippingAddress = '',
    this.bankAccountId,
    this.bankName = '',
    this.accountHolder = '',
    this.accountNumber = '',
    required this.dueAt,
    required this.createdAt,
    this.status = 'pending',
    this.notes = '',
    required this.total,
    this.salesChannel = 'store',
    this.commissionRate = 0,
    this.discountAmount = 0,
    this.transactionDiscount = 0,
    this.promoId,
    this.promoName,
    this.reminderSent = false,
    required this.items,
  });

  double get grandTotal => total + shippingCost;

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_name': customerName,
        'shipping_cost': shippingCost,
        'shipping_address': shippingAddress,
        'bank_account_id': bankAccountId,
        'bank_name': bankName,
        'account_holder': accountHolder,
        'account_number': accountNumber,
        'due_at': dueAt.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
        'status': status,
        'notes': notes,
        'total': total,
        'sales_channel': salesChannel,
        'commission_rate': commissionRate,
        'discount_amount': discountAmount,
        'transaction_discount': transactionDiscount,
        'promo_id': promoId,
        'promo_name': promoName,
        'reminder_sent': reminderSent ? 1 : 0,
        'items_json': jsonEncode(items.map((item) => item.toMap()).toList()),
      };

  factory ScheduledOrder.fromMap(Map<String, dynamic> map) {
    final decoded = jsonDecode(map['items_json'] as String) as List<dynamic>;
    return ScheduledOrder(
      id: map['id'] as String,
      customerName: map['customer_name'] as String,
      shippingCost: (map['shipping_cost'] as num?)?.toDouble() ?? 0,
      shippingAddress: (map['shipping_address'] as String?) ?? '',
      bankAccountId: map['bank_account_id'] as String?,
      bankName: (map['bank_name'] as String?) ?? '',
      accountHolder: (map['account_holder'] as String?) ?? '',
      accountNumber: (map['account_number'] as String?) ?? '',
      dueAt: DateTime.parse(map['due_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      status: map['status'] as String,
      notes: (map['notes'] as String?) ?? '',
      total: (map['total'] as num).toDouble(),
      salesChannel: (map['sales_channel'] as String?) ?? 'store',
      commissionRate: (map['commission_rate'] as num?)?.toDouble() ?? 0,
      discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0,
      transactionDiscount:
          (map['transaction_discount'] as num?)?.toDouble() ?? 0,
      promoId: map['promo_id'] as String?,
      promoName: map['promo_name'] as String?,
      reminderSent: (map['reminder_sent'] as int? ?? 0) == 1,
      items: decoded
          .map((item) =>
              ScheduledOrderItem.fromMap(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
