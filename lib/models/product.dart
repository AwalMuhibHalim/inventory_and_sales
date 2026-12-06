import 'dart:convert';

class Product {
  final String id;
  String name;
  String sku;
  String category;
  double? costPrice;
  double price;
  int stock;
  List<String> images;

  Product({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.price,
    required this.stock,
    this.costPrice,
    this.images = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'sku': sku,
      'category': category,
      'cost_price': costPrice,
      'price': price,
      'stock': stock,
      'images': jsonEncode(images),
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String,
      name: map['name'] as String,
      sku: map['sku'] as String,
      category: map['category'] as String,
      costPrice: (map['cost_price'] as num?)?.toDouble(),
      price: (map['price'] as num).toDouble(),
      stock: map['stock'] as int,
      images: map['images'] == null ? [] : List<String>.from(jsonDecode(map['images'] as String)),
    );
  }

  Product copyWith({
    String? name,
    String? sku,
    String? category,
    double? costPrice,
    double? price,
    int? stock,
    List<String>? images,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      category: category ?? this.category,
      costPrice: costPrice ?? this.costPrice,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      images: images ?? this.images,
    );
  }
}
