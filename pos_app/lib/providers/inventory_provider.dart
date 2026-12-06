import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/product.dart';
import '../services/db_helper.dart';
import 'sync_provider.dart';

class InventoryProvider extends ChangeNotifier {
  final DBHelper _db = DBHelper.instance;
  final _uuid = const Uuid();
  SyncProvider? _sync;

  void attachSync(SyncProvider sync) => _sync = sync;

  List<Product> _products = [];
  String _searchQuery = '';
  bool _isLoading = false;
  int _lowStockThreshold = DBHelper.defaultLowStockThreshold;

  bool get isLoading => _isLoading;

  List<Product> get products {
    if (_searchQuery.isEmpty) return _products;
    final q = _searchQuery.toLowerCase();
    return _products
        .where((p) =>
            p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q))
        .toList();
  }

  int get totalProducts => _products.length;
  int get totalStock => _products.fold(0, (sum, p) => sum + p.stock);
  int get lowStockThreshold => _lowStockThreshold;
  List<Product> get lowStockProducts =>
      _products.where((p) => p.stock <= _lowStockThreshold).toList();

  Future<void> loadProducts() async {
    _isLoading = true;
    notifyListeners();
    try {
      _products = await _db.getProducts();
      _lowStockThreshold = await _db.getLowStockThreshold();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setLowStockThreshold(int threshold) async {
    await _db.setLowStockThreshold(threshold);
    _lowStockThreshold = threshold;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> addProduct({
    required String name,
    required String sku,
    required String category,
    required double costPrice,
    required double price,
    required int stock,
    List<String> images = const [],
  }) async {
    if (!costPrice.isFinite || costPrice < 0) {
      throw ArgumentError('HPP harus angka nol atau lebih');
    }
    if (await _db.skuExists(sku)) throw Exception('SKU sudah digunakan');
    final product = Product(
      id: _uuid.v4(),
      name: name,
      sku: sku,
      category: category,
      costPrice: costPrice,
      price: price,
      stock: stock,
      images: images,
    );
    await _db.insertProduct(product);
    await loadProducts();
    unawaited(_sync?.syncProductInBackground(product));
  }

  Future<void> updateProduct(Product product) async {
    if (product.costPrice == null ||
        !product.costPrice!.isFinite ||
        product.costPrice! < 0) {
      throw ArgumentError('HPP harus angka nol atau lebih');
    }
    if (await _db.skuExists(product.sku, excludingId: product.id)) {
      throw Exception('SKU sudah digunakan');
    }
    await _db.updateProduct(product);
    await loadProducts();
    unawaited(_sync?.syncProductInBackground(product));
  }

  Future<void> deleteProduct(String id) async {
    await _db.deleteProduct(id);
    await loadProducts();
    unawaited(_sync?.deleteProductInBackground(id));
  }
}
