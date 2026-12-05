import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../models/transaction.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';

class ThermalPrinterService {
  ThermalPrinterService._();

  static const _addressKey = 'receipt_printer_address';
  static const _nameKey = 'receipt_printer_name';
  static const _paperKey = 'receipt_printer_paper_mm';

  static Future<void> _ensurePermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final connectStatus = await Permission.bluetoothConnect.request();
    final scanStatus = await Permission.bluetoothScan.request();
    if (!connectStatus.isGranted || !scanStatus.isGranted) {
      throw Exception(
        'Izin Bluetooth Scan dan Connect diperlukan. Aktifkan kedua izin pada Pengaturan aplikasi.',
      );
    }
    if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
      throw Exception(
        'Izin Bluetooth belum aktif sepenuhnya. Aktifkan izin Bluetooth aplikasi lalu coba lagi.',
      );
    }
  }

  static Future<List<BluetoothInfo>> pairedPrinters() async {
    await _ensurePermission();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw Exception('Bluetooth perangkat sedang mati. Aktifkan Bluetooth lalu coba lagi.');
    }
    return PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<String?> savedAddress() => DBHelper.instance.getAppSetting(_addressKey);
  static Future<String?> savedName() => DBHelper.instance.getAppSetting(_nameKey);

  static Future<void> savePrinter(BluetoothInfo printer) async {
    await DBHelper.instance.setAppSetting(_addressKey, printer.macAdress);
    await DBHelper.instance.setAppSetting(_nameKey, printer.name);
  }

  static Future<void> forgetPrinter() async {
    await DBHelper.instance.setAppSetting(_addressKey, '');
    await DBHelper.instance.setAppSetting(_nameKey, '');
    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }
  }

  static Future<void> setPaperWidth(int millimeters) async {
    if (millimeters != 58 && millimeters != 80) return;
    await DBHelper.instance.setAppSetting(_paperKey, '$millimeters');
  }

  static Future<int> paperWidth() async =>
      int.tryParse(await DBHelper.instance.getAppSetting(_paperKey) ?? '') ?? 58;

  static Future<void> connect(String address) async {
    await _ensurePermission();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw Exception('Bluetooth perangkat sedang mati.');
    }
    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }
    if (!await PrintBluetoothThermal.connect(macPrinterAddress: address)) {
      throw Exception('Tidak dapat terhubung ke printer. Pastikan printer sudah dipasangkan di pengaturan Bluetooth perangkat.');
    }
  }

  static Future<void> printTransaction(SaleTransaction transaction) async {
    final address = await savedAddress();
    if (address == null || address.isEmpty) {
      throw Exception('Pilih printer Bluetooth terlebih dahulu di menu Pengaturan Printer.');
    }
    await _ensurePermission();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw Exception('Bluetooth perangkat sedang mati.');
    }
    if (!await PrintBluetoothThermal.connectionStatus) await connect(address);
    final profile = await CapabilityProfile.load();
    final paper = await paperWidth();
    final generator = Generator(paper == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final rule = List.filled(paper == 80 ? 48 : 32, '-').join();
    final bytes = <int>[
      ...generator.reset(),
      ...generator.text('PUDING BY SRA', styles: const PosStyles(align: PosAlign.center, bold: true, width: PosTextSize.size2, height: PosTextSize.size2), linesAfter: 1),
      ...generator.text('STRUK PENJUALAN', styles: const PosStyles(align: PosAlign.center, bold: true)),
      ...generator.text('No: ${transaction.id}', maxCharsPerLine: paper == 80 ? 48 : 32),
      ...generator.text('Tanggal: ${DateFormat('dd/MM/yyyy HH:mm').format(transaction.date.toLocal())}'),
      ...generator.text(rule),
    ];
    for (final item in transaction.items) {
      bytes.addAll(generator.text(item.productName, maxCharsPerLine: paper == 80 ? 48 : 32));
      bytes.addAll(generator.row([
        PosColumn(text: '${item.qty} x ${formatCurrency(item.price)}', width: 7),
        PosColumn(text: formatCurrency(item.subtotal), width: 5, styles: const PosStyles(align: PosAlign.right)),
      ]));
    }
    bytes.addAll([
      ...generator.text(rule),
      ...generator.row([
        PosColumn(text: 'TOTAL', width: 5, styles: const PosStyles(bold: true)),
        PosColumn(text: formatCurrency(transaction.total), width: 7, styles: const PosStyles(align: PosAlign.right, bold: true)),
      ]),
      ...generator.row([
        PosColumn(text: 'Tunai', width: 5),
        PosColumn(text: formatCurrency(transaction.amountPaid), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]),
      ...generator.row([
        PosColumn(text: 'Kembalian', width: 5),
        PosColumn(text: formatCurrency(transaction.changeDue), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]),
      ...generator.text('Terima kasih', styles: const PosStyles(align: PosAlign.center), linesAfter: 2),
      ...generator.feed(2),
      ...generator.cut(),
    ]);
    if (!await PrintBluetoothThermal.writeBytes(bytes)) {
      throw Exception('Printer tidak menerima data struk. Periksa kertas dan koneksi Bluetooth.');
    }
  }

  static Future<void> printTest() async {
    final address = await savedAddress();
    if (address == null || address.isEmpty) {
      throw Exception('Pilih printer terlebih dahulu.');
    }
    await connect(address);
    final profile = await CapabilityProfile.load();
    final generator = Generator((await paperWidth()) == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final bytes = <int>[
      ...generator.reset(),
      ...generator.text('PUDING BY SRA', styles: const PosStyles(align: PosAlign.center, bold: true)),
      ...generator.text('Tes cetak berhasil', styles: const PosStyles(align: PosAlign.center), linesAfter: 2),
      ...generator.feed(2),
      ...generator.cut(),
    ];
    if (!await PrintBluetoothThermal.writeBytes(bytes)) throw Exception('Printer tidak menerima data tes.');
  }
}
