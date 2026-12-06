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
  bool _isCheckingOut = false;
  SalesChannel _salesChannel = SalesChannel.store;
  double _commissionRate = 0;

  List<CartLine> get lines => _lines.values.toList();
  int get itemCount => _lines.values.fold(0, (sum, l) => sum + l.qty);
  SalesChannel get salesChannel => _salesChannel;
  double get commissionRate => _commissionRate;
  double get baseTotal =>
      _lines.values.fold(0.0, (sum, line) => sum + line.subtotal);
  double get total =>
      _lines.values.fold(0.0, (sum, line) => sum + lineSubtotal(line));
  double get platformFee =>
      _salesChannel.isPlatform ? (total * _commissionRate / 100).roundToDouble() : 0;
  double get netTotal => total - platformFee;
  bool get isEmpty => _lines.isEmpty;
  bool get isCheckingOut => _isCheckingOut;

  double unitPrice(Product product) => _salesChannel.isPlatform
      ? platformAdjustedUnitPrice(product.price, _commissionRate)
      : product.price;

  double lineSubtotal(CartLine line) => unitPrice(line.product) * line.qty;

  void setSalesChannel(SalesChannel channel, double commissionRate) {
    if (_isCheckingOut) return;
    if (!commissionRate.isFinite ||
        commissionRate < 0 ||
        commissionRate >= 100 ||
        (!channel.isPlatform && commissionRate != 0)) {
      throw ArgumentError('Persentase komisi platform tidak valid');
    }
    _salesChannel = channel;
    _commissionRate = commissionRate;
    notifyListeners();
  }

  void addProduct(Product product) {
    if (_isCheckingOut) return;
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
    if (_isCheckingOut) return;
    final line = _lines[productId];
    if (line != null && line.qty < line.product.stock) {
      line.qty += 1;
      notifyListeners();
    }
  }

  void decrementQty(String productId) {
    if (_isCheckingOut) return;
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
    if (_isCheckingOut) return;
    _lines.remove(productId);
    notifyListeners();
  }

  void clear() {
    if (_isCheckingOut) return;
    _lines.clear();
    notifyListeners();
  }

  Future<SaleTransaction> checkout({required double amountPaid}) async {
    if (_isCheckingOut) {
      throw StateError('Checkout sedang diproses');
    }
    if (_lines.isEmpty) {
      throw StateError('Keranjang masih kosong');
    }
    if (!amountPaid.isFinite) {
      throw StateError('Nominal pembayaran tidak valid');
    }
    if (amountPaid < total) {
      throw StateError('Uang diterima kurang dari total');
    }
    if (_salesChannel.isPlatform && (amountPaid - total).abs() > 0.01) {
      throw StateError('Nominal penjualan platform harus sesuai total order');
    }

    _isCheckingOut = true;
    notifyListeners();

    try {
      final items = _lines.values
          .map((l) => TransactionItem(
                productId: l.product.id,
                productName: l.product.name,
                price: unitPrice(l.product),
                qty: l.qty,
              ))
          .toList();

      final transaction = SaleTransaction(
        id: _uuid.v4(),
        date: DateTime.now(),
        total: total,
        amountPaid: amountPaid,
        salesChannel: _salesChannel,
        commissionRate: _commissionRate,
        items: items,
      );

      await _db.insertTransaction(transaction);
      _lines.clear();
      _salesChannel = SalesChannel.store;
      _commissionRate = 0;
      unawaited(_sync?.syncTransactionInBackground(transaction));
      return transaction;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }
}
