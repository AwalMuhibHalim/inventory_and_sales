import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class PriceListProduct {
  const PriceListProduct({
    required this.name,
    required this.price,
  });

  final String name;
  final double price;
}

class PriceListOcrService {
  Future<List<PriceListProduct>> recognizePriceList(String imagePath) async {
    if (kIsWeb ||
        !{
          TargetPlatform.android,
          TargetPlatform.iOS,
        }.contains(defaultTargetPlatform)) {
      throw UnsupportedError(
        'Pembacaan foto price list hanya tersedia di Android dan iOS.',
      );
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return parseRecognizedText(_textRows(result));
    } finally {
      await recognizer.close();
    }
  }

  static String _textRows(RecognizedText result) {
    final lines = [
      for (final block in result.blocks)
        for (final line in block.lines)
          _RecognizedLine(
            text: line.text,
            left: line.boundingBox.left,
            top: line.boundingBox.top,
            bottom: line.boundingBox.bottom,
          ),
    ]..sort((a, b) => a.top.compareTo(b.top));
    if (lines.isEmpty) return result.text;
    final rows = <_RecognizedTextRow>[];

    for (final line in lines) {
      _RecognizedTextRow? matchingRow;
      for (final row in rows) {
        final overlap =
            math.min(row.bottom, line.bottom) - math.max(row.top, line.top);
        final minHeight = math.min(row.bottom - row.top, line.bottom - line.top);
        if (overlap >= minHeight * 0.5) {
          matchingRow = row;
          break;
        }
      }
      if (matchingRow == null) {
        rows.add(_RecognizedTextRow(line));
      } else {
        matchingRow.add(line);
      }
    }

    rows.sort((a, b) => a.top.compareTo(b.top));
    return rows.map((row) => row.text).join('\n');
  }

  static final _currencyPricePattern =
      RegExp(r'Rp\.?\s*([0-9][0-9.,]*)', caseSensitive: false);
  static final _trailingPricePattern =
      RegExp(r'([0-9][0-9.,]*)\s*(?:,-)?\s*$');

  static List<PriceListProduct> parseRecognizedText(String text) {
    final products = <PriceListProduct>[];
    String? pendingName;

    for (final rawLine in text.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty || _isHeader(line)) continue;

      final currencyMatch = _currencyPricePattern.firstMatch(line);
      final match = currencyMatch ?? _trailingPricePattern.firstMatch(line);
      if (match == null) {
        pendingName = pendingName == null ? line : '$pendingName $line';
        continue;
      }

      final rawPrice = match.group(1)!;
      final normalizedPrice = rawPrice.replaceFirst(
        RegExp(r'[.,]00$'),
        '',
      );
      final digits = normalizedPrice.replaceAll(RegExp(r'\D'), '');
      final price = int.tryParse(digits);
      if (price == null ||
          price <= 0 ||
          (currencyMatch == null && digits.length < 3)) {
        pendingName = pendingName == null ? line : '$pendingName $line';
        continue;
      }

      final name = _cleanName(
        '${line.substring(0, match.start)} ${line.substring(match.end)}',
      );
      final productName = name.isEmpty ? pendingName?.trim() ?? '' : name;
      if (productName.isNotEmpty && !_isHeader(productName)) {
        products.add(PriceListProduct(name: productName, price: price.toDouble()));
      }
      pendingName = null;
    }

    return products;
  }

  static String _cleanName(String value) => value
      .replaceAll(RegExp(r'^[\s:,|\-]+|[\s:,|\-]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _isHeader(String value) {
    final normalized = value.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return const {
      'nama',
      'namaproduk',
      'namabarang',
      'namaprodukharga',
      'namabarangharga',
      'produk',
      'barang',
      'item',
      'harga',
      'price',
      'product',
      'productname',
      'daftarharga',
      'pricelist',
    }.contains(normalized);
  }
}

class _RecognizedLine {
  const _RecognizedLine({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double bottom;
}

class _RecognizedTextRow {
  _RecognizedTextRow(_RecognizedLine line)
      : lines = [line],
        top = line.top,
        bottom = line.bottom;

  final List<_RecognizedLine> lines;
  double top;
  double bottom;

  String get text {
    lines.sort((a, b) => a.left.compareTo(b.left));
    return lines.map((line) => line.text).join(' ');
  }

  void add(_RecognizedLine line) {
    lines.add(line);
    top = math.min(top, line.top);
    bottom = math.max(bottom, line.bottom);
  }
}
