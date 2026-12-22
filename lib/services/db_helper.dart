import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/google_sheets_settings.dart';
import '../models/bank_account.dart';
import '../models/discount_promo.dart';
import '../models/product.dart';
import '../models/scheduled_order.dart';
import '../models/transaction.dart';

class DBHelper {
  static const databaseVersion = 12;
  static const defaultLowStockThreshold = 5;
  static const maxLowStockThreshold = 9999;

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
      version: databaseVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            sku TEXT NOT NULL,
            category TEXT NOT NULL,
            cost_price REAL,
            price REAL NOT NULL,
            stock INTEGER NOT NULL,
            images TEXT NOT NULL DEFAULT '[]'
          )
        ''');
        await db.execute('''
          CREATE TABLE categories (
            name TEXT PRIMARY KEY COLLATE NOCASE
          )
        ''');

        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            date TEXT NOT NULL,
            total REAL NOT NULL,
            amount_paid REAL NOT NULL DEFAULT 0,
            change_due REAL NOT NULL DEFAULT 0,
            sales_channel TEXT NOT NULL DEFAULT 'store',
            commission_rate REAL NOT NULL DEFAULT 0,
            platform_fee REAL NOT NULL DEFAULT 0,
            discount_amount REAL NOT NULL DEFAULT 0,
            promo_id TEXT,
            promo_name TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE transaction_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            transaction_id TEXT NOT NULL,
            product_id TEXT NOT NULL,
            product_name TEXT NOT NULL,
            price REAL NOT NULL,
            cost_price REAL,
            qty INTEGER NOT NULL,
            discount_amount REAL NOT NULL DEFAULT 0,
            promo_id TEXT,
            promo_name TEXT,
            FOREIGN KEY (transaction_id) REFERENCES transactions (id)
          )
        ''');
        await db.execute(
            'CREATE UNIQUE INDEX idx_products_sku ON products(LOWER(sku))');
        await db.execute('''CREATE TABLE users (
          id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE,
          password_salt TEXT NOT NULL, password_hash TEXT NOT NULL,
          role TEXT NOT NULL CHECK(role IN ('admin', 'cashier'))
        )''');
        await db.execute(
            'CREATE UNIQUE INDEX idx_users_username ON users(LOWER(username))');
        await db.execute(
            'CREATE TABLE app_settings (setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
        await db.execute('''
          CREATE TABLE scheduled_orders (
            id TEXT PRIMARY KEY,
            customer_name TEXT NOT NULL,
            shipping_cost REAL NOT NULL DEFAULT 0,
            shipping_address TEXT NOT NULL DEFAULT '',
            bank_account_id TEXT,
            bank_name TEXT NOT NULL DEFAULT '',
            account_holder TEXT NOT NULL DEFAULT '',
            account_number TEXT NOT NULL DEFAULT '',
            due_at TEXT NOT NULL,
            created_at TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            notes TEXT NOT NULL DEFAULT '',
            total REAL NOT NULL,
            sales_channel TEXT NOT NULL DEFAULT 'store',
            commission_rate REAL NOT NULL DEFAULT 0,
            discount_amount REAL NOT NULL DEFAULT 0,
            transaction_discount REAL NOT NULL DEFAULT 0,
            promo_id TEXT,
            promo_name TEXT,
            reminder_sent INTEGER NOT NULL DEFAULT 0,
            items_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE bank_accounts (
            id TEXT PRIMARY KEY,
            bank_name TEXT NOT NULL,
            account_holder TEXT NOT NULL,
            account_number TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE discount_promos (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            scope TEXT NOT NULL CHECK(scope IN ('item', 'transaction')),
            type TEXT NOT NULL CHECK(type IN ('percentage', 'nominal')),
            value REAL NOT NULL,
            starts_at TEXT NOT NULL,
            ends_at TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN amount_paid REAL NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN change_due REAL NOT NULL DEFAULT 0');
          await db.execute(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_products_sku ON products(LOWER(sku))');
        }
        if (oldVersion < 3) {
          await db.execute(
              "ALTER TABLE products ADD COLUMN images TEXT NOT NULL DEFAULT '[]'");
        }
        if (oldVersion < 4) {
          await db.execute('''CREATE TABLE users (
            id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE,
            password_salt TEXT NOT NULL, password_hash TEXT NOT NULL,
            role TEXT NOT NULL CHECK(role IN ('admin', 'cashier'))
          )''');
          await db.execute(
              'CREATE UNIQUE INDEX idx_users_username ON users(LOWER(username))');
        }
        if (oldVersion < 5) {
          await db.execute(
              'CREATE TABLE app_settings (setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
        }
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE products ADD COLUMN cost_price REAL');
          await db.execute(
              "ALTER TABLE transactions ADD COLUMN sales_channel TEXT NOT NULL DEFAULT 'store'");
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN commission_rate REAL NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN platform_fee REAL NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE transaction_items ADD COLUMN cost_price REAL');
        }
        if (oldVersion < 7) {
          await db.execute('DROP INDEX IF EXISTS idx_products_sku');
          await db.execute('ALTER TABLE products RENAME TO products_v6');
          await db.execute('''
            CREATE TABLE products (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              sku TEXT NOT NULL,
              category TEXT NOT NULL,
              cost_price REAL,
              price REAL NOT NULL,
              stock INTEGER NOT NULL,
              images TEXT NOT NULL DEFAULT '[]'
            )
          ''');
          await db.execute('''
            INSERT INTO products
              (id, name, sku, category, cost_price, price, stock, images)
            SELECT id, name, sku, category,
              CASE WHEN $oldVersion >= 6 AND cost_price = 0 THEN NULL ELSE cost_price END,
              price, stock, images
            FROM products_v6
          ''');
          await db.execute('DROP TABLE products_v6');
          await db.execute(
              'CREATE UNIQUE INDEX idx_products_sku ON products(LOWER(sku))');

          await db.execute(
              'ALTER TABLE transaction_items RENAME TO transaction_items_v6');
          await db.execute('''
            CREATE TABLE transaction_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              transaction_id TEXT NOT NULL,
              product_id TEXT NOT NULL,
              product_name TEXT NOT NULL,
              price REAL NOT NULL,
              cost_price REAL,
              qty INTEGER NOT NULL,
              FOREIGN KEY (transaction_id) REFERENCES transactions (id)
            )
          ''');
          await db.execute('''
            INSERT INTO transaction_items
              (id, transaction_id, product_id, product_name, price, cost_price, qty)
            SELECT id, transaction_id, product_id, product_name, price,
              CASE WHEN $oldVersion >= 6 AND cost_price = 0 THEN NULL ELSE cost_price END,
              qty
            FROM transaction_items_v6
          ''');
          await db.execute('DROP TABLE transaction_items_v6');
        }
        if (oldVersion < 8) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS scheduled_orders (
              id TEXT PRIMARY KEY,
              customer_name TEXT NOT NULL,
              due_at TEXT NOT NULL,
              created_at TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'pending',
              notes TEXT NOT NULL DEFAULT '',
              total REAL NOT NULL,
              sales_channel TEXT NOT NULL DEFAULT 'store',
              commission_rate REAL NOT NULL DEFAULT 0,
              reminder_sent INTEGER NOT NULL DEFAULT 0,
              items_json TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 9) {
          await db.execute(
              "ALTER TABLE scheduled_orders ADD COLUMN shipping_cost REAL NOT NULL DEFAULT 0");
          await db.execute(
              "ALTER TABLE scheduled_orders ADD COLUMN shipping_address TEXT NOT NULL DEFAULT ''");
          await db.execute(
              'ALTER TABLE scheduled_orders ADD COLUMN bank_account_id TEXT');
          await db.execute(
              "ALTER TABLE scheduled_orders ADD COLUMN bank_name TEXT NOT NULL DEFAULT ''");
          await db.execute(
              "ALTER TABLE scheduled_orders ADD COLUMN account_holder TEXT NOT NULL DEFAULT ''");
          await db.execute(
              "ALTER TABLE scheduled_orders ADD COLUMN account_number TEXT NOT NULL DEFAULT ''");
          await db.execute('''
            CREATE TABLE bank_accounts (
              id TEXT PRIMARY KEY,
              bank_name TEXT NOT NULL,
              account_holder TEXT NOT NULL,
              account_number TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 10) {
          await db.execute('''
            CREATE TABLE categories (
              name TEXT PRIMARY KEY COLLATE NOCASE
            )
          ''');
          await db.execute('''
            INSERT OR IGNORE INTO categories (name)
            SELECT DISTINCT TRIM(category)
            FROM products
            WHERE TRIM(category) <> ''
          ''');
        }
        if (oldVersion < 11) {
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN discount_amount REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE transactions ADD COLUMN promo_id TEXT');
          await db
              .execute('ALTER TABLE transactions ADD COLUMN promo_name TEXT');
          await db.execute(
              'ALTER TABLE transaction_items ADD COLUMN discount_amount REAL NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE transaction_items ADD COLUMN promo_id TEXT');
          await db.execute(
              'ALTER TABLE transaction_items ADD COLUMN promo_name TEXT');
          await db.execute('''
            CREATE TABLE discount_promos (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              scope TEXT NOT NULL CHECK(scope IN ('item', 'transaction')),
              type TEXT NOT NULL CHECK(type IN ('percentage', 'nominal')),
              value REAL NOT NULL,
              starts_at TEXT NOT NULL,
              ends_at TEXT NOT NULL,
              is_active INTEGER NOT NULL DEFAULT 1
            )
          ''');
        }
        if (oldVersion < 12) {
          await db.execute(
              'ALTER TABLE scheduled_orders ADD COLUMN discount_amount REAL NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE scheduled_orders ADD COLUMN transaction_discount REAL NOT NULL DEFAULT 0');
          await db
              .execute('ALTER TABLE scheduled_orders ADD COLUMN promo_id TEXT');
          await db.execute(
              'ALTER TABLE scheduled_orders ADD COLUMN promo_name TEXT');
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

  Future<List<String>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows.map((row) => row['name']! as String).toList();
  }

  Future<void> addCategory(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Kategori tidak boleh kosong');
    }
    final db = await database;
    await db.insert(
      'categories',
      {'name': normalizedName},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<String> getNextProductSku() async {
    final db = await database;
    final number = await _nextProductSkuNumber(db);
    return 'P${number.toString().padLeft(5, '0')}';
  }

  Future<String> insertProductWithGeneratedSku(Product product) async {
    final db = await database;
    return db.transaction((txn) async {
      final number = await _nextProductSkuNumber(txn);
      final sku = 'P${number.toString().padLeft(5, '0')}';
      product.sku = sku;
      await _insertCategory(txn, product.category);
      await txn.insert(
        'products',
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      await txn.insert(
        'app_settings',
        {
          'setting_key': 'next_product_sku_number',
          'setting_value': '${number + 1}',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return sku;
    });
  }

  Future<int> _nextProductSkuNumber(DatabaseExecutor executor) async {
    final settings = await executor.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['next_product_sku_number'],
      limit: 1,
    );
    final savedNumber = settings.isEmpty
        ? 1
        : int.tryParse(settings.first['setting_value']! as String) ?? 1;
    final rows = await executor.query('products', columns: ['sku']);
    var highestExistingNumber = 0;
    final skuPattern = RegExp(r'^P(\d{1,5})$', caseSensitive: false);
    for (final row in rows) {
      final match = skuPattern.firstMatch(row['sku']! as String);
      final number = int.tryParse(match?.group(1) ?? '');
      if (number != null && number > highestExistingNumber) {
        highestExistingNumber = number;
      }
    }

    final nextNumber = savedNumber > highestExistingNumber
        ? savedNumber
        : highestExistingNumber + 1;
    if (nextNumber > 99999) {
      throw StateError('Batas SKU P99999 sudah tercapai');
    }
    return nextNumber < 1 ? 1 : nextNumber;
  }

  Future<void> _insertCategory(DatabaseExecutor executor, String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) return;
    await executor.insert(
      'categories',
      {'name': normalizedName},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> insertProduct(Product product) async {
    final db = await database;
    await db.transaction((txn) async {
      await _insertCategory(txn, product.category);
      await txn.insert(
        'products',
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  Future<bool> skuExists(String sku, {String? excludingId}) async {
    final db = await database;
    final rows = await db.query('products',
        columns: ['id'],
        where:
            'LOWER(sku) = LOWER(?)${excludingId == null ? '' : ' AND id != ?'}',
        whereArgs:
            excludingId == null ? [sku.trim()] : [sku.trim(), excludingId],
        limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> updateProduct(Product product) async {
    final db = await database;
    await db.transaction((txn) async {
      await _insertCategory(txn, product.category);
      await txn.update(
        'products',
        product.toMap(),
        where: 'id = ?',
        whereArgs: [product.id],
      );
    });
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
    if (!transaction.commissionRate.isFinite ||
        transaction.commissionRate < 0 ||
        transaction.commissionRate >= 100 ||
        (!transaction.salesChannel.isPlatform &&
            transaction.commissionRate != 0)) {
      throw StateError('Persentase komisi platform tidak valid');
    }

    final db = await database;
    await db.transaction((txn) async {
      DiscountPromo? transactionPromo;
      if (transaction.promoId != null) {
        transactionPromo = await _getApplicablePromo(
            txn, transaction.promoId!, DiscountPromoScope.transaction);
      }
      await txn.insert('transactions', transaction.toMap());
      var itemsDiscount = 0.0;
      for (final item in transaction.items) {
        final rows = await txn.query('products',
            where: 'id = ?', whereArgs: [item.productId], limit: 1);
        if (rows.isEmpty) {
          throw Exception('Produk ${item.productName} tidak lagi tersedia');
        }
        final current = Product.fromMap(rows.first);
        if (current.stock < item.qty) {
          throw Exception(
              'Stok ${current.name} tidak cukup (tersedia ${current.stock})');
        }
        if (current.costPrice != null &&
            (!current.costPrice!.isFinite || current.costPrice! < 0)) {
          throw StateError('HPP produk ${current.name} tidak valid');
        }
        item.price = transaction.salesChannel.isPlatform
            ? platformAdjustedUnitPrice(
                current.price,
                transaction.commissionRate,
              )
            : current.price;
        if (item.promoId != null) {
          final promo = await _getApplicablePromo(
              txn, item.promoId!, DiscountPromoScope.item);
          item.promoName = promo.name;
          item.discountAmount = promo.discountFor(item.price) * item.qty;
        } else {
          item.promoName = null;
          item.discountAmount = 0;
        }
        if (item.discountAmount < 0 ||
            item.discountAmount > item.price * item.qty) {
          throw StateError('Diskon item ${item.productName} tidak valid');
        }
        itemsDiscount += item.discountAmount;
        item.costPrice = current.costPrice;
        item.productName = current.name;
        await txn.insert('transaction_items', item.toMap(transaction.id));
        final changed = await txn.rawUpdate(
            'UPDATE products SET stock = stock - ? WHERE id = ? AND stock >= ?',
            [item.qty, item.productId, item.qty]);
        if (changed != 1) {
          throw Exception(
              'Stok ${current.name} berubah. Muat ulang keranjang.');
        }
      }
      final itemSubtotal =
          transaction.items.fold<double>(0, (sum, item) => sum + item.subtotal);
      final transactionDiscount =
          transactionPromo?.discountFor(itemSubtotal) ?? 0;
      transaction.promoName = transactionPromo?.name;
      transaction.discountAmount = itemsDiscount + transactionDiscount;
      final total = itemSubtotal - transactionDiscount;
      if (!total.isFinite) throw StateError('Total transaksi tidak valid');
      if (transaction.amountPaid < total) {
        throw StateError('Pembayaran kurang dari total transaksi');
      }
      if (transaction.salesChannel.isPlatform &&
          (transaction.amountPaid - total).abs() > 0.01) {
        throw StateError(
          'Harga keranjang berubah. Periksa kembali total penjualan platform.',
        );
      }
      transaction.total = total;
      transaction.platformFee = transaction.salesChannel.isPlatform
          ? (total * transaction.commissionRate / 100).roundToDouble()
          : 0;
      transaction.changeDue = transaction.salesChannel.isPlatform
          ? 0
          : transaction.amountPaid - total;
      await txn.update('transactions', transaction.toMap(),
          where: 'id = ?', whereArgs: [transaction.id]);
    });
  }

  Future<DiscountPromo> _getApplicablePromo(
    DatabaseExecutor executor,
    String id,
    DiscountPromoScope scope,
  ) async {
    final rows = await executor.query(
      'discount_promos',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Promo yang dipilih tidak ditemukan');
    final promo = DiscountPromo.fromMap(Map<String, Object?>.from(rows.first));
    if (promo.scope != scope || !promo.isAvailableAt(DateTime.now())) {
      throw StateError('Promo ${promo.name} sudah tidak berlaku');
    }
    return promo;
  }

  Future<List<DiscountPromo>> getDiscountPromos(
      {bool activeOnly = false}) async {
    final db = await database;
    final rows = await db.query(
      'discount_promos',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'starts_at DESC, name COLLATE NOCASE ASC',
    );
    return rows
        .map((row) => DiscountPromo.fromMap(Map<String, Object?>.from(row)))
        .toList();
  }

  Future<void> saveDiscountPromo(DiscountPromo promo) async {
    final name = promo.name.trim();
    if (name.isEmpty ||
        !promo.value.isFinite ||
        promo.value <= 0 ||
        (promo.type == DiscountPromoType.percentage && promo.value > 100) ||
        !promo.endsAt.isAfter(promo.startsAt)) {
      throw ArgumentError('Data promo tidak valid');
    }
    final db = await database;
    await db.insert(
      'discount_promos',
      {...promo.toMap(), 'name': name},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDiscountPromo(String id) async {
    final db = await database;
    await db.delete('discount_promos', where: 'id = ?', whereArgs: [id]);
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

  Future<void> updateTransactionDate(String id, DateTime date) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: ['date'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Transaksi tidak ditemukan');

      final dateValue = rows.first['date'] as String?;
      final transactionDate =
          dateValue == null ? null : DateTime.tryParse(dateValue);
      final now = DateTime.now();
      if (transactionDate == null ||
          !SaleTransaction.isWithinModificationWindow(transactionDate, now)) {
        throw StateError(
          'Transaksi hanya dapat diedit maksimal 1 minggu dari tanggal transaksi',
        );
      }
      if (date.isAfter(now)) {
        throw ArgumentError('Tanggal transaksi tidak boleh di masa depan');
      }

      final changed = await txn.update(
        'transactions',
        {'date': date.toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (changed != 1) throw StateError('Tanggal transaksi gagal diperbarui');
    });
  }

  Future<void> deleteTransaction(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: ['date'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Transaksi tidak ditemukan');

      final dateValue = rows.first['date'] as String?;
      final transactionDate =
          dateValue == null ? null : DateTime.tryParse(dateValue);
      if (transactionDate == null ||
          !SaleTransaction.isWithinModificationWindow(
            transactionDate,
            DateTime.now(),
          )) {
        throw StateError(
          'Transaksi hanya dapat dihapus maksimal 1 minggu dari tanggal transaksi',
        );
      }

      final items = await txn.query(
        'transaction_items',
        columns: ['product_id', 'qty'],
        where: 'transaction_id = ?',
        whereArgs: [id],
      );
      final restoredStock = <String, int>{};
      for (final item in items) {
        final productId = item['product_id'] as String;
        restoredStock.update(
          productId,
          (quantity) => quantity + (item['qty'] as int),
          ifAbsent: () => item['qty'] as int,
        );
      }
      for (final entry in restoredStock.entries) {
        await txn.rawUpdate(
          'UPDATE products SET stock = stock + ? WHERE id = ?',
          [entry.value, entry.key],
        );
      }

      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [id],
      );
      final deleted = await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (deleted != 1) throw StateError('Transaksi gagal dihapus');
    });
  }

  // ---------------- SCHEDULED ORDERS ----------------

  Future<void> insertScheduledOrder(ScheduledOrder order) async {
    final db = await database;
    await db.insert(
      'scheduled_orders',
      order.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<BankAccount>> getBankAccounts() async {
    final db = await database;
    final maps = await db.query(
      'bank_accounts',
      orderBy:
          'bank_name COLLATE NOCASE ASC, account_holder COLLATE NOCASE ASC',
    );
    return maps.map(BankAccount.fromMap).toList();
  }

  Future<void> saveBankAccount(BankAccount account) async {
    final db = await database;
    await db.insert(
      'bank_accounts',
      account.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBankAccount(String id) async {
    final db = await database;
    await db.delete('bank_accounts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ScheduledOrder>> getScheduledOrders() async {
    final db = await database;
    final maps = await db.query('scheduled_orders', orderBy: 'due_at ASC');
    return maps.map(ScheduledOrder.fromMap).toList();
  }

  Future<List<ScheduledOrder>> getDueReminders() async {
    final now = DateTime.now();
    final orders = await getScheduledOrders();
    return orders.where((order) {
      if (order.status != 'pending' || order.reminderSent) return false;
      final reminderAt = order.dueAt.subtract(const Duration(hours: 6));
      return !now.isBefore(reminderAt) && now.isBefore(order.dueAt);
    }).toList();
  }

  Future<void> markScheduledOrderReminderSent(String id) async {
    final db = await database;
    await db.update(
      'scheduled_orders',
      {'reminder_sent': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateScheduledOrderStatus(String id, String status) async {
    if (!{'pending', 'completed', 'cancelled'}.contains(status)) {
      throw ArgumentError.value(status, 'status');
    }
    final db = await database;
    await db.update(
      'scheduled_orders',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<SaleTransaction> completeScheduledOrder(String id) async {
    final db = await database;
    return db.transaction((txn) async {
      final orderRows = await txn.query(
        'scheduled_orders',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (orderRows.isEmpty) {
        throw StateError('Pesanan terjadwal tidak ditemukan');
      }

      final order = ScheduledOrder.fromMap(orderRows.first);
      final transactionId = 'scheduled-${order.id}';
      if (order.status == 'completed') {
        final transactionRows = await txn.query(
          'transactions',
          where: 'id = ?',
          whereArgs: [transactionId],
          limit: 1,
        );
        if (transactionRows.isEmpty) {
          throw StateError('Pesanan sudah selesai tanpa transaksi penjualan');
        }
        final itemRows = await txn.query(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
        );
        return SaleTransaction.fromMap(
          transactionRows.first,
          itemRows.map(TransactionItem.fromMap).toList(),
        );
      }
      if (order.status != 'pending') {
        throw StateError('Pesanan yang dibatalkan tidak dapat diselesaikan');
      }

      final salesChannel = SalesChannel.fromValue(order.salesChannel);
      if (!order.commissionRate.isFinite ||
          order.commissionRate < 0 ||
          order.commissionRate >= 100 ||
          (!salesChannel.isPlatform && order.commissionRate != 0)) {
        throw StateError('Persentase komisi platform tidak valid');
      }
      if (!order.total.isFinite ||
          order.total < 0 ||
          !order.shippingCost.isFinite ||
          order.shippingCost < 0 ||
          !order.grandTotal.isFinite) {
        throw StateError('Total pesanan tidak valid');
      }
      if (order.items.isEmpty) {
        throw StateError('Pesanan tidak memiliki produk');
      }

      final transactionItems = <TransactionItem>[];
      for (final orderItem in order.items) {
        if (!orderItem.price.isFinite ||
            orderItem.price < 0 ||
            orderItem.qty <= 0) {
          throw StateError('Rincian produk dalam pesanan tidak valid');
        }
        final productRows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [orderItem.productId],
          limit: 1,
        );
        if (productRows.isEmpty) {
          throw StateError(
            'Produk ${orderItem.productName} tidak lagi tersedia',
          );
        }
        final product = Product.fromMap(productRows.first);
        if (product.stock < orderItem.qty) {
          throw StateError(
            'Stok ${product.name} tidak cukup (tersedia ${product.stock})',
          );
        }
        if (product.costPrice != null &&
            (!product.costPrice!.isFinite || product.costPrice! < 0)) {
          throw StateError('HPP produk ${product.name} tidak valid');
        }
        transactionItems.add(
          TransactionItem(
            productId: orderItem.productId,
            productName: product.name,
            price: orderItem.price,
            costPrice: product.costPrice,
            qty: orderItem.qty,
            discountAmount: orderItem.discountAmount,
            promoId: orderItem.promoId,
            promoName: orderItem.promoName,
          ),
        );
      }

      final itemSubtotal = transactionItems.fold<double>(
        0,
        (sum, item) => sum + item.subtotal,
      );
      if (!order.transactionDiscount.isFinite ||
          order.transactionDiscount < 0 ||
          order.transactionDiscount > itemSubtotal) {
        throw StateError('Diskon pesanan tidak valid');
      }
      final total = itemSubtotal - order.transactionDiscount;
      if (!total.isFinite || (total - order.total).abs() > 0.01) {
        throw StateError('Total rincian pesanan tidak sesuai');
      }

      final transaction = SaleTransaction(
        id: transactionId,
        date: DateTime.now(),
        total: order.total,
        amountPaid: order.grandTotal,
        salesChannel: salesChannel,
        commissionRate: order.commissionRate,
        discountAmount: order.discountAmount,
        promoId: order.promoId,
        promoName: order.promoName,
        platformFee: salesChannel.isPlatform
            ? (order.total * order.commissionRate / 100).roundToDouble()
            : 0,
        items: transactionItems,
      );
      await txn.insert('transactions', transaction.toMap());
      for (final item in transactionItems) {
        await txn.insert('transaction_items', item.toMap(transactionId));
        final changed = await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? WHERE id = ? AND stock >= ?',
          [item.qty, item.productId, item.qty],
        );
        if (changed != 1) {
          throw StateError('Stok ${item.productName} berubah. Coba lagi.');
        }
      }
      final changed = await txn.update(
        'scheduled_orders',
        {'status': 'completed'},
        where: 'id = ? AND status = ?',
        whereArgs: [order.id, 'pending'],
      );
      if (changed != 1) {
        throw StateError('Status pesanan berubah. Muat ulang daftar pesanan.');
      }
      return transaction;
    });
  }

  Future<void> deleteScheduledOrder(String id) async {
    final db = await database;
    await db.delete('scheduled_orders', where: 'id = ?', whereArgs: [id]);
  }

  Future<double> getMonthlySalesTarget() async {
    final db = await database;
    final rows = await db.query('app_settings',
        columns: ['setting_value'],
        where: 'setting_key = ?',
        whereArgs: ['monthly_sales_target'],
        limit: 1);
    return rows.isEmpty
        ? 10000000
        : double.tryParse(rows.first['setting_value']! as String) ?? 10000000;
  }

  Future<void> setMonthlySalesTarget(double target) async {
    final db = await database;
    await db.insert(
        'app_settings',
        {
          'setting_key': 'monthly_sales_target',
          'setting_value': target.toStringAsFixed(0)
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getAppSetting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings',
        columns: ['setting_value'],
        where: 'setting_key = ?',
        whereArgs: [key],
        limit: 1);
    return rows.isEmpty ? null : rows.first['setting_value'] as String?;
  }

  Future<void> setAppSetting(String key, String value) async {
    final db = await database;
    await db.insert(
        'app_settings', {'setting_key': key, 'setting_value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteAppSetting(String key) async {
    final db = await database;
    await db.delete(
      'app_settings',
      where: 'setting_key = ?',
      whereArgs: [key],
    );
  }

  Future<int> getLowStockThreshold() async {
    final stored = await getAppSetting('low_stock_threshold');
    if (stored == null) return defaultLowStockThreshold;

    final threshold = int.tryParse(stored);
    if (threshold == null ||
        threshold < 0 ||
        threshold > maxLowStockThreshold) {
      throw const FormatException(
        'Pengaturan batas stok menipis tidak valid.',
      );
    }
    return threshold;
  }

  Future<void> setLowStockThreshold(int threshold) async {
    if (threshold < 0 || threshold > maxLowStockThreshold) {
      throw ArgumentError.value(
        threshold,
        'threshold',
        'Batas stok harus antara 0 dan $maxLowStockThreshold.',
      );
    }
    await setAppSetting('low_stock_threshold', '$threshold');
  }

  Future<Map<String, List<Map<String, Object?>>>> exportBackupData() async {
    final db = await database;
    return db.transaction((txn) async {
      return {
        'products': await txn.query('products'),
        'categories': await txn.query('categories'),
        'transactions': await txn.query('transactions'),
        'transaction_items': await txn.query('transaction_items'),
        'users': await txn.query('users'),
        'app_settings': await txn.query('app_settings'),
        'scheduled_orders': await txn.query('scheduled_orders'),
        'bank_accounts': await txn.query('bank_accounts'),
        'discount_promos': await txn.query('discount_promos'),
      };
    });
  }

  Future<void> restoreBackupData(
    Map<String, List<Map<String, Object?>>> data,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transaction_items');
      await txn.delete('transactions');
      await txn.delete('products');
      await txn.delete('categories');
      await txn.delete('users');
      await txn.delete('app_settings');
      await txn.delete('scheduled_orders');
      await txn.delete('bank_accounts');
      await txn.delete('discount_promos');

      final batch = txn.batch();
      for (final table in const [
        'categories',
        'products',
        'transactions',
        'transaction_items',
        'users',
        'app_settings',
        'scheduled_orders',
        'bank_accounts',
        'discount_promos',
      ]) {
        for (final row in data[table]!) {
          batch.insert(table, row);
        }
      }
      await batch.commit(noResult: true);
    });
  }

  static const _platformChannels = [
    SalesChannel.gojek,
    SalesChannel.shopee,
    SalesChannel.grab,
  ];

  Future<Map<SalesChannel, double>> getPlatformCommissionRates() async {
    final db = await database;
    final keys = _platformChannels
        .map((channel) => 'platform_commission_${channel.name}')
        .toList();
    final placeholders = List.filled(keys.length, '?').join(', ');
    final rows = await db.query(
      'app_settings',
      columns: ['setting_key', 'setting_value'],
      where: 'setting_key IN ($placeholders)',
      whereArgs: keys,
    );
    final stored = {
      for (final row in rows)
        row['setting_key']! as String: row['setting_value']! as String,
    };
    return {
      for (final channel in _platformChannels)
        channel: _parseCommissionRate(
          stored['platform_commission_${channel.name}'],
          channel,
        ),
    };
  }

  Future<void> savePlatformCommissionRates(
    Map<SalesChannel, double> rates,
  ) async {
    for (final channel in _platformChannels) {
      final rate = rates[channel];
      if (rate == null || !rate.isFinite || rate < 0 || rate >= 100) {
        throw ArgumentError(
          'Komisi ${channel.label} harus minimal 0% dan kurang dari 100%',
        );
      }
    }

    final db = await database;
    await db.transaction((txn) async {
      for (final channel in _platformChannels) {
        await txn.insert(
          'app_settings',
          {
            'setting_key': 'platform_commission_${channel.name}',
            'setting_value': rates[channel]!.toString(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  double _parseCommissionRate(String? value, SalesChannel channel) {
    if (value == null) return 0;
    final rate = double.tryParse(value);
    if (rate == null || !rate.isFinite || rate < 0 || rate >= 100) {
      throw StateError(
        'Pengaturan komisi ${channel.label} tidak valid; periksa pengaturan e-commerce.',
      );
    }
    return rate;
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
      for (final r in rows)
        r['setting_key']! as String: r['setting_value']! as String,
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
      transactionsSheetName:
          nonEmptyOr('gsheet_transactions_sheet', 'Transactions'),
      itemsSheetName: nonEmptyOr('gsheet_items_sheet', 'TransactionItems'),
      autoSync: map['gsheet_auto_sync'] != 'false',
      lastSyncAt: lastSyncRaw == null || lastSyncRaw.isEmpty
          ? null
          : DateTime.tryParse(lastSyncRaw),
      lastSyncStatus: map['gsheet_last_sync_status'],
    );
  }

  Future<void> saveGoogleSheetsSettings(GoogleSheetsSettings settings) async {
    final db = await database;
    final entries = <String, String>{
      'gsheet_enabled': settings.enabled.toString(),
      'gsheet_webhook_url': settings.webhookUrl.trim(),
      'gsheet_secret_token': settings.secretToken.trim(),
      'gsheet_products_sheet': settings.productsSheetName.trim().isEmpty
          ? 'Products'
          : settings.productsSheetName.trim(),
      'gsheet_transactions_sheet': settings.transactionsSheetName.trim().isEmpty
          ? 'Transactions'
          : settings.transactionsSheetName.trim(),
      'gsheet_items_sheet': settings.itemsSheetName.trim().isEmpty
          ? 'TransactionItems'
          : settings.itemsSheetName.trim(),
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
        {
          'setting_key': 'gsheet_last_sync_at',
          'setting_value': syncAt.toIso8601String()
        },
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
    final maps = await db.query('products',
        where: 'id IN ($placeholders)', whereArgs: ids);
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<int> upsertProductsFromSheet(List<Product> products) async {
    if (products.isEmpty) return 0;
    final db = await database;
    var affected = 0;
    await db.transaction((txn) async {
      for (final incoming in products) {
        await _insertCategory(txn, incoming.category);
        final byId = await txn.query('products',
            where: 'id = ?', whereArgs: [incoming.id], limit: 1);
        if (byId.isNotEmpty) {
          final existing = Product.fromMap(byId.first);
          final updated = incoming.copyWith(
            images:
                incoming.images.isNotEmpty ? incoming.images : existing.images,
            costPrice: incoming.costPrice ?? existing.costPrice,
          );
          await txn.update('products', updated.toMap(),
              where: 'id = ?', whereArgs: [existing.id]);
          affected++;
          continue;
        }
        final bySku = await txn.query('products',
            where: 'LOWER(sku) = LOWER(?)',
            whereArgs: [incoming.sku.trim()],
            limit: 1);
        if (bySku.isNotEmpty) {
          final existing = Product.fromMap(bySku.first);
          final updated = existing.copyWith(
            name: incoming.name,
            sku: incoming.sku,
            category: incoming.category,
            costPrice: incoming.costPrice ?? existing.costPrice,
            price: incoming.price,
            stock: incoming.stock,
          );
          await txn.update('products', updated.toMap(),
              where: 'id = ?', whereArgs: [existing.id]);
          affected++;
          continue;
        }
        await txn.insert('products', incoming.toMap(),
            conflictAlgorithm: ConflictAlgorithm.abort);
        affected++;
      }
    });
    return affected;
  }
}
