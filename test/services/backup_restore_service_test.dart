import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/backup_restore_service.dart';

Map<String, Object?> _payload({
  int databaseVersion = 7,
  bool includeAdmin = true,
  String transactionId = 'tx-1',
  Object stock = 4,
  List<Map<String, Object?>> settings = const [
    {'setting_key': 'home_background_color', 'setting_value': '#FFF5ED'},
  ],
}) =>
    {
      'format': 'inventory_and_sales_backup',
      'formatVersion': 1,
      'databaseVersion': databaseVersion,
      'createdAt': '2026-12-06T15:00:00.000Z',
      'data': {
        'products': [
          {
            'id': 'product-1',
            'name': 'Dessert',
            'sku': 'DS-1',
            'category': 'Cake',
            'cost_price': 1000.0,
            'price': 2000.0,
            'stock': stock,
            'images': '[]',
          },
        ],
        'transactions': [
          {
            'id': 'tx-1',
            'date': '2026-12-06T15:00:00.000Z',
            'total': 2000.0,
            'amount_paid': 2000.0,
            'change_due': 0.0,
            'sales_channel': 'store',
            'commission_rate': 0.0,
            'platform_fee': 0.0,
          },
        ],
        'transaction_items': [
          {
            'id': 1,
            'transaction_id': transactionId,
            'product_id': 'product-1',
            'product_name': 'Dessert',
            'price': 2000.0,
            'cost_price': 1000.0,
            'qty': 1,
          },
        ],
        'users': [
          if (includeAdmin)
            {
              'id': 'user-1',
              'username': 'admin',
              'password_salt': 'salt',
              'password_hash': 'hash',
              'role': 'admin',
            },
        ],
        'app_settings': settings,
      },
    };

String _encodeBackup(Map<String, Object?> payload) {
  final checksum = sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  return jsonEncode({...payload, 'checksum': checksum});
}

void main() {
  group('BackupRestoreService.decodeBackupDocument', () {
    test('accepts a complete backup with linked transaction items', () {
      final result = BackupRestoreService.decodeBackupDocument(
        _encodeBackup(_payload()),
      );

      expect(result['products'], hasLength(1));
      expect(result['transactions'], hasLength(1));
      expect(result['transaction_items']!.single['transaction_id'], 'tx-1');
      expect(result['users']!.single['role'], 'admin');
    });

    test('preserves custom printer and receipt settings', () {
      final settings = [
        {'setting_key': 'receipt_thermal_header', 'setting_value': 'TOKO SAYA'},
        {
          'setting_key': 'receipt_thank_you_message',
          'setting_value': 'Terima kasih sudah berbelanja',
        },
      ];
      final result = BackupRestoreService.decodeBackupDocument(
        _encodeBackup(_payload(settings: settings)),
      );

      expect(result['app_settings'], settings);
    });

    test('rejects a backup from a different database schema version', () {
      expect(
        () => BackupRestoreService.decodeBackupDocument(
          _encodeBackup(_payload(databaseVersion: 8)),
        ),
        throwsFormatException,
      );
    });

    test('rejects a modified file before it can be restored', () {
      final document =
          jsonDecode(_encodeBackup(_payload())) as Map<String, dynamic>;
      document['data']['products'][0]['name'] = 'Tampered';
      expect(
        () => BackupRestoreService.decodeBackupDocument(jsonEncode(document)),
        throwsFormatException,
      );
    });

    test('rejects invalid rows and missing admin accounts', () {
      expect(
        () => BackupRestoreService.decodeBackupDocument(
          _encodeBackup(_payload(stock: '4')),
        ),
        throwsFormatException,
      );
      expect(
        () => BackupRestoreService.decodeBackupDocument(
          _encodeBackup(_payload(includeAdmin: false)),
        ),
        throwsFormatException,
      );
    });

    test('rejects transaction items detached from their transaction', () {
      expect(
        () => BackupRestoreService.decodeBackupDocument(
          _encodeBackup(_payload(transactionId: 'missing')),
        ),
        throwsFormatException,
      );
    });
  });
}
