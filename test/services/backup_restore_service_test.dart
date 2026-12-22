import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/backup_restore_service.dart';
import 'package:inventory_and_sales/services/db_helper.dart';

Map<String, Object?> _payload({
  int databaseVersion = DBHelper.databaseVersion,
  bool includeAdmin = true,
  String transactionId = 'tx-1',
  Object stock = 4,
  List<Map<String, Object?>> categories = const [
    {'name': 'Cake'},
  ],
  List<Map<String, Object?>> settings = const [
    {'setting_key': 'home_background_color', 'setting_value': '#FFF5ED'},
  ],
  List<Map<String, Object?>> scheduledOrders = const [],
  List<Map<String, Object?>> bankAccounts = const [],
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
        'categories': categories,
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
            'discount_amount': 0.0,
            'promo_id': null,
            'promo_name': null,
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
            'discount_amount': 0.0,
            'promo_id': null,
            'promo_name': null,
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
        'scheduled_orders': scheduledOrders,
        'bank_accounts': bankAccounts,
        'discount_promos': const <Map<String, Object?>>[],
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
      expect(result['categories'], hasLength(1));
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

    test('preserves master product categories', () {
      final categories = [
        {'name': 'Cake'},
        {'name': 'Minuman'},
      ];
      final result = BackupRestoreService.decodeBackupDocument(
        _encodeBackup(_payload(categories: categories)),
      );

      expect(result['categories'], categories);
    });

    test('preserves scheduled order shipping and bank account snapshot', () {
      final scheduledOrders = [
        {
          'id': 'order-1',
          'customer_name': 'Nadia',
          'shipping_cost': 12000.0,
          'shipping_address': 'Jl. Mawar No. 8',
          'bank_account_id': 'bank-1',
          'bank_name': 'Bank Contoh',
          'account_holder': 'Toko POS',
          'account_number': '1234567890',
          'due_at': '2026-12-20T10:00:00.000',
          'created_at': '2026-12-19T10:00:00.000',
          'status': 'pending',
          'notes': '',
          'total': 85000.0,
          'sales_channel': 'store',
          'commission_rate': 0.0,
          'discount_amount': 0.0,
          'transaction_discount': 0.0,
          'promo_id': null,
          'promo_name': null,
          'reminder_sent': 0,
          'items_json': '[]',
        },
      ];
      final bankAccounts = [
        {
          'id': 'bank-1',
          'bank_name': 'Bank Contoh',
          'account_holder': 'Toko POS',
          'account_number': '1234567890',
        },
      ];

      final result = BackupRestoreService.decodeBackupDocument(
        _encodeBackup(
          _payload(
            scheduledOrders: scheduledOrders,
            bankAccounts: bankAccounts,
          ),
        ),
      );

      expect(result['scheduled_orders'], scheduledOrders);
      expect(result['bank_accounts'], bankAccounts);
    });

    test('rejects a backup from a different database schema version', () {
      expect(
        () => BackupRestoreService.decodeBackupDocument(
          _encodeBackup(_payload(databaseVersion: 8)),
        ),
        throwsFormatException,
      );
    });

    test('rej ects a modified file before it can be restored', () {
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
