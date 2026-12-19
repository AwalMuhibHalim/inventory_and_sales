import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../services/backup_restore_service.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final _backupService = BackupRestoreService();
  bool _isBusy = false;
  bool _isLoadingAutomaticBackup = true;
  bool _hasAutomaticBackup = false;
  DateTime? _lastAutomaticBackup;
  String? _automaticBackupStatus;

  @override
  void initState() {
    super.initState();
    _loadAutomaticBackupInfo();
  }

  Future<void> _loadAutomaticBackupInfo() async {
    try {
      final file = await _backupService.getAutomaticBackupFile();
      final exists = file != null && await file.exists();
      final storedDate = await DBHelper.instance.getAppSetting(
        BackupRestoreService.automaticBackupLastSuccessSetting,
      );
      final storedStatus = await DBHelper.instance.getAppSetting(
        BackupRestoreService.automaticBackupStatusSetting,
      );
      final lastSuccess =
          storedDate == null ? null : DateTime.tryParse(storedDate);
      final modifiedAt = exists ? (await file.stat()).modified : null;
      if (!mounted) return;
      setState(() {
        _hasAutomaticBackup = exists;
        _lastAutomaticBackup = lastSuccess ?? modifiedAt;
        _automaticBackupStatus = storedStatus;
        _isLoadingAutomaticBackup = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _automaticBackupStatus = 'Status backup otomatis gagal dimuat: $error';
        _isLoadingAutomaticBackup = false;
      });
    }
  }

  Future<void> _shareBackup() async {
    if (_isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bagikan backup lengkap?'),
        content: const Text(
          'File ini tidak dienkripsi. Isinya mencakup seluruh produk, foto, '
          'transaksi, akun pengguna, dan pengaturan termasuk token Google '
          'Sheets. Bagikan hanya melalui saluran tepercaya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final file = await _backupService.createBackupFile();
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: 'application/json',
              name: file.uri.pathSegments.last,
            ),
          ],
          subject: 'Backup POS',
          text: 'Backup lengkap data POS. Impor melalui menu Backup & Restore.',
        ),
      );
      if (!mounted) return;
      final message = switch (result.status) {
        ShareResultStatus.dismissed =>
          'Menu berbagi ditutup; file backup belum dibagikan.',
        ShareResultStatus.unavailable =>
          'Menu berbagi tidak tersedia pada perangkat ini.',
        ShareResultStatus.success =>
          'Menu berbagi selesai. Pastikan file tersimpan di perangkat tujuan.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup gagal dibuat atau dibagikan: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [BackupRestoreService.backupExtension, 'json'],
        allowMultiple: false,
        withData: false,
      );
      if (selection == null || !mounted) return;
      final selectedFile = selection.files.single;
      final filePath = selectedFile.path;
      if (filePath == null) {
        throw const FormatException(
          'File tidak dapat dibaca dari penyimpanan ini. Salin dahulu ke penyimpanan perangkat.',
        );
      }

      await _confirmAndRestoreBackup(File(filePath), selectedFile.name);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Restore gagal; data lokal tidak diubah: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreAutomaticBackup() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final file = await _backupService.getAutomaticBackupFile();
      if (file == null || !await file.exists()) {
        throw const FileSystemException('Backup otomatis belum tersedia.');
      }
      await _confirmAndRestoreBackup(
        file,
        BackupRestoreService.automaticBackupFileName,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore backup otomatis gagal: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _confirmAndRestoreBackup(File file, String fileName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ganti seluruh data perangkat ini?'),
        content: Text(
          'File "$fileName" akan mengganti produk, stok, transaksi, akun '
          'pengguna, foto, dan seluruh pengaturan lokal. Aksi ini tidak dapat '
          'dibatalkan. Setelah restore, Anda harus masuk menggunakan akun '
          'dari backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ganti dan pulihkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _backupService.restoreBackupFile(file);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data berhasil dipulihkan. Masuk dengan akun backup.'),
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Backup & Restore')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.devices_rounded, size: 34),
                  const SizedBox(height: 12),
                  Text(
                    'Pindahkan data antarperangkat',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Bagikan satu file backup, lalu pilih file tersebut pada '
                    'menu restore di perangkat lain. File mencakup produk '
                    'beserta foto, stok, transaksi dan itemnya, akun, serta '
                    'pengaturan aplikasi.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Restore mengganti seluruh data lokal dan hanya mendukung '
                    'backup dari versi skema aplikasi yang sama. Simpan backup '
                    'di tempat aman karena file tidak dienkripsi dan memuat '
                    'data sensitif. Batas ukuran file backup adalah 100 MB.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.autorenew_rounded, size: 34),
                  const SizedBox(height: 12),
                  Text(
                    'Backup otomatis harian',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Di Android 10 atau lebih baru, backup lengkap dijadwalkan '
                    'setiap pukul 00.00 dan menggantikan file sebelumnya. '
                    'Android dapat menunda eksekusi untuk menghemat baterai. '
                    'File disimpan di Downloads/POS App, tetap ada setelah '
                    'aplikasi dihapus, dan dapat disalin ke perangkat lain. '
                    'File tidak dienkripsi dan dapat dilihat melalui pengelola '
                    'file; jaga keamanan perangkat.',
                  ),
                  const SizedBox(height: 8),
                  if (_isLoadingAutomaticBackup)
                    const LinearProgressIndicator()
                  else ...[
                    Text(
                      _hasAutomaticBackup
                          ? 'Backup terakhir: ${_lastAutomaticBackup == null ? 'waktu tidak diketahui' : formatDate(_lastAutomaticBackup!)}'
                          : 'Belum ada file backup otomatis.',
                    ),
                    if (_automaticBackupStatus != null) ...[
                      const SizedBox(height: 4),
                      Text(_automaticBackupStatus!),
                    ],
                    if (_hasAutomaticBackup) ...[
                      const SizedBox(height: 12),
                      ShadButton.outline(
                        width: double.infinity,
                        onPressed: _isBusy ? null : _restoreAutomaticBackup,
                        leading: const Icon(Icons.restore_rounded),
                        child: const Text('Pulihkan backup otomatis'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ShadButton(
              width: double.infinity,
              onPressed: _isBusy ? null : _shareBackup,
              leading: const Icon(Icons.ios_share_rounded),
              child: const Text('Buat & bagikan backup'),
            ),
            const SizedBox(height: 10),
            ShadButton.outline(
              width: double.infinity,
              onPressed: _isBusy ? null : _restoreBackup,
              leading: const Icon(Icons.settings_backup_restore_rounded),
              child: const Text('Pulihkan dari file backup'),
            ),
            if (_isBusy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 8),
              const Center(child: Text('Sedang memproses data...')),
            ],
          ],
        ),
      );
}
