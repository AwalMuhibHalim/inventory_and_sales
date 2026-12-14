import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/google_sheets_settings.dart';
import '../providers/inventory_provider.dart';
import '../providers/sync_provider.dart';
import '../services/google_sheets_service.dart';
import '../utils/formatters.dart';

class GoogleSheetsSettingsScreen extends StatefulWidget {
  const GoogleSheetsSettingsScreen({super.key});

  @override
  State<GoogleSheetsSettingsScreen> createState() =>
      _GoogleSheetsSettingsScreenState();
}

class _GoogleSheetsSettingsScreenState
    extends State<GoogleSheetsSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _productsSheetCtrl = TextEditingController();
  final _txSheetCtrl = TextEditingController();
  final _itemsSheetCtrl = TextEditingController();

  bool _enabled = false;
  bool _autoSync = true;
  bool _obscureToken = true;
  bool _initialized = false;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sync = context.watch<SyncProvider>();
    if (!_initialized && !sync.isLoading) {
      _applyFromSettings(sync.settings);
      _initialized = true;
    }
  }

  void _applyFromSettings(GoogleSheetsSettings s) {
    _enabled = s.enabled;
    _autoSync = s.autoSync;
    _urlCtrl.text = s.webhookUrl;
    _tokenCtrl.text = s.secretToken;
    _productsSheetCtrl.text = s.productsSheetName;
    _txSheetCtrl.text = s.transactionsSheetName;
    _itemsSheetCtrl.text = s.itemsSheetName;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    _productsSheetCtrl.dispose();
    _txSheetCtrl.dispose();
    _itemsSheetCtrl.dispose();
    super.dispose();
  }

  GoogleSheetsSettings _draftSettings() => GoogleSheetsSettings(
        enabled: _enabled,
        webhookUrl: _urlCtrl.text.trim(),
        secretToken: _tokenCtrl.text.trim(),
        productsSheetName: _productsSheetCtrl.text.trim().isEmpty
            ? 'Products'
            : _productsSheetCtrl.text.trim(),
        transactionsSheetName: _txSheetCtrl.text.trim().isEmpty
            ? 'Transactions'
            : _txSheetCtrl.text.trim(),
        itemsSheetName: _itemsSheetCtrl.text.trim().isEmpty
            ? 'TransactionItems'
            : _itemsSheetCtrl.text.trim(),
        autoSync: _autoSync,
      );

  String? _validateSheetName(String? value) {
    final name = value?.trim() ?? '';
    if (name.length > 100) {
      return 'Nama sheet maksimal 100 karakter';
    }
    if (RegExp(r'[:\\/?*\[\]]').hasMatch(name)) {
      return r'Nama sheet tidak boleh berisi : \ / ? * [ ]';
    }
    return null;
  }

  Future<void> _runAction(Future<String> Function() action) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _saveForm({bool showFeedback = true}) async {
    if (!_formKey.currentState!.validate()) return false;
    final sync = context.read<SyncProvider>();
    final draft = _draftSettings();
    if (draft.enabled) {
      final sheetNames = [
        draft.productsSheetName,
        draft.transactionsSheetName,
        draft.itemsSheetName,
      ].map((name) => name.toLowerCase()).toSet();
      if (sheetNames.length != 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Nama sheet produk, transaksi, dan detail harus berbeda'),
          ),
        );
        return false;
      }
    }
    try {
      await sync.saveSettings(draft);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pengaturan gagal disimpan atau sinkronisasi otomatis gagal dijadwalkan: $error',
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
      return false;
    }
    if (showFeedback && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan Google Sheet disimpan')),
      );
    }
    return true;
  }

  Future<void> _testConnection() async {
    if (_urlCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan URL Web App terlebih dahulu')),
      );
      return;
    }
    await _runAction(
      () => context.read<SyncProvider>().testConnection(_draftSettings()),
    );
  }

  Future<void> _syncAll() async {
    if (!await _saveForm(showFeedback: false)) return;
    if (!mounted) return;
    await _runAction(() => context.read<SyncProvider>().syncAll());
  }

  Future<void> _pullProducts() async {
    if (!await _saveForm(showFeedback: false)) return;
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Impor Produk dari Google Sheet'),
        content: const Text(
          'Produk dengan ID atau SKU yang sama di SQLite lokal akan diperbarui mengikuti data Google Sheet, dan produk baru akan ditambahkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Impor'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _runAction(() async {
      final count = await context.read<SyncProvider>().pullProductsFromSheet();
      if (mounted) {
        try {
          await context.read<InventoryProvider>().loadProducts();
        } catch (error) {
          return 'Impor $count produk berhasil, tetapi tampilan inventory gagal diperbarui: $error';
        }
      }
      return 'Berhasil mengimpor/memperbarui $count produk dari Google Sheet';
    });
  }

  Future<void> _copyScript() async {
    await Clipboard.setData(
      const ClipboardData(text: GoogleSheetsService.appsScriptTemplate),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Kode Google Apps Script disalin ke clipboard')),
    );
  }

  void _showScriptDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kode Google Apps Script'),
        content: const SizedBox(
          width: double.maxFinite,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              GoogleSheetsService.appsScriptTemplate,
              style: TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _copyScript();
            },
            icon: const Icon(Icons.copy),
            label: const Text('Salin Kode'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncProvider>();
    final s = sync.settings;
    final busy = _busy || sync.isSyncing;

    return Scaffold(
      appBar: AppBar(title: const Text('Penyimpanan Google Sheet')),
      body: sync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _StatusCard(settings: s, busy: busy),
                  const SizedBox(height: 16),
                  ShadCard(
                    width: double.infinity,
                    padding: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Konfigurasi Konektor',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Aktifkan Google Sheet'),
                            subtitle: const Text(
                              'Gunakan Google Sheet sebagai penyimpanan cadangan & sinkronisasi cloud',
                            ),
                            value: _enabled,
                            onChanged: busy
                                ? null
                                : (v) => setState(() => _enabled = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Sinkronisasi Otomatis'),
                            subtitle: const Text(
                              'Sinkronisasi saat data berubah dan kirim ulang transaksi hari ini pukul 13.00 serta 17.00',
                            ),
                            value: _autoSync,
                            onChanged: busy
                                ? null
                                : (v) => setState(() => _autoSync = v),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _urlCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.url,
                            decoration: const InputDecoration(
                              labelText: 'URL Web App Google Apps Script',
                              hintText:
                                  'https://script.google.com/macros/s/.../exec',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.link),
                            ),
                            validator: (v) {
                              if (!_enabled) return null;
                              final val = v?.trim() ?? '';
                              if (val.isEmpty) {
                                return 'URL Web App wajib diisi jika diaktifkan';
                              }
                              try {
                                GoogleSheetsService.validateWebhookUrl(val);
                              } on Exception catch (error) {
                                return error
                                    .toString()
                                    .replaceFirst('Exception: ', '');
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _tokenCtrl,
                            enabled: !busy,
                            obscureText: _obscureToken,
                            decoration: InputDecoration(
                              labelText: 'Token Rahasia (Opsional)',
                              hintText:
                                  'Harus sama persis dengan SECRET_TOKEN di Code.gs',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.key_outlined),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureToken
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () => setState(
                                    () => _obscureToken = !_obscureToken),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const Text('Pengaturan Nama Sheet'),
                            children: [
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _productsSheetCtrl,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Sheet Produk',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                validator: _validateSheetName,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _txSheetCtrl,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Sheet Transaksi',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                validator: _validateSheetName,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _itemsSheetCtrl,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Sheet Detail Item',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                validator: _validateSheetName,
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ShadButton.outline(
                                  onPressed: busy ? null : _testConnection,
                                  leading: const Icon(Icons.wifi_tethering),
                                  child: const Text('Uji Koneksi'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ShadButton(
                                  onPressed: busy ? null : () => _saveForm(),
                                  leading: const Icon(Icons.save_outlined),
                                  child: const Text('Simpan'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ShadCard(
                    width: double.infinity,
                    padding: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Sinkronisasi Manual',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Data transaksi tersimpan di SQLite. Sinkronisasi terjadwal mengirim transaksi hari ini ke sheet transaksi yang sama pukul 13.00 dan 17.00. Android dapat menunda waktu eksekusi saat perangkat menghemat baterai atau offline.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ShadButton.outline(
                            onPressed: busy ? null : _syncAll,
                            leading: const Icon(Icons.cloud_upload_outlined),
                            child: const Text(
                              'Kirim Semua Data ke Google Sheet',
                            ),
                          ),
                          const SizedBox(height: 8),
                          ShadButton.outline(
                            onPressed: busy ? null : _pullProducts,
                            leading: const Icon(Icons.cloud_download_outlined),
                            child: const Text('Tarik Produk dari Google Sheet'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ShadCard(
                    width: double.infinity,
                    padding: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Panduan Setup Google Sheet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '1. Buat atau buka file Google Sheet.\n'
                            '2. Pilih menu Extensions > Apps Script.\n'
                            '3. Tempel kode konektor terbaru. Jika memakai token, isi SECRET_TOKEN dengan nilai yang sama persis.\n'
                            '4. Klik Deploy > New deployment > pilih Web app.\n'
                            '5. Atur "Execute as: Me" dan "Who has access: Anyone".\n'
                            '6. Salin URL Web App (/exec) ke kolom di atas. Jika sudah pernah deploy, buat versi baru melalui Deploy > Manage deployments > Edit > New version.\n'
                            '7. Uji Koneksi membuat sheet yang belum ada dan memeriksa header. Jangan ubah nama kolom pada baris pertama.',
                            style: TextStyle(height: 1.45),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ShadButton.outline(
                                  onPressed: _copyScript,
                                  leading: const Icon(Icons.copy),
                                  child: const Text('Salin Apps Script'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: _showScriptDialog,
                                icon: const Icon(Icons.code),
                                label: const Text('Lihat Kode'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final GoogleSheetsSettings settings;
  final bool busy;

  const _StatusCard({required this.settings, required this.busy});

  @override
  Widget build(BuildContext context) {
    final active = settings.isConfigured;
    final theme = Theme.of(context);
    final color =
        active ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;
    return ShadCard(
      width: double.infinity,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  active ? Icons.cloud_done : Icons.cloud_off,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    active
                        ? 'Mode Penyimpanan: SQLite + Google Sheet'
                        : 'Mode Penyimpanan: SQLite Lokal Saja',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            if (settings.lastSyncAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Sinkronisasi terakhir: ${formatDate(settings.lastSyncAt!)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
            if (settings.lastSyncStatus != null &&
                settings.lastSyncStatus!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Status: ${settings.lastSyncStatus}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
