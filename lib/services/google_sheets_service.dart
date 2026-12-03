import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

import '../models/google_sheets_settings.dart';
import '../models/product.dart';
import '../models/transaction.dart';

class GoogleSheetsService {
  GoogleSheetsService._internal();
  static final GoogleSheetsService instance = GoogleSheetsService._internal();

  static const _timeout = Duration(seconds: 25);
  static const _uuid = Uuid();

  Future<String> testConnection(GoogleSheetsSettings settings) async {
    final res = await _postJson(settings, {
      'action': 'ping',
      'sheets': _sheetNamesPayload(settings),
    });
    final title = (res['spreadsheetName'] as String?)?.trim();
    return title == null || title.isEmpty
        ? 'Terhubung ke Google Sheet'
        : 'Terhubung ke "$title"';
  }

  Future<void> syncProduct(GoogleSheetsSettings settings, Product product) async {
    await _postJson(settings, {
      'action': 'upsert_product',
      'sheetName': settings.productsSheetName,
      'product': _productToRowMap(product),
    });
  }

  Future<void> deleteProduct(GoogleSheetsSettings settings, String productId) async {
    await _postJson(settings, {
      'action': 'delete_product',
      'sheetName': settings.productsSheetName,
      'productId': productId,
    });
  }

  Future<void> syncTransaction(
    GoogleSheetsSettings settings,
    SaleTransaction transaction, {
    List<Product> updatedProducts = const [],
  }) async {
    await _postJson(settings, {
      'action': 'upsert_transaction',
      'sheets': _sheetNamesPayload(settings),
      'transaction': _transactionToPayload(transaction),
      'updatedProducts': updatedProducts.map(_productToRowMap).toList(),
    });
  }

  Future<String> syncAll(
    GoogleSheetsSettings settings, {
    required List<Product> products,
    required List<SaleTransaction> transactions,
  }) async {
    final res = await _postJson(settings, {
      'action': 'sync_all',
      'sheets': _sheetNamesPayload(settings),
      'products': products.map(_productToRowMap).toList(),
      'transactions': transactions.map(_transactionToPayload).toList(),
    });
    final prodCount = res['productsSynced'] ?? products.length;
    final txCount = res['transactionsSynced'] ?? transactions.length;
    return 'Tersinkron: $prodCount produk, $txCount transaksi';
  }

  Future<int> syncDailyTransactions(
    GoogleSheetsSettings settings,
    List<SaleTransaction> transactions,
  ) async {
    final res = await _postJson(settings, {
      'action': 'sync_transactions',
      'sheets': _sheetNamesPayload(settings),
      'transactions': transactions.map(_transactionToPayload).toList(),
    });
    return (res['transactionsSynced'] as num?)?.toInt() ?? transactions.length;
  }

  Future<List<Product>> fetchProducts(GoogleSheetsSettings settings) async {
    final res = await _postJson(settings, {
      'action': 'get_products',
      'sheetName': settings.productsSheetName,
    });
    final rows = res['products'];
    if (rows is! List) return [];
    final result = <Product>[];
    for (final raw in rows) {
      if (raw is! Map) continue;
      final name = (raw['name'] ?? '').toString().trim();
      final sku = (raw['sku'] ?? '').toString().trim();
      if (name.isEmpty || sku.isEmpty) continue;
      final idRaw = (raw['id'] ?? '').toString().trim();
      final price = double.tryParse((raw['price'] ?? '0').toString()) ?? 0;
      final stock = int.tryParse((raw['stock'] ?? '0').toString()) ??
          (double.tryParse((raw['stock'] ?? '0').toString())?.round() ?? 0);
      result.add(Product(
        id: idRaw.isEmpty ? _uuid.v4() : idRaw,
        name: name,
        sku: sku,
        category: (raw['category'] ?? 'Umum').toString().trim().isEmpty
            ? 'Umum'
            : (raw['category'] ?? 'Umum').toString().trim(),
        price: price < 0 ? 0 : price,
        stock: stock < 0 ? 0 : stock,
      ));
    }
    return result;
  }

  Map<String, String> _sheetNamesPayload(GoogleSheetsSettings s) => {
        'products': s.productsSheetName.trim().isEmpty ? 'Products' : s.productsSheetName.trim(),
        'transactions': s.transactionsSheetName.trim().isEmpty ? 'Transactions' : s.transactionsSheetName.trim(),
        'items': s.itemsSheetName.trim().isEmpty ? 'TransactionItems' : s.itemsSheetName.trim(),
      };

  Map<String, dynamic> _productToRowMap(Product p) => {
        'id': p.id,
        'name': p.name,
        'sku': p.sku,
        'category': p.category,
        'price': p.price,
        'stock': p.stock,
        'updated_at': DateTime.now().toIso8601String(),
      };

