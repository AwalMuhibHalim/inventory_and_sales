import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/product.dart';
import '../models/transaction.dart';
import '../services/db_helper.dart';
import 'sync_provider.dart';

class CartLine {
  final Product product;
  int qty;

  CartLine({required this.product, this.qty = 1});

  double get subtotal => product.price * qty;
}

class CartProvider extends ChangeNotifier {
  final DBHelper _db = DBHelper.instance;
  final _uuid = const Uuid();
  SyncProvider? _sync;

  void attachSync(SyncProvider sync) => _sync = sync;

  final Map<String, CartLine> _lines = {};

  List<CartLine> get lines => _lines.values.toList();
  int get itemCount => _lines.values.fold(0, (sum, l) => sum + l.qty);
  double get total => _lines.values.fold(0.0, (sum, l) => sum + l.subtotal);
  bool get isEmpty => _lines.isEmpty;

  void addProduct(Product product) {
    if (product.stock <= 0) return;
    if (_lines.containsKey(product.id)) {
      final line = _lines[product.id]!;
      if (line.qty < product.stock) {
        line.qty += 1;
      }
    } else {
      _lines[product.id] = CartLine(product: product, qty: 1);
    }
    notifyListeners();
  }

  void incrementQty(String productId) {
    final line = _lines[productId];
    if (line != null && line.qty < line.product.stock) {
      line.qty += 1;
      notifyListeners();
    }
  }

  void decrementQty(String productId) {
    final line = _lines[productId];
    if (line == null) return;
    if (line.qty <= 1) {
      _lines.remove(productId);
    } else {
      line.qty -= 1;
    }
    notifyListeners();
  }

  void removeProduct(String productId) {
    _lines.remove(productId);
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    notifyListeners();
  }

  Future<SaleTransaction> checkout({required double amountPaid}) async {
    if (_lines.isEmpty) {
      throw Exception('Keranjang masih kosong');
    }
    if (amountPaid < total) throw Exception('Uang diterima kurang dari total');

    final items = _lines.values
        .map((l) => TransactionItem(
              productId: l.product.id,
              productName: l.product.name,
              price: l.product.price,
              qty: l.qty,
            ))
        .toList();

    final transaction = SaleTransaction(
      id: _uuid.v4(),
      date: DateTime.now(),
      total: total,
      amountPaid: amountPaid,
      items: items,
    );

    await _db.insertTransaction(transaction);
    clear();
    unawaited(_sync?.syncTransactionInBackground(transaction));
    return transaction;
  }
}
