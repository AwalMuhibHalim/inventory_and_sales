import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/receipt_settings_service.dart';

void main() {
  test('receipt closing message is trimmed before saving', () {
    expect(
      ReceiptSettingsService.normalizeThankYouMessage('  Sampai jumpa!  '),
      'Sampai jumpa!',
    );
  });

  test('receipt closing message cannot be blank or too long', () {
    expect(
      () => ReceiptSettingsService.normalizeThankYouMessage('  '),
      throwsArgumentError,
    );
    expect(
      () => ReceiptSettingsService.normalizeThankYouMessage(
        List.filled(ReceiptSettingsService.maxMessageLength + 1, 'x').join(),
      ),
      throwsArgumentError,
    );
  });

  test('thermal receipt header is trimmed before saving', () {
    expect(
      ReceiptSettingsService.normalizeThermalHeader('  TOKO SAYA  '),
      'TOKO SAYA',
    );
  });

  test('thermal receipt header cannot be blank or too long', () {
    expect(
      () => ReceiptSettingsService.normalizeThermalHeader('  '),
      throwsArgumentError,
    );
    expect(
      () => ReceiptSettingsService.normalizeThermalHeader(
        List.filled(ReceiptSettingsService.maxHeaderLength + 1, 'x').join(),
      ),
      throwsArgumentError,
    );
  });
}
