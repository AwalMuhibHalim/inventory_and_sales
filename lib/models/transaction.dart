class TransactionItem {
  final String productId;
  String productName;
  double price;
  final int qty;

  TransactionItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.qty,
  });

  double get subtotal => price * qty;

  Map<String, dynamic> toMap(String transactionId) {
    return {
      'transaction_id': transactionId,
      'product_id': productId,
      'product_name': productName,
      'price': price,
      'qty': qty,
    };
  }

  factory TransactionItem.fromMap(Map<String, dynamic> map) {
    return TransactionItem(
      productId: map['product_id'] as String,
      productName: map['product_name'] as String,
      price: (map['price'] as num).toDouble(),
      qty: map['qty'] as int,
    );
  }
}

class SaleTransaction {
  final String id;
  final DateTime date;
  double total;
  final double amountPaid;
  double changeDue;
  final List<TransactionItem> items;

  SaleTransaction({
    required this.id,
    required this.date,
    required this.total,
    this.amountPaid = 0,
    this.changeDue = 0,
    required this.items,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'total': total,
      'amount_paid': amountPaid,
      'change_due': changeDue,
    };
  }

  factory SaleTransaction.fromMap(
    Map<String, dynamic> map,
    List<TransactionItem> items,
  ) {
    return SaleTransaction(
      id: map['id'] as String,
      date: DateTime.parse(map['date'] as String),
      total: (map['total'] as num).toDouble(),
      amountPaid: (map['amount_paid'] as num?)?.toDouble() ?? 0,
      changeDue: (map['change_due'] as num?)?.toDouble() ?? 0,
      items: items,
    );
  }
}
