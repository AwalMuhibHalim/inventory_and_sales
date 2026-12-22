import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'db_helper.dart';

class BackupRestoreService {
  static const backupExtension = 'posbackup';
  static const automaticBackupFileName = 'pos_app_auto_backup.posbackup';
  static const automaticBackupLastSuccessSetting =
      'automatic_backup_last_success';
  static const automaticBackupStatusSetting = 'automatic_backup_status';
  static const _sharedBackupChannel =
      MethodChannel('com.example.inventory_and_sales/shared_backup_storage');
  static const _format = 'inventory_and_sales_backup';
  static const _formatVersion = 1;
  static const _maxBackupBytes = 100 * 1024 * 1024;
  static const _columns = <String, Set<String>>{
    'products': {
      'id',
      'name',
      'sku',
      'category',
      'cost_price',
      'price',
      'stock',
      'images',
    },
    'categories': {'name'},
    'transactions': {
      'id',
      'date',
      'total',
      'amount_paid',
      'change_due',
      'sales_channel',
      'commission_rate',
      'platform_fee',
      'discount_amount',
      'promo_id',
      'promo_name',
    },
    'transaction_items': {
      'id',
      'transaction_id',
      'product_id',
      'product_name',
      'price',
      'cost_price',
      'qty',
      'discount_amount',
      'promo_id',
      'promo_name',
    },
    'discount_promos': {
      'id',
      'name',
      'scope',
      'type',
      'value',
      'starts_at',
      'ends_at',
      'is_active',
    },
    'users': {
      'id',
      'username',
      'password_salt',
      'password_hash',
      'role',
    },
    'app_settings': {'setting_key', 'setting_value'},
    'scheduled_orders': {
      'id',
      'customer_name',
      'shipping_cost',
      'shipping_address',
      'bank_account_id',
      'bank_name',
      'account_holder',
      'account_number',
      'due_at',
      'created_at',
      'status',
      'notes',
      'total',
      'sales_channel',
      'commission_rate',
      'discount_amount',
      'transaction_discount',
      'promo_id',
      'promo_name',
      'reminder_sent',
      'items_json',
    },
    'bank_accounts': {
      'id',
      'bank_name',
      'account_holder',
      'account_number',
    },
  };

  Future<File> createBackupFile() async {
    final contents = await _createBackupContents();
    final tempDirectory = await getTemporaryDirectory();
    final timestamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-');
    final file = File(
      path.join(tempDirectory.path, 'pos_backup_$timestamp.$backupExtension'),
    );
    await file.writeAsString(contents, encoding: utf8, flush: true);

    if (await file.length() > _maxBackupBytes) {
      await file.delete();
      throw StateError(
        'Ukuran backup melebihi batas 100 MB. Kurangi ukuran foto produk lalu coba lagi.',
      );
    }
    return file;
  }

  Future<File> createOrReplaceAutomaticBackupFile() async {
    final contents = await _createBackupContents();
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    final file = File(path.join(directory.path, automaticBackupFileName));
    final temporaryFile = File('${file.path}.tmp');

    try {
      await temporaryFile.writeAsString(contents, encoding: utf8, flush: true);
      if (await temporaryFile.length() > _maxBackupBytes) {
        throw StateError(
          'Ukuran backup melebihi batas 100 MB. Kurangi ukuran foto produk lalu coba lagi.',
        );
      }
      if (Platform.isAndroid) {
        await _sharedBackupChannel.invokeMethod<void>('saveBackup', {
          'sourcePath': temporaryFile.path,
          'fileName': automaticBackupFileName,
        });
      }
      return await temporaryFile.rename(file.path);
    } catch (_) {
      if (await temporaryFile.exists()) await temporaryFile.delete();
      rethrow;
    }
  }

  Future<File?> getAutomaticBackupFile() async {
    if (Platform.isAndroid) {
      final cachedPath =
          await _sharedBackupChannel.invokeMethod<String?>('copyBackupToCache');
      if (cachedPath != null) return File(cachedPath);

      final directory = await getApplicationSupportDirectory();
      final legacyFile =
          File(path.join(directory.path, automaticBackupFileName));
      return await legacyFile.exists() ? legacyFile : null;
    }

    final directory = await getApplicationSupportDirectory();
    final file = File(path.join(directory.path, automaticBackupFileName));
    return await file.exists() ? file : null;
  }