  Map<String, dynamic> _transactionToPayload(SaleTransaction tx) => {
        'id': tx.id,
        'date': tx.date.toIso8601String(),
        'total': tx.total,
        'amount_paid': tx.amountPaid,
        'change_due': tx.changeDue,
        'items': tx.items
            .map((i) => {
                  'product_id': i.productId,
                  'product_name': i.productName,
                  'price': i.price,
                  'qty': i.qty,
                  'subtotal': i.subtotal,
                })
            .toList(),
      };

  Future<Map<String, dynamic>> _postJson(
    GoogleSheetsSettings settings,
    Map<String, dynamic> payload,
  ) async {
    final uri = _validateWebhookUri(settings.webhookUrl);
    final bodyBytes = utf8.encode(jsonEncode(<String, dynamic>{
      ...payload,
      if (settings.secretToken.trim().isNotEmpty) 'token': settings.secretToken.trim(),
    }));

    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      var currentUri = uri;
      var method = 'POST';
      HttpClientResponse response;

      var redirects = 0;
      while (true) {
        final request = await client.openUrl(method, currentUri).timeout(_timeout);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (method == 'POST') {
          request.headers.contentType = ContentType.json;
          request.contentLength = bodyBytes.length;
          request.add(bodyBytes);
        }
        response = await request.close().timeout(_timeout);

        final isRedirect = response.statusCode == HttpStatus.movedPermanently ||
            response.statusCode == HttpStatus.found ||
            response.statusCode == HttpStatus.seeOther ||
            response.statusCode == HttpStatus.temporaryRedirect ||
            response.statusCode == HttpStatus.permanentRedirect;
        if (!isRedirect) break;

        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.isEmpty || redirects >= 5) {
          throw Exception('Terlalu banyak pengalihan (redirect) dari server Google Script');
        }
        currentUri = currentUri.resolve(location);
        if (response.statusCode != HttpStatus.temporaryRedirect &&
            response.statusCode != HttpStatus.permanentRedirect) {
          method = 'GET';
        }
        redirects++;
      }

