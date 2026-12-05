import 'package:flutter/foundation.dart';

import '../models/google_sheets_settings.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../services/db_helper.dart';
import '../services/google_sheets_service.dart';
import '../services/scheduled_sheet_sync.dart';

class SyncProvider extends ChangeNotifier {
  final DBHelper _db = DBHelper.instance;
  final GoogleSheetsService _sheets = GoogleSheetsService.instance;

  GoogleSheetsSettings _settings = const GoogleSheetsSettings();
  bool _isLoading = true;
  bool _isSyncing = false;

  GoogleSheetsSettings get settings => _settings;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;

  Future<void> loadSettings() async {
    _isLoading = true;
    notifyListeners();
    try {
      _settings = await _db.getGoogleSheetsSettings();
    } catch (error) {
      _settings = _settings.copyWith(
        lastSyncStatus: 'Gagal memuat pengaturan Google Sheet: $error',
      );
      return;
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    if (_settings.isConfigured && _settings.autoSync) {
      try {
        await scheduleDailySheetSyncs();
      } catch (error) {
        _settings = _settings.copyWith(
          lastSyncStatus: 'Gagal menjadwalkan sinkronisasi otomatis: $error',
        );
        notifyListeners();
      }
    }
  }

  Future<void> saveSettings(GoogleSheetsSettings newSettings) async {
    await _db.saveGoogleSheetsSettings(newSettings);
    _settings = newSettings.copyWith(
      lastSyncAt: _settings.lastSyncAt,
      lastSyncStatus: _settings.lastSyncStatus,
    );
    notifyListeners();
    if (_settings.isConfigured && _settings.autoSync) {
      try {
        await scheduleDailySheetSyncs();
      } catch (error) {
        _settings = _settings.copyWith(
          lastSyncStatus:
              'Pengaturan tersimpan, tetapi jadwal otomatis gagal dibuat: $error',
        );
        notifyListeners();
        rethrow;
      }
    }
  }

  Future<String> testConnection([GoogleSheetsSettings? override]) async {
    final target = override ?? _settings;
    _isSyncing = true;
    notifyListeners();
    try {
      return await _sheets.testConnection(target);
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<String> syncAll() async {
    if (!_settings.isConfigured) {
      throw Exception('Aktifkan dan isi URL Web App Google Sheet terlebih dahulu');
    }
    _isSyncing = true;
    notifyListeners();
    try {
      final products = await _db.getProducts();
      final transactions = await _db.getTransactions();
      final message = await _sheets.syncAll(
        _settings,
        products: products,
        transactions: transactions,
      );
      await _recordStatus(message);
      return message;
    } catch (e) {
      await _recordStatus('Gagal sync: $e');
      rethrow;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<int> pullProductsFromSheet() async {
    if (!_settings.isConfigured) {
      throw Exception('Aktifkan dan isi URL Web App Google Sheet terlebih dahulu');
    }
    _isSyncing = true;
    notifyListeners();
    try {
      final remoteProducts = await _sheets.fetchProducts(_settings);
      final count = await _db.upsertProductsFromSheet(remoteProducts);
      await _recordStatus('Impor produk dari Sheet: $count item');
      return count;
    } catch (e) {
      await _recordStatus('Gagal impor produk: $e');
      rethrow;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> syncProductInBackground(Product product) => _runBackgroundSync(
        'Produk "${product.name}" tersinkron',
        (s) => _sheets.syncProduct(s, product),
      );

  Future<void> deleteProductInBackground(String productId) => _runBackgroundSync(
        'Hapus produk tersinkron',
        (s) => _sheets.deleteProduct(s, productId),
      );

  Future<void> syncTransactionInBackground(SaleTransaction transaction) =>
      _runBackgroundSync(
        'Transaksi tersinkron',
        (s) async {
          final productIds =
              transaction.items.map((i) => i.productId).toSet().toList();
          final updatedProducts = await _db.getProductsByIds(productIds);
          await _sheets.syncTransaction(
            s,
            transaction,
            updatedProducts: updatedProducts,
          );
        },
      );

  Future<void> _runBackgroundSync(
    String successStatus,
    Future<void> Function(GoogleSheetsSettings settings) action,
  ) async {
    final current = _settings;
    if (!current.isConfigured || !current.autoSync) return;
    try {
      await action(current);
      await _recordStatus(successStatus);
    } catch (e) {
      await _recordStatus('Auto-sync tertunda: $e');
    }
    notifyListeners();
  }

  Future<void> _recordStatus(String status) async {
    final now = DateTime.now();
    await _db.updateGoogleSheetsSyncStatus(syncAt: now, status: status);
    _settings = _settings.copyWith(lastSyncAt: now, lastSyncStatus: status);
  }
}