  Future<void> migrateLegacyAutomaticBackupToSharedStorage() async {
    if (!Platform.isAndroid) return;
    final alreadyStored =
        await _sharedBackupChannel.invokeMethod<bool>('hasBackup') ?? false;
    if (alreadyStored) return;

    final directory = await getApplicationSupportDirectory();
    final legacyFile = File(path.join(directory.path, automaticBackupFileName));
    if (!await legacyFile.exists()) return;

    await _sharedBackupChannel.invokeMethod<void>('saveBackup', {
      'sourcePath': legacyFile.path,
      'fileName': automaticBackupFileName,
    });
  }

  Future<String> _createBackupContents() async {
    final data = await DBHelper.instance.exportBackupData();
    final payload = <String, Object?>{
      'format': _format,
      'formatVersion': _formatVersion,
      'databaseVersion': DBHelper.databaseVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };
    return jsonEncode({...payload, 'checksum': _checksum(payload)});
  }

  Future<void> restoreBackupFile(File file) async {
    if (!await file.exists()) {
      throw const FormatException('File backup tidak ditemukan.');
    }
    if (await file.length() > _maxBackupBytes) {
      throw const FormatException(
        'Ukuran file backup melebihi batas 100 MB.',
      );
    }

    final data = decodeBackupDocument(
      await file.readAsString(encoding: utf8),
    );
    await DBHelper.instance.restoreBackupData(data);
  }

  static Map<String, List<Map<String, Object?>>> decodeBackupDocument(
    String contents,
  ) {
    final decoded = jsonDecode(contents);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format file backup tidak dikenali.');
    }

    const documentKeys = {
      'format',
      'formatVersion',
      'databaseVersion',
      'createdAt',
      'data',
      'checksum',
    };
    if (decoded.keys.toSet().difference(documentKeys).isNotEmpty ||
        decoded.keys.toSet().length != documentKeys.length ||
        decoded['format'] != _format ||
        decoded['formatVersion'] != _formatVersion ||
        decoded['databaseVersion'] != DBHelper.databaseVersion ||
        decoded['createdAt'] is! String ||
        DateTime.tryParse(decoded['createdAt'] as String) == null ||
        decoded['checksum'] is! String) {
      throw const FormatException(
        'File backup bukan dari versi aplikasi yang didukung.',
      );
    }

    final payload = <String, Object?>{
      'format': decoded['format'],
      'formatVersion': decoded['formatVersion'],
      'databaseVersion': decoded['databaseVersion'],
      'createdAt': decoded['createdAt'],
      'data': decoded['data'],
    };
    if (decoded['checksum'] != _checksum(payload)) {
      throw const FormatException(
        'File backup rusak atau telah berubah. Data lokal tidak diubah.',
      );
    }

    final rawData = decoded['data'];
    if (rawData is! Map<String, dynamic> ||
        rawData.keys.toSet().difference(_columns.keys.toSet()).isNotEmpty ||
        rawData.keys.toSet().length != _columns.length) {
      throw const FormatException('Struktur data backup tidak lengkap.');
    }

    final data = <String, List<Map<String, Object?>>>{};
    for (final entry in _columns.entries) {
      final rawRows = rawData[entry.key];
      if (rawRows is! List) {
        throw FormatException('Data tabel ${entry.key} tidak valid.');
      }
      final rows = <Map<String, Object?>>[];
      for (final rawRow in rawRows) {
        if (rawRow is! Map<String, dynamic> ||
            rawRow.keys.toSet().difference(entry.value).isNotEmpty ||
            rawRow.keys.toSet().length != entry.value.length) {
          throw FormatException('Kolom tabel ${entry.key} tidak cocok.');
        }
        final row = Map<String, Object?>.from(rawRow);
        _validateRow(entry.key, row);
        rows.add(row);
      }
      data[entry.key] = rows;
    }

