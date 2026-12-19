import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../services/receipt_settings_service.dart';
import '../services/thermal_printer_service.dart';

class ThermalPrinterSettingsScreen extends StatefulWidget {
  const ThermalPrinterSettingsScreen({super.key});

  @override
  State<ThermalPrinterSettingsScreen> createState() =>
      _ThermalPrinterSettingsScreenState();
}

class _ThermalPrinterSettingsScreenState
    extends State<ThermalPrinterSettingsScreen> {
  List<BluetoothInfo> _printers = [];
  String? _savedAddress;
  String? _savedName;
  int _paperWidth = 58;
  bool _connected = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final _headerController = TextEditingController();
  final _thankYouController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final thermalHeader = await ReceiptSettingsService.thermalHeader();
      final thankYouMessage = await ReceiptSettingsService.thankYouMessage();
      if (!mounted) return;
      _headerController.text = thermalHeader;
      _thankYouController.text = thankYouMessage;
      final values = await Future.wait([
        ThermalPrinterService.pairedPrinters(),
        ThermalPrinterService.savedAddress(),
        ThermalPrinterService.savedName(),
        ThermalPrinterService.paperWidth(),
        PrintBluetoothThermal.connectionStatus,
      ]);
      if (!mounted) return;
      setState(() {
        _printers = values[0] as List<BluetoothInfo>;
        _savedAddress = values[1] as String?;
        _savedName = values[2] as String?;
        _paperWidth = values[3] as int;
        _connected = values[4] as bool;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveThermalHeader() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ReceiptSettingsService.saveThermalHeader(_headerController.text);
      if (mounted) _message('Header struk berhasil disimpan');
    } catch (error) {
      if (mounted) {
        _message('Header struk gagal disimpan: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveThankYouMessage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ReceiptSettingsService.saveThankYouMessage(
        _thankYouController.text,
      );
      if (mounted) _message('Ucapan struk berhasil disimpan');
    } catch (error) {
      if (mounted) {
        _message('Ucapan struk gagal disimpan: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _headerController.dispose();
    _thankYouController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (success != null) _message(success);
      await _load();
    } catch (e) {
      if (mounted) {
        _message(e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Printer Termal')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                Icon(Icons.print_rounded,
                    size: 36, color: theme.colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          _connected
                              ? 'Printer terhubung'
                              : 'Hubungkan printer',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(_savedName?.isNotEmpty == true
                          ? _savedName!
                          : 'Pasangkan printer dari pengaturan Bluetooth perangkat dahulu.'),
                    ])),
              ]),
            ),
            const SizedBox(height: 20),
            Text('Ukuran kertas',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 58, label: Text('58 mm')),
                ButtonSegment(value: 80, label: Text('80 mm'))
              ],
              selected: {_paperWidth},
              onSelectionChanged: _busy
                  ? null
                  : (value) {
                      setState(() => _paperWidth = value.first);
                      ThermalPrinterService.setPaperWidth(value.first);
                    },
            ),
            const SizedBox(height: 20),
            Text(
              'Header struk thermal',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Nama toko ini dicetak tebal di bagian atas struk Bluetooth.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _headerController,
                    enabled: !_busy,
                    maxLength: ReceiptSettingsService.maxHeaderLength,
                    decoration: const InputDecoration(
                      labelText: 'Nama toko',
                      hintText: 'PUDING BY SRA',
                    ),
                  ),
                  ShadButton(
                    width: double.infinity,
                    onPressed: _busy || _loading ? null : _saveThermalHeader,
                    leading: const Icon(Icons.save_outlined),
                    child: const Text('Simpan header'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Ucapan penutup struk',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Ucapan ini digunakan pada bagian bawah struk PDF dan Bluetooth.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _thankYouController,
                    enabled: !_busy,
                    maxLines: 2,
                    maxLength: ReceiptSettingsService.maxMessageLength,
                    decoration: const InputDecoration(
                      labelText: 'Ucapan terima kasih',
                      hintText: 'Terima kasih sudah berbelanja!',
                    ),
                  ),
                  ShadButton(
                    width: double.infinity,
                    onPressed: _busy || _loading ? null : _saveThankYouMessage,
                    leading: const Icon(Icons.save_outlined),
                    child: const Text('Simpan ucapan'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Format cetak transaksi',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const ShadCard(
              width: double.infinity,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.person_outline),
                    title: Text('Struk pelanggan'),
                    subtitle: Text(
                      'Menampilkan nama produk, harga jual, jumlah, dan total. Informasi omzet, komisi, HPP, serta margin tidak dicetak.',
                    ),
                  ),
                  Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.receipt_long_outlined),
                    title: Text('Rincian internal kasir'),
                    subtitle: Text(
                      'Dipilih terpisah dari detail transaksi. Menampilkan omzet, komisi dan pendapatan bersih platform, HPP, laba estimasi, serta margin.',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Gunakan aksi “Cetak struk pelanggan” untuk salinan customer dan “Cetak rincian kasir” untuk catatan internal.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                  child: Text('Printer terpasang',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700))),
              IconButton(
                  onPressed: _loading || _busy ? null : _load,
                  tooltip: 'Muat ulang',
                  icon: const Icon(Icons.refresh)),
            ]),
            if (_loading)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ShadCard(
                  width: double.infinity,
                  padding: EdgeInsets.zero,
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        const Icon(Icons.bluetooth_disabled_outlined, size: 36),
                        const SizedBox(height: 8),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi')),
                      ])))
            else if (_printers.isEmpty)
              ShadCard(
                  width: double.infinity,
                  padding: EdgeInsets.zero,
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(children: [
                        const Icon(Icons.bluetooth_searching, size: 36),
                        const SizedBox(height: 8),
                        const Text('Belum ada printer yang dipasangkan.'),
                        const SizedBox(height: 4),
                        Text(
                            'Buka pengaturan Bluetooth perangkat, pasangkan printer, lalu muat ulang daftar.',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center),
                      ])))
            else
              ..._printers.map((printer) {
                final selected = printer.macAdress == _savedAddress;
                return ShadCard(
                  width: double.infinity,
                  padding: EdgeInsets.zero,
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      leading: CircleAvatar(
                          backgroundColor: selected
                              ? theme.colorScheme.primaryContainer
                              : null,
                          child: Icon(
                              selected ? Icons.check : Icons.print_outlined)),
                      title: Text(
                          printer.name.isEmpty
                              ? 'Printer Bluetooth'
                              : printer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      subtitle: Text(printer.macAdress),
                      trailing: selected
                          ? Icon(
                              _connected
                                  ? Icons.bluetooth_connected
                                  : Icons.bluetooth,
                              color: theme.colorScheme.primary)
                          : const Icon(Icons.chevron_right),
                      onTap: _busy
                          ? null
                          : () => _run(() async {
                                await ThermalPrinterService.savePrinter(
                                    printer);
                                await ThermalPrinterService.setPaperWidth(
                                    _paperWidth);
                                await ThermalPrinterService.connect(
                                    printer.macAdress);
                              }, success: 'Printer berhasil terhubung'),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 12),
            ShadButton(
              width: double.infinity,
              onPressed: _busy || _savedAddress == null
                  ? null
                  : () => _run(() async {
                        await ThermalPrinterService.setPaperWidth(_paperWidth);
                        await ThermalPrinterService.printTest();
                      }, success: 'Struk tes dikirim ke printer'),
              leading: const Icon(Icons.receipt_long_outlined),
              child: const Text('Cetak struk tes'),
            ),
            if (_savedAddress != null)
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(ThermalPrinterService.forgetPrinter,
                        success: 'Printer dilepas dari aplikasi'),
                icon: const Icon(Icons.link_off),
                label: const Text('Lepas printer'),
              ),
          ],
        ),
      ),
    );
  }
}