      final rawBody = await response.transform(utf8.decoder).join().timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}: ${_shortPreview(rawBody)}');
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        throw Exception(
          'Respon bukan JSON valid. Pastikan Web App Google Apps Script di-deploy dengan akses "Anyone" (Siapa saja).',
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Format respon Google Sheet tidak dikenali');
      }
      if (decoded['ok'] != true) {
        throw Exception((decoded['error'] ?? 'Permintaan ditolak oleh Google Apps Script').toString());
      }
      return decoded;
    } on SocketException catch (e) {
      throw Exception('Tidak dapat terhubung ke internet (${e.message})');
    } on TimeoutException {
      throw Exception('Koneksi ke Google Sheet timeout. Periksa jaringan Anda.');
    } finally {
      client.close(force: true);
    }
  }

  Uri _validateWebhookUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      throw Exception('URL Web App Google Apps Script belum diisi');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
      throw Exception('URL Web App tidak valid (harus diawali https://)');
    }
    return uri;
  }

  String _shortPreview(String text) {
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.length <= 120 ? cleaned : '${cleaned.substring(0, 120)}...';
  }

  static const String appsScriptTemplate = r'''
// Tempel kode ini di Google Sheet: Extensions > Apps Script > Code.gs
// Opsional: isi SECRET_TOKEN jika ingin menyamakan dengan Token di pengaturan aplikasi.
const SECRET_TOKEN = '';

function doPost(e) {
  try {
    const payload = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    if (SECRET_TOKEN && payload.token !== SECRET_TOKEN) {
      return jsonOut({ ok: false, error: 'Token rahasia tidak valid' });
    }

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheetsCfg = payload.sheets || {};
    const productsName = payload.sheetName || sheetsCfg.products || 'Products';
    const txName = sheetsCfg.transactions || 'Transactions';
    const itemsName = sheetsCfg.items || 'TransactionItems';

    switch (payload.action) {
      case 'ping':
        ensureSheet(ss, productsName, ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at']);
        ensureSheet(ss, txName, ['id', 'date', 'total', 'amount_paid', 'change_due', 'items_summary']);
        ensureSheet(ss, itemsName, ['transaction_id', 'date', 'product_id', 'product_name', 'price', 'qty', 'subtotal']);
        return jsonOut({ ok: true, spreadsheetName: ss.getName() });

      case 'upsert_product':
        upsertProducts(ss, productsName, [payload.product]);
        return jsonOut({ ok: true });

      case 'delete_product':
        deleteRowById(ss, productsName, payload.productId);
        return jsonOut({ ok: true });

      case 'upsert_transaction':
        upsertTransactions(ss, txName, itemsName, [payload.transaction]);
        if (payload.updatedProducts && payload.updatedProducts.length) {
          upsertProducts(ss, productsName, payload.updatedProducts);
        }
        return jsonOut({ ok: true });

      case 'sync_all':
        const prods = payload.products || [];
        const txs = payload.transactions || [];
        upsertProducts(ss, productsName, prods);
        upsertTransactions(ss, txName, itemsName, txs);
        return jsonOut({ ok: true, productsSynced: prods.length, transactionsSynced: txs.length });

      case 'sync_transactions':
        if (!ss.getSheetByName(txName) || !ss.getSheetByName(itemsName)) {
          throw new Error('Sheet transaksi/detail tidak ditemukan; sinkronisasi terjadwal tidak membuat sheet baru');
        }
        const dailyTxs = payload.transactions || [];
        upsertTransactions(ss, txName, itemsName, dailyTxs);
        return jsonOut({ ok: true, transactionsSynced: dailyTxs.length });

      case 'get_products':
        return jsonOut({ ok: true, products: readProducts(ss, productsName) });

      default:
        return jsonOut({ ok: false, error: 'Aksi tidak dikenal: ' + payload.action });
    }
  } catch (err) {
    return jsonOut({ ok: false, error: String(err) });
  }
}

function ensureSheet(ss, name, headers) {
  let sheet = ss.getSheetByName(name);
  if (!sheet) {
    sheet = ss.insertSheet(name);
  }
  if (sheet.getLastRow() === 0) {
    sheet.appendRow(headers);
    sheet.getRange(1, 1, 1, headers.length).setFontWeight('bold');
  }
  return sheet;
}

function upsertProducts(ss, sheetName, products) {
  const headers = ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at'];
  const sheet = ensureSheet(ss, sheetName, headers);
  const idIndex = buildIdIndex(sheet);
  for (const p of products) {
    if (!p || !p.id) continue;
    const row = [p.id, p.name || '', p.sku || '', p.category || '', Number(p.price || 0), Number(p.stock || 0), p.updated_at || new Date().toISOString()];
    const existingRow = idIndex[p.id];
    if (existingRow) {
      sheet.getRange(existingRow, 1, 1, row.length).setValues([row]);
    } else {
      sheet.appendRow(row);
      idIndex[p.id] = sheet.getLastRow();
    }
  }
}

function deleteRowById(ss, sheetName, id) {
  if (!id) return;
  const sheet = ss.getSheetByName(sheetName);
  if (!sheet || sheet.getLastRow() < 2) return;
  const idIndex = buildIdIndex(sheet);
  if (idIndex[id]) {
    sheet.deleteRow(idIndex[id]);
  }
}

function upsertTransactions(ss, txName, itemsName, transactions) {
  const txSheet = ensureSheet(ss, txName, ['id', 'date', 'total', 'amount_paid', 'change_due', 'items_summary']);
  const itemSheet = ensureSheet(ss, itemsName, ['transaction_id', 'date', 'product_id', 'product_name', 'price', 'qty', 'subtotal']);
  const txIndex = buildIdIndex(txSheet);
  const existingItemTxIds = new Set();
  if (itemSheet.getLastRow() >= 2) {
    const col = itemSheet.getRange(2, 1, itemSheet.getLastRow() - 1, 1).getValues();
    for (const r of col) existingItemTxIds.add(String(r[0]));
  }

  for (const tx of transactions) {
    if (!tx || !tx.id) continue;
    const items = tx.items || [];
    const summary = items.map(i => `${i.product_name} x${i.qty}`).join(', ');
    const txRow = [tx.id, tx.date || '', Number(tx.total || 0), Number(tx.amount_paid || 0), Number(tx.change_due || 0), summary];
    const existingRow = txIndex[tx.id];
    if (existingRow) {
      txSheet.getRange(existingRow, 1, 1, txRow.length).setValues([txRow]);
    } else {
      txSheet.appendRow(txRow);
      txIndex[tx.id] = txSheet.getLastRow();
    }
    if (!existingItemTxIds.has(String(tx.id))) {
      for (const it of items) {
        itemSheet.appendRow([tx.id, tx.date || '', it.product_id || '', it.product_name || '', Number(it.price || 0), Number(it.qty || 0), Number(it.subtotal || 0)]);
      }
      existingItemTxIds.add(String(tx.id));
    }
  }
}

function readProducts(ss, sheetName) {
  const sheet = ensureSheet(ss, sheetName, ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at']);
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return [];
  const values = sheet.getRange(2, 1, lastRow - 1, 6).getValues();
  return values.map(r => ({
    id: String(r[0] || ''),
    name: String(r[1] || ''),
    sku: String(r[2] || ''),
    category: String(r[3] || ''),
    price: Number(r[4] || 0),
    stock: Number(r[5] || 0),
  }));
}

function buildIdIndex(sheet) {
  const map = {};
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return map;
  const ids = sheet.getRange(2, 1, lastRow - 1, 1).getValues();
  for (let i = 0; i < ids.length; i++) {
    const key = String(ids[i][0] || '').trim();
    if (key) map[key] = i + 2;
  }
  return map;
}

function jsonOut(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}
''';
}
