import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../models/product.dart';
import '../models/transaction.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import '../utils/receipt_formatter.dart';
import 'receipt_settings_service.dart';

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
      throw Exception(
          'Bluetooth perangkat sedang mati. Aktifkan Bluetooth lalu coba lagi.');
    }
    return PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<String?> savedAddress() =>
      DBHelper.instance.getAppSetting(_addressKey);
  static Future<String?> savedName() =>
      DBHelper.instance.getAppSetting(_nameKey);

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
      int.tryParse(await DBHelper.instance.getAppSetting(_paperKey) ?? '') ??
      58;

  static Future<void> _ensureSavedPrinterConnected() async {
    final address = await savedAddress();
    if (address == null || address.isEmpty) {
      throw Exception(
        'Pilih printer Bluetooth terlebih dahulu di menu Pengaturan Printer.',
      );
    }
    await _ensurePermission();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw Exception('Bluetooth perangkat sedang mati.');
    }
    if (!await PrintBluetoothThermal.connectionStatus) await connect(address);
  }

  static Future<void> connect(String address) async {
    await _ensurePermission();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw Exception('Bluetooth perangkat sedang mati.');
    }
    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }
    if (!await PrintBluetoothThermal.connect(macPrinterAddress: address)) {
      throw Exception(
          'Tidak dapat terhubung ke printer. Pastikan printer sudah dipasangkan di pengaturan Bluetooth perangkat.');
    }
  }

  static Future<void> printTransaction(
    SaleTransaction transaction, {
    ReceiptPrintMode mode = ReceiptPrintMode.customer,
  }) async {
    await _ensureSavedPrinterConnected();
    final profile = await CapabilityProfile.load();
    final paper = await paperWidth();
    final thermalHeader = await ReceiptSettingsService.thermalHeader();
    final thankYouMessage = await ReceiptSettingsService.thankYouMessage();
    final generator =
        Generator(paper == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final rule = List.filled(paper == 80 ? 48 : 32, '-').join();
    final bytes = <int>[
      ...generator.reset(),
      ...generator.text(thermalHeader,
          styles: const PosStyles(
              align: PosAlign.center,
              bold: true,
              width: PosTextSize.size2,
              height: PosTextSize.size2),
          maxCharsPerLine: paper == 80 ? 48 : 32,
          linesAfter: 1),
      ...generator.text(
        mode == ReceiptPrintMode.customer ? 'STRUK PENJUALAN' : 'RINCIAN KASIR',
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
      ...generator.text('No: ${transaction.id}',
          maxCharsPerLine: paper == 80 ? 48 : 32),
      ...generator.text(
          'Tanggal: ${DateFormat('dd/MM/yyyy HH:mm').format(transaction.date.toLocal())}'),
      ...generator.text(rule),
    ];
    for (final item in transaction.items) {
      bytes.addAll(generator.text(item.productName,
          maxCharsPerLine: paper == 80 ? 48 : 32));
      bytes.addAll(generator.row([
        PosColumn(
            text: '${item.qty} x ${formatCurrency(item.price)}', width: 7),
        PosColumn(
            text: formatCurrency(item.subtotal),
            width: 5,
            styles: const PosStyles(align: PosAlign.right)),
      ]));
      if (item.discountAmount > 0) {
        bytes.addAll(generator.text(
          'Diskon ${item.promoName ?? ''}: -${formatCurrency(item.discountAmount)}',
          styles: const PosStyles(fontType: PosFontType.fontB),
          maxCharsPerLine: paper == 80 ? 48 : 32,
        ));
      }
    }
    bytes.addAll([
      ...generator.text(rule),
      ..._summaryLines(generator, transaction, mode),
      ...generator.text(
        thankYouMessage,
        styles: const PosStyles(align: PosAlign.center),
        maxCharsPerLine: paper == 80 ? 48 : 32,
        linesAfter: 2,
      ),
      ...generator.feed(2),
      ...generator.cut(),
    ]);
    if (!await PrintBluetoothThermal.writeBytes(bytes)) {
      throw Exception(
          'Printer tidak menerima data struk. Periksa kertas dan koneksi Bluetooth.');
    }
  }

  static Future<void> printProductBarcode(Product product) async {
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(product.sku) ||
        product.sku.length < 2) {
      throw ArgumentError(
        'SKU harus berisi minimal 2 karakter ASCII untuk dicetak sebagai Code 128.',
      );
    }
    await _ensureSavedPrinterConnected();
    final profile = await CapabilityProfile.load();
    final paper = await paperWidth();
    final generator =
        Generator(paper == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final maxCharsPerLine = paper == 80 ? 48 : 32;
    final bytes = <int>[
      ...generator.reset(),
      ...generator.text(
        product.name,
        styles: const PosStyles(align: PosAlign.center, bold: true),
        maxCharsPerLine: maxCharsPerLine,
        linesAfter: 1,
      ),
      ...generator.barcode(
        Barcode.code128('{B${product.sku}'.split('')),
        width: 3,
        height: 90,
        textPos: BarcodeText.below,
        align: PosAlign.center,
      ),
      ...generator.text(
        formatCurrency(product.price),
        styles: const PosStyles(align: PosAlign.center, bold: true),
        maxCharsPerLine: maxCharsPerLine,
        linesAfter: 2,
      ),
      ...generator.feed(2),
      ...generator.cut(),
    ];
    if (!await PrintBluetoothThermal.writeBytes(bytes)) {
      throw Exception(
        'Printer tidak menerima label barcode. Periksa kertas dan koneksi Bluetooth.',
      );
    }
  }

  static List<int> _summaryLines(
    Generator generator,
    SaleTransaction transaction,
    ReceiptPrintMode mode,
  ) =>
      ReceiptFormatter.summary(transaction, mode: mode)
          .expand(
            (line) => generator.row([
              PosColumn(
                text: line.label,
                width: 5,
                styles: PosStyles(bold: line.bold),
              ),
              PosColumn(
                text: line.value,
                width: 7,
                styles: PosStyles(
                  align: PosAlign.right,
                  bold: line.bold,
                ),
              ),
            ]),
          )
          .toList();

  static Future<void> printTest() async {
    final address = await savedAddress();
    if (address == null || address.isEmpty) {
      throw Exception('Pilih printer terlebih dahulu.');
    }
    await connect(address);
    final profile = await CapabilityProfile.load();
    final paper = await paperWidth();
    final thermalHeader = await ReceiptSettingsService.thermalHeader();
    final generator =
        Generator(paper == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final bytes = <int>[
      ...generator.reset(),
      ...generator.text(
        thermalHeader,
        styles: const PosStyles(align: PosAlign.center, bold: true),
        maxCharsPerLine: paper == 80 ? 48 : 32,
      ),
      ...generator.text('Tes cetak berhasil',
          styles: const PosStyles(align: PosAlign.center), linesAfter: 2),
      ...generator.feed(2),
      ...generator.cut(),
    ];
    if (!await PrintBluetoothThermal.writeBytes(bytes)) {
      throw Exception('Printer tidak menerima data tes.');
    }
  }
}
