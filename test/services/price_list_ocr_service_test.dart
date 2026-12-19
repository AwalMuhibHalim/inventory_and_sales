import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/price_list_ocr_service.dart';

void main() {
  group('PriceListOcrService.parseRecognizedText', () {
    test('extracts multiple product names and Indonesian prices', () {
      final products = PriceListOcrService.parseRecognizedText(
        'Nama Produk | Harga\n'
        'Brownies Coklat | Rp 15.000\n'
        'Cookies 12,500\n'
        'Keripik 500g 25000\n'
        'Sponge Rp 15.000,00\n'
        'Kue Rp 10.000,-',
      );

      expect(products, hasLength(5));
      expect(products[0].name, 'Brownies Coklat');
      expect(products[0].price, 15000);
      expect(products[1].name, 'Cookies');
      expect(products[1].price, 12500);
      expect(products[2].name, 'Keripik 500g');
      expect(products[2].price, 25000);
      expect(products[3].name, 'Sponge');
      expect(products[3].price, 15000);
      expect(products[4].name, 'Kue');
      expect(products[4].price, 10000);
    });

    test('pairs product names with prices printed on separate lines', () {
      final products = PriceListOcrService.parseRecognizedText(
        'Nama Barang\nBrownies\nRp 15.000\nCookies\nRp 12.000',
      );

      expect(products, hasLength(2));
      expect(products.map((product) => product.name), [
        'Brownies',
        'Cookies',
      ]);
    });

    test('ignores headers and unrelated short numbers', () {
      final products = PriceListOcrService.parseRecognizedText(
        'Daftar Harga\nProduk\nHarga\nCake 12',
      );

      expect(products, isEmpty);
    });
  });
}
