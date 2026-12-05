import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/google_sheets_settings.dart';
import '../models/product.dart';
import '../models/transaction.dart';

class DBHelper {
  DBHelper._internal();
  static final DBHelper instance = DBHelper._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'pos_app.db');

    return openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            sku TEXT NOT NULL,
            category TEXT NOT NULL,
            price REAL NOT NULL,
            stock INTEGER NOT NULL,
            images TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            date TEXT NOT NULL,
            total REAL NOT NULL,
            amount_paid REAL NOT NULL DEFAULT 0,
            change_due REAL NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE transaction_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            transaction_id TEXT NOT NULL,
            product_id TEXT NOT NULL,
            product_name TEXT NOT NULL,
            price REAL NOT NULL,
            qty INTEGER NOT NULL,
            FOREIGN KEY (transaction_id) REFERENCES transactions (id)
          )
        ''');
        await db.execute('CREATE UNIQUE INDEX idx_products_sku ON products(LOWER(sku))');
        await db.execute('''CREATE TABLE users (
          id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE,
          password_salt TEXT NOT NULL, password_hash TEXT NOT NULL,
          role TEXT NOT NULL CHECK(role IN ('admin', 'cashier'))
        )''');
        await db.execute('CREATE UNIQUE INDEX idx_users_username ON users(LOWER(username))');
        await db.execute('CREATE TABLE app_settings (setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE transactions ADD COLUMN amount_paid REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE transactions ADD COLUMN change_due REAL NOT NULL DEFAULT 0');
          await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_products_sku ON products(LOWER(sku))');
        }
        if (oldVersion < 3) {
          await db.execute("ALTER TABLE products ADD COLUMN images TEXT NOT NULL DEFAULT '[]'");
        }
        if (oldVersion < 4) {
          await db.execute('''CREATE TABLE users (
            id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE,
            password_salt TEXT NOT NULL, password_hash TEXT NOT NULL,
            role TEXT NOT NULL CHECK(role IN ('admin', 'cashier'))
          )''');
          await db.execute('CREATE UNIQUE INDEX idx_users_username ON users(LOWER(username))');
        }
        if (oldVersion < 5) {
          await db.execute('CREATE TABLE app_settings (setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
        }
      },
    );
  }

  // ---------------- PRODUCT (INVENTORY) ----------------

  Future<List<Product>> getProducts() async {
    final db = await database;
    final maps = await db.query('products', orderBy: 'name ASC');
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<void> insertProduct(Product product) async {
    final db = await database;
    await db.insert(
      'products',
      product.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<bool> skuExists(String sku, {String? excludingId}) async {
    final db = await database;
    final rows = await db.query('products', columns: ['id'], where: 'LOWER(sku) = LOWER(?)${excludingId == null ? '' : ' AND id != ?'}', whereArgs: excludingId == null ? [sku.trim()] : [sku.trim(), excludingId], limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> updateProduct(Product product) async {
    final db = await database;
    await db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<void> deleteProduct(String id) async {
    final db = await database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> adjustStock(String productId, int delta) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE products SET stock = stock + ? WHERE id = ?',
      [delta, productId],
    );
  }

  // ---------------- TRANSACTIONS (PENJUALAN) ----------------

  Future<void> insertTransaction(SaleTransaction transaction) async {
    if (!transaction.amountPaid.isFinite) {
      throw StateError('Nominal pembayaran tidak valid');
    }

    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('transactions', transaction.toMap());
      for (final item in transaction.items) {
        final rows = await txn.query('products', where: 'id = ?', whereArgs: [item.productId], limit: 1);
        if (rows.isEmpty) throw Exception('Produk ${item.productName} tidak lagi tersedia');
        final current = Product.fromMap(rows.first);
        if (current.stock < item.qty) throw Exception('Stok ${current.name} tidak cukup (tersedia ${current.stock})');
        item.price = current.price;
        item.productName = current.name;
        await txn.insert('transaction_items', item.toMap(transaction.id));
        final changed = await txn.rawUpdate('UPDATE products SET stock = stock - ? WHERE id = ? AND stock >= ?', [item.qty, item.productId, item.qty]);
        if (changed != 1) throw Exception('Stok ${current.name} berubah. Muat ulang keranjang.');
      }
      final total = transaction.items.fold<double>(0, (sum, item) => sum + item.subtotal);
      if (!total.isFinite) throw StateError('Total transaksi tidak valid');
      if (transaction.amountPaid < total) {
        throw StateError('Pembayaran kurang dari total transaksi');
      }
      transaction.total = total;
      transaction.changeDue = transaction.amountPaid - total;
      await txn.update('transactions', transaction.toMap(), where: 'id = ?', whereArgs: [transaction.id]);
    });
  }

  Future<List<SaleTransaction>> getTransactions() async {
    final db = await database;
    final txMaps = await db.query('transactions', orderBy: 'date DESC');

    final List<SaleTransaction> result = [];
    for (final txMap in txMaps) {
      final itemMaps = await db.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [txMap['id']],
      );
      final items = itemMaps.map((m) => TransactionItem.fromMap(m)).toList();
      result.add(SaleTransaction.fromMap(txMap, items));
    }
    return result;
  }

  Future<double> getMonthlySalesTarget() async {
    final db = await database;
    final rows = await db.query('app_settings', columns: ['setting_value'], where: 'setting_key = ?', whereArgs: ['monthly_sales_target'], limit: 1);
    return rows.isEmpty ? 10000000 : double.tryParse(rows.first['setting_value']! as String) ?? 10000000;
  }

  Future<void> setMonthlySalesTarget(double target) async {
    final db = await database;
    await db.insert('app_settings', {'setting_key': 'monthly_sales_target', 'setting_value': target.toStringAsFixed(0)}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getAppSetting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings', columns: ['setting_value'], where: 'setting_key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['setting_value'] as String?;
  }

  Future<void> setAppSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {'setting_key': key, 'setting_value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------- GOOGLE SHEETS SETTINGS & SYNC ----------------

  static const _gsheetKeys = [
    'gsheet_enabled',
    'gsheet_webhook_url',
    'gsheet_secret_token',
    'gsheet_products_sheet',
    'gsheet_transactions_sheet',
    'gsheet_items_sheet',
    'gsheet_auto_sync',
    'gsheet_last_sync_at',
    'gsheet_last_sync_status',
  ];

  Future<GoogleSheetsSettings> getGoogleSheetsSettings() async {
    final db = await database;
    final placeholders = List.filled(_gsheetKeys.length, '?').join(', ');
    final rows = await db.query(
      'app_settings',
      where: 'setting_key IN ($placeholders)',
      whereArgs: _gsheetKeys,
    );
    final map = {
      for (final r in rows) r['setting_key']! as String: r['setting_value']! as String,
    };
    String nonEmptyOr(String key, String fallback) {
      final v = map[key]?.trim() ?? '';
      return v.isEmpty ? fallback : v;
    }

    final lastSyncRaw = map['gsheet_last_sync_at'];
    return GoogleSheetsSettings(
      enabled: map['gsheet_enabled'] == 'true',
      webhookUrl: map['gsheet_webhook_url'] ?? '',
      secretToken: map['gsheet_secret_token'] ?? '',
      productsSheetName: nonEmptyOr('gsheet_products_sheet', 'Products'),
      transactionsSheetName: nonEmptyOr('gsheet_transactions_sheet', 'Transactions'),
      itemsSheetName: nonEmptyOr('gsheet_items_sheet', 'TransactionItems'),
      autoSync: map['gsheet_auto_sync'] != 'false',
      lastSyncAt: lastSyncRaw == null || lastSyncRaw.isEmpty ? null : DateTime.tryParse(lastSyncRaw),
      lastSyncStatus: map['gsheet_last_sync_status'],
    );
  }

  Future<void> saveGoogleSheetsSettings(GoogleSheetsSettings settings) async {
    final db = await database;
    final entries = <String, String>{
      'gsheet_enabled': settings.enabled.toString(),
      'gsheet_webhook_url': settings.webhookUrl.trim(),
      'gsheet_secret_token': settings.secretToken.trim(),
      'gsheet_products_sheet': settings.productsSheetName.trim().isEmpty ? 'Products' : settings.productsSheetName.trim(),
      'gsheet_transactions_sheet': settings.transactionsSheetName.trim().isEmpty ? 'Transactions' : settings.transactionsSheetName.trim(),
      'gsheet_items_sheet': settings.itemsSheetName.trim().isEmpty ? 'TransactionItems' : settings.itemsSheetName.trim(),
      'gsheet_auto_sync': settings.autoSync.toString(),
    };
    await db.transaction((txn) async {
      for (final e in entries.entries) {
        await txn.insert(
          'app_settings',
          {'setting_key': e.key, 'setting_value': e.value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> updateGoogleSheetsSyncStatus({
    required DateTime syncAt,
    required String status,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'app_settings',
        {'setting_key': 'gsheet_last_sync_at', 'setting_value': syncAt.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'app_settings',
        {'setting_key': 'gsheet_last_sync_status', 'setting_value': status},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<Product>> getProductsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(', ');
    final maps = await db.query('products', where: 'id IN ($placeholders)', whereArgs: ids);
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<int> upsertProductsFromSheet(List<Product> products) async {
    if (products.isEmpty) return 0;
    final db = await database;
    var affected = 0;
    await db.transaction((txn) async {
      for (final incoming in products) {
        final byId = await txn.query('products', where: 'id = ?', whereArgs: [incoming.id], limit: 1);
        if (byId.isNotEmpty) {
          final existing = Product.fromMap(byId.first);
          final updated = incoming.copyWith(
            images: incoming.images.isNotEmpty ? incoming.images : existing.images,
          );
          await txn.update('products', updated.toMap(), where: 'id = ?', whereArgs: [existing.id]);
          affected++;
          continue;
        }
        final bySku = await txn.query('products', where: 'LOWER(sku) = LOWER(?)', whereArgs: [incoming.sku.trim()], limit: 1);
        if (bySku.isNotEmpty) {
          final existing = Product.fromMap(bySku.first);
          final updated = existing.copyWith(
            name: incoming.name,
            sku: incoming.sku,
            category: incoming.category,
            price: incoming.price,
            stock: incoming.stock,
          );
          await txn.update('products', updated.toMap(), where: 'id = ?', whereArgs: [existing.id]);
          affected++;
          continue;
        }
        await txn.insert('products', incoming.toMap(), conflictAlgorithm: ConflictAlgorithm.abort);
        affected++;
      }
    });
    return affected;
  }
}
