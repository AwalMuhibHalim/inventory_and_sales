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

  Future<void> syncProduct(
      GoogleSheetsSettings settings, Product product) async {
    await _postJson(settings, {
      'action': 'upsert_product',
      'sheetName': settings.productsSheetName,
      'product': _productToRowMap(product),
    });
  }

  Future<void> deleteProduct(
      GoogleSheetsSettings settings, String productId) async {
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
    }, timeout: const Duration(minutes: 2));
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
    if (rows is! List) {
      throw const FormatException(
        'Format data produk dari Google Sheet tidak valid',
      );
    }

    final result = <Product>[];
    final ids = <String>{};
    final skus = <String>{};
    for (var index = 0; index < rows.length; index++) {
      final raw = rows[index];
      if (raw is! Map) {
        throw FormatException(
          'Data produk pada baris ${index + 2} tidak berbentuk objek',
        );
      }
      if (raw.values.every(
        (value) => value == null || value.toString().trim().isEmpty,
      )) {
        continue;
      }

      final name = (raw['name'] ?? '').toString().trim();
      final sku = (raw['sku'] ?? '').toString().trim();
      if (name.isEmpty || sku.isEmpty) {
        throw FormatException(
          'Nama dan SKU wajib diisi pada baris ${index + 2}',
        );
      }

      final rowNumber = index + 2;
      final idRaw = (raw['id'] ?? '').toString().trim();
      final id = idRaw.isEmpty ? _uuid.v4() : idRaw;
      final price = _parseSheetNumber(raw['price'], 'harga', rowNumber);
      final stockValue = _parseSheetNumber(raw['stock'], 'stok', rowNumber);
      final costPriceRaw = raw['cost_price'];
      final costPrice = costPriceRaw == null ||
              costPriceRaw.toString().trim().isEmpty
          ? null
          : _parseSheetNumber(costPriceRaw, 'HPP', rowNumber);
      if (price < 0) {
        throw FormatException(
            'Harga tidak boleh negatif pada baris $rowNumber');
      }
      if (costPrice != null && costPrice < 0) {
        throw FormatException('HPP tidak boleh negatif pada baris $rowNumber');
      }
      if (stockValue < 0 || stockValue != stockValue.truncateToDouble()) {
        throw FormatException(
          'Stok harus berupa bilangan bulat nol atau lebih pada baris $rowNumber',
        );
      }
      if (!ids.add(id)) {
        throw FormatException('ID produk duplikat pada baris $rowNumber');
      }
      if (!skus.add(sku.toLowerCase())) {
        throw FormatException('SKU produk duplikat pada baris $rowNumber');
      }

      final category = (raw['category'] ?? '').toString().trim();
      result.add(Product(
        id: id,
        name: name,
        sku: sku,
        category: category.isEmpty ? 'Umum' : category,
        costPrice: costPrice,
        price: price,
        stock: stockValue.toInt(),
      ));
    }
    return result;
  }

  double _parseSheetNumber(dynamic value, String field, int rowNumber) {
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString().trim() ?? '');
    if (parsed == null || !parsed.isFinite) {
      throw FormatException(
        'Nilai $field tidak valid pada baris $rowNumber',
      );
    }
    return parsed;
  }

  Map<String, String> _sheetNamesPayload(GoogleSheetsSettings s) => {
        'products': s.productsSheetName.trim().isEmpty
            ? 'Products'
            : s.productsSheetName.trim(),
        'transactions': s.transactionsSheetName.trim().isEmpty
            ? 'Transactions'
            : s.transactionsSheetName.trim(),
        'items': s.itemsSheetName.trim().isEmpty
            ? 'TransactionItems'
            : s.itemsSheetName.trim(),
      };

  Map<String, dynamic> _productToRowMap(Product p) => {
        'id': p.id,
        'name': p.name,
        'sku': p.sku,
        'category': p.category,
        'price': p.price,
        'stock': p.stock,
        'updated_at': DateTime.now().toIso8601String(),
        'cost_price': p.costPrice,
      };

  Map<String, dynamic> _transactionToPayload(SaleTransaction tx) => {
        'id': tx.id,
        'date': tx.date.toIso8601String(),
        'total': tx.total,
        'amount_paid': tx.amountPaid,
        'change_due': tx.changeDue,
        'sales_channel': tx.salesChannel.name,
        'commission_rate': tx.commissionRate,
        'platform_fee': tx.platformFee,
        'net_total': tx.netTotal,
        'cost_total': tx.costTotal,
        'items': tx.items
            .map((i) => {
                  'product_id': i.productId,
                  'product_name': i.productName,
                  'price': i.price,
                  'cost_price': i.costPrice,
                  'qty': i.qty,
                  'subtotal': i.subtotal,
                })
            .toList(),
      };

  Future<Map<String, dynamic>> _postJson(
    GoogleSheetsSettings settings,
    Map<String, dynamic> payload, {
    Duration timeout = _timeout,
  }
  ) async {
    final uri = validateWebhookUrl(settings.webhookUrl);
    final bodyBytes = utf8.encode(jsonEncode(<String, dynamic>{
      ...payload,
      if (settings.secretToken.trim().isNotEmpty)
        'token': settings.secretToken.trim(),
    }));

    final client = HttpClient()..connectionTimeout = timeout;
    final timeoutWatch = Stopwatch()..start();
    Duration remainingTimeout() {
      final remaining = timeout - timeoutWatch.elapsed;
      return remaining.isNegative ? Duration.zero : remaining;
    }

    try {
      var currentUri = uri;
      var method = 'POST';
      HttpClientResponse response;

      var redirects = 0;
      while (true) {
        final request = await client
            .openUrl(method, currentUri)
            .timeout(remainingTimeout());
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (method == 'POST') {
          request.headers.contentType = ContentType.json;
          request.contentLength = bodyBytes.length;
          request.add(bodyBytes);
        }
        response = await request.close().timeout(remainingTimeout());

        final isRedirect = response.statusCode == HttpStatus.movedPermanently ||
            response.statusCode == HttpStatus.found ||
            response.statusCode == HttpStatus.seeOther ||
            response.statusCode == HttpStatus.temporaryRedirect ||
            response.statusCode == HttpStatus.permanentRedirect;
        if (!isRedirect) break;

        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>().timeout(remainingTimeout());
        if (location == null || location.isEmpty || redirects >= 5) {
          throw Exception(
              'Terlalu banyak pengalihan (redirect) dari server Google Script');
        }
        final nextUri = currentUri.resolve(location);
        const allowedRedirectHosts = {
          'script.google.com',
          'script.googleusercontent.com',
        };
        if (nextUri.scheme != 'https' ||
            nextUri.port != 443 ||
            nextUri.userInfo.isNotEmpty ||
            !allowedRedirectHosts.contains(nextUri.host.toLowerCase())) {
          throw Exception(
            'Web App mengalihkan koneksi ke luar Google Apps Script. '
            'Pastikan deployment diatur ke "Execute as: Me" dan akses "Anyone".',
          );
        }
        currentUri = nextUri;
        if (response.statusCode != HttpStatus.temporaryRedirect &&
            response.statusCode != HttpStatus.permanentRedirect) {
          method = 'GET';
        }
        redirects++;
      }

      final rawBody = await response
          .transform(utf8.decoder)
          .join()
          .timeout(remainingTimeout());
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == HttpStatus.unauthorized ||
            response.statusCode == HttpStatus.forbidden) {
          throw Exception(
              'Web App menolak akses. Set deployment menjadi "Execute as: Me" dan akses "Anyone", lalu deploy versi baru.');
        }
        if (response.statusCode == HttpStatus.notFound) {
          throw Exception(
              'Deployment tidak ditemukan. Salin ulang URL /exec dari Deploy > Manage deployments.');
        }
        throw Exception(
            'HTTP ${response.statusCode}: ${_shortPreview(rawBody)}');
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        final bodyLower = rawBody.toLowerCase();
        if (bodyLower.contains('accounts.google.com') ||
            bodyLower.contains('sign in') ||
            bodyLower.contains('signin')) {
          throw Exception(
            'Google meminta login. Ubah deployment Web App menjadi "Execute as: Me" dan akses "Anyone", lalu deploy versi baru.',
          );
        }
        if (bodyLower.contains('script function not found')) {
          throw Exception(
              'Deployment Apps Script memakai kode lama atau tidak berisi doPost. Tempel kode terbaru lalu deploy versi baru.');
        }
        if (bodyLower.contains('requested document does not exist')) {
          throw Exception(
            'URL deployment tidak ditemukan. Salin kembali URL Web App yang berakhir /exec dari Deploy > Manage deployments.',
          );
        }
        throw Exception(
          'Server tidak mengembalikan JSON (HTTP ${response.statusCode}). Pastikan URL adalah Web App /exec dan deployment aktif.',
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Format respon Google Sheet tidak dikenali');
      }
      if (decoded['ok'] != true) {
        final error =
            (decoded['error'] ?? 'Permintaan ditolak oleh Google Apps Script')
                .toString();
        final lowerError = error.toLowerCase();
        if (lowerError.contains('token')) {
          throw Exception(
              'Token tidak cocok. Samakan isi Token Rahasia aplikasi dengan SECRET_TOKEN di Code.gs, lalu deploy versi terbaru.');
        }
        if (lowerError.contains('aksi tidak dikenal')) {
          throw Exception(
              'Apps Script yang ter-deploy masih versi lama. Tempel kode terbaru dari aplikasi dan deploy versi baru.');
        }
        throw Exception(error);
      }
      return decoded;
    } on SocketException catch (e) {
      throw Exception('Tidak dapat terhubung ke internet (${e.message})');
    } on HandshakeException {
      throw Exception(
          'Koneksi HTTPS ke Google gagal. Periksa tanggal perangkat dan jaringan internet.');
    } on HttpException catch (e) {
      throw Exception('Koneksi ke Web App gagal: ${e.message}');
    } on TimeoutException {
      throw Exception(
          'Koneksi ke Google Sheet timeout. Periksa jaringan Anda.');
    } finally {
      client.close(force: true);
    }
  }

  static Uri validateWebhookUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      throw Exception('URL Web App Google Apps Script belum diisi');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.toLowerCase() != 'script.google.com' ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty) {
      throw Exception(
          'Masukkan URL deployment Apps Script, bukan link Google Sheet. URL harus diawali https://script.google.com/ dan berakhir /exec.');
    }
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    final isStandardDeployment = parts.length == 4 &&
        parts[0] == 'macros' &&
        parts[1] == 's' &&
        parts[2].isNotEmpty &&
        parts[3] == 'exec';
    final isWorkspaceDeployment = parts.length == 6 &&
        parts[0] == 'a' &&
        parts[1] == 'macros' &&
        parts[2].isNotEmpty &&
        parts[3] == 's' &&
        parts[4].isNotEmpty &&
        parts[5] == 'exec';
    if (!isStandardDeployment && !isWorkspaceDeployment) {
      throw Exception(
          'URL harus memakai deployment Web App aktif yang berakhir /exec. URL /dev hanya untuk pengujian dari akun editor.');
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

// Cek endpoint ini di browser. Respons JSON menandakan URL deployment hidup.
function doGet() {
  return jsonOut({ ok: true, service: 'POS Google Sheets' });
}

function doPost(e) {
  let lock = null;
  let lockHeld = false;
  try {
    const payload = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    if (SECRET_TOKEN && payload.token !== SECRET_TOKEN) {
      return jsonOut({ ok: false, error: 'Token rahasia tidak valid' });
    }

    lock = LockService.getScriptLock();
    lock.waitLock(10000);
    lockHeld = true;

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheetsCfg = payload.sheets || {};
    const productsName = payload.sheetName || sheetsCfg.products || 'Products';
    const txName = sheetsCfg.transactions || 'Transactions';
    const itemsName = sheetsCfg.items || 'TransactionItems';

    switch (payload.action) {
      case 'ping':
        ensureSheet(ss, productsName, ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at', 'cost_price']);
        ensureSheet(ss, txName, ['id', 'date', 'total', 'amount_paid', 'change_due', 'items_summary', 'sales_channel', 'commission_rate', 'platform_fee', 'net_total', 'cost_total']);
        ensureSheet(ss, itemsName, ['transaction_id', 'date', 'product_id', 'product_name', 'price', 'qty', 'subtotal', 'cost_price']);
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
  } finally {
    if (lockHeld) lock.releaseLock();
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
  } else {
    const existingColumnCount = sheet.getLastColumn();
    const actualHeaders = sheet
      .getRange(1, 1, 1, Math.max(existingColumnCount, headers.length))
      .getValues()[0]
      .map(value => String(value).trim());
    for (let i = 0; i < headers.length; i++) {
      if (actualHeaders[i] !== headers[i]) {
        if (i >= existingColumnCount && !actualHeaders[i]) {
          sheet.getRange(1, i + 1).setValue(headers[i]).setFontWeight('bold');
          continue;
        }
        throw new Error(`Header tidak sesuai pada sheet "${name}". Kolom ${i + 1} harus "${headers[i]}"`);
      }
    }
  }
  return sheet;
}

function upsertProducts(ss, sheetName, products) {
  const headers = ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at', 'cost_price'];
  const sheet = ensureSheet(ss, sheetName, headers);
  const idIndex = buildIdIndex(sheet);
  for (const p of products) {
    if (!p || !p.id) continue;
    const row = [p.id, p.name || '', p.sku || '', p.category || '', Number(p.price || 0), Number(p.stock || 0), p.updated_at || new Date().toISOString(), p.cost_price == null ? '' : Number(p.cost_price)];
    const existingRow = idIndex[p.id];
    if (existingRow) {
      if (p.cost_price == null) {
        row[7] = sheet.getRange(existingRow, 8).getValue();
      }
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
  const txSheet = ensureSheet(ss, txName, ['id', 'date', 'total', 'amount_paid', 'change_due', 'items_summary', 'sales_channel', 'commission_rate', 'platform_fee', 'net_total', 'cost_total']);
  const itemSheet = ensureSheet(ss, itemsName, ['transaction_id', 'date', 'product_id', 'product_name', 'price', 'qty', 'subtotal', 'cost_price']);
  const txIndex = buildIdIndex(txSheet);
  const itemIndex = buildTransactionItemIndex(itemSheet);

  for (const tx of transactions) {
    if (!tx || !tx.id) continue;
    const items = tx.items || [];
    const summary = items.map(i => `${i.product_name} x${i.qty}`).join(', ');
    const txRow = [tx.id, tx.date || '', Number(tx.total || 0), Number(tx.amount_paid || 0), Number(tx.change_due || 0), summary, tx.sales_channel || 'store', Number(tx.commission_rate || 0), Number(tx.platform_fee || 0), Number(tx.net_total || 0), tx.cost_total == null ? '' : Number(tx.cost_total)];
    const existingRow = txIndex[tx.id];
    if (existingRow) {
      txSheet.getRange(existingRow, 1, 1, txRow.length).setValues([txRow]);
    } else {
      txSheet.appendRow(txRow);
      txIndex[tx.id] = txSheet.getLastRow();
    }
    const transactionId = String(tx.id);
    const transactionItems = itemIndex[transactionId] || (itemIndex[transactionId] = Object.create(null));
    for (const it of items) {
      const productId = String(it.product_id || '');
      if (!productId) throw new Error(`Detail transaksi ${transactionId} tidak memiliki ID produk`);
      const itemRow = [
        transactionId,
        tx.date || '',
        productId,
        it.product_name || '',
        Number(it.price || 0),
        Number(it.qty || 0),
        Number(it.subtotal || 0),
        it.cost_price == null ? '' : Number(it.cost_price),
      ];
      const existingItemRow = transactionItems[productId];
      if (existingItemRow) {
        itemSheet.getRange(existingItemRow, 1, 1, itemRow.length).setValues([itemRow]);
      } else {
        itemSheet.appendRow(itemRow);
        transactionItems[productId] = itemSheet.getLastRow();
      }
    }
  }
}

function buildTransactionItemIndex(sheet) {
  const index = Object.create(null);
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return index;
  const rows = sheet.getRange(2, 1, lastRow - 1, 3).getValues();
  for (let i = 0; i < rows.length; i++) {
    const transactionId = String(rows[i][0] || '').trim();
    const productId = String(rows[i][2] || '').trim();
    if (!transactionId || !productId) continue;
    const transactionItems = index[transactionId] || (index[transactionId] = Object.create(null));
    transactionItems[productId] = i + 2;
  }
  return index;
}

function readProducts(ss, sheetName) {
  const sheet = ensureSheet(ss, sheetName, ['id', 'name', 'sku', 'category', 'price', 'stock', 'updated_at', 'cost_price']);
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return [];
  const values = sheet.getRange(2, 1, lastRow - 1, 8).getValues();
  return values.map(r => ({
    id: String(r[0] || ''),
    name: String(r[1] || ''),
    sku: String(r[2] || ''),
    category: String(r[3] || ''),
    price: Number(r[4] || 0),
    stock: Number(r[5] || 0),
    cost_price: r[7] === '' || r[7] == null ? null : Number(r[7]),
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