    final transactionIds =
        data['transactions']!.map((row) => row['id']).toSet();
    if (data['transaction_items']!
        .any((row) => !transactionIds.contains(row['transaction_id']))) {
      throw const FormatException(
        'Item transaksi tidak terhubung ke transaksi yang valid.',
      );
    }
    if (!data['users']!.any((row) => row['role'] == 'admin')) {
      throw const FormatException(
        'Backup tidak memiliki akun admin yang valid.',
      );
    }
    return data;
  }

  static void _validateRow(String table, Map<String, Object?> row) {
    bool stringValue(String key) => row[key] is String;
    bool numberValue(String key) =>
        row[key] is num && (row[key]! as num).isFinite;
    bool nullableNumberValue(String key) =>
        row[key] == null || numberValue(key);

    final valid = switch (table) {
      'products' => stringValue('id') &&
          stringValue('name') &&
          stringValue('sku') &&
          stringValue('category') &&
          stringValue('images') &&
          nullableNumberValue('cost_price') &&
          numberValue('price') &&
          row['stock'] is int,
      'categories' =>
        stringValue('name') && (row['name']! as String).trim().isNotEmpty,
      'transactions' => stringValue('id') &&
          stringValue('date') &&
          DateTime.tryParse(row['date']! as String) != null &&
          const {'store', 'gojek', 'shopee', 'grab'}
              .contains(row['sales_channel']) &&
          numberValue('total') &&
          numberValue('amount_paid') &&
          numberValue('change_due') &&
          numberValue('commission_rate') &&
          numberValue('platform_fee') &&
          numberValue('discount_amount') &&
          (row['promo_id'] == null || stringValue('promo_id')) &&
          (row['promo_name'] == null || stringValue('promo_name')),
      'transaction_items' => row['id'] is int &&
          stringValue('transaction_id') &&
          stringValue('product_id') &&
          stringValue('product_name') &&
          numberValue('price') &&
          nullableNumberValue('cost_price') &&
          row['qty'] is int &&
          numberValue('discount_amount') &&
          (row['promo_id'] == null || stringValue('promo_id')) &&
          (row['promo_name'] == null || stringValue('promo_name')),
      'discount_promos' => stringValue('id') &&
          stringValue('name') &&
          const {'item', 'transaction'}.contains(row['scope']) &&
          const {'percentage', 'nominal'}.contains(row['type']) &&
          numberValue('value') &&
          DateTime.tryParse(row['starts_at']! as String) != null &&
          DateTime.tryParse(row['ends_at']! as String) != null &&
          row['is_active'] is int,
      'users' => stringValue('id') &&
          stringValue('username') &&
          stringValue('password_salt') &&
          stringValue('password_hash') &&
          const {'admin', 'cashier'}.contains(row['role']),
      'app_settings' =>
        stringValue('setting_key') && stringValue('setting_value'),
      'scheduled_orders' => stringValue('id') &&
          stringValue('customer_name') &&
          numberValue('shipping_cost') &&
          stringValue('shipping_address') &&
          (row['bank_account_id'] == null || stringValue('bank_account_id')) &&
          stringValue('bank_name') &&
          stringValue('account_holder') &&
          stringValue('account_number') &&
          DateTime.tryParse(row['due_at']! as String) != null &&
          DateTime.tryParse(row['created_at']! as String) != null &&
          const {'pending', 'completed', 'cancelled'}.contains(row['status']) &&
          stringValue('notes') &&
          numberValue('total') &&
          stringValue('sales_channel') &&
          numberValue('commission_rate') &&
          numberValue('discount_amount') &&
          numberValue('transaction_discount') &&
          (row['promo_id'] == null || stringValue('promo_id')) &&
          (row['promo_name'] == null || stringValue('promo_name')) &&
          row['reminder_sent'] is int &&
          stringValue('items_json'),
      'bank_accounts' => stringValue('id') &&
          stringValue('bank_name') &&
          stringValue('account_holder') &&
          stringValue('account_number'),
      _ => false,
    };
    if (!valid) {
      throw FormatException('Isi data tabel $table tidak valid.');
    }
    if (table == 'products') {
      final images = jsonDecode(row['images']! as String);
      if (images is! List || images.any((image) => image is! String)) {
        throw const FormatException('Daftar foto produk pada backup rusak.');
      }
    }
  }

  static String _checksum(Map<String, Object?> payload) =>
      sha256.convert(utf8.encode(jsonEncode(payload))).toString();
}
