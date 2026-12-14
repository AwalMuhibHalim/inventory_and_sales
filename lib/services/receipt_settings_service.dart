import 'db_helper.dart';

class ReceiptSettingsService {
  static const settingKey = 'receipt_thank_you_message';
  static const defaultThankYouMessage = 'Terima kasih';
  static const maxMessageLength = 80;
  static const headerSettingKey = 'receipt_thermal_header';
  static const defaultThermalHeader = 'PUDING BY SRA';
  static const maxHeaderLength = 48;

  static Future<String> thankYouMessage() async =>
      await DBHelper.instance.getAppSetting(settingKey) ??
      defaultThankYouMessage;

  static Future<String> thermalHeader() async =>
      await DBHelper.instance.getAppSetting(headerSettingKey) ??
      defaultThermalHeader;

  static String normalizeThermalHeader(String header) {
    final normalized = header.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        header,
        'header',
        'Header struk tidak boleh kosong.',
      );
    }
    if (normalized.length > maxHeaderLength) {
      throw ArgumentError.value(
        header,
        'header',
        'Header struk maksimal $maxHeaderLength karakter.',
      );
    }
    return normalized;
  }

  static Future<void> saveThermalHeader(String header) async {
    final normalized = normalizeThermalHeader(header);
    await DBHelper.instance.setAppSetting(headerSettingKey, normalized);
  }

  static String normalizeThankYouMessage(String message) {
    final normalized = message.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(
          message, 'message', 'Ucapan tidak boleh kosong.');
    }
    if (normalized.length > maxMessageLength) {
      throw ArgumentError.value(
        message,
        'message',
        'Ucapan maksimal $maxMessageLength karakter.',
      );
    }
    return normalized;
  }

  static Future<void> saveThankYouMessage(String message) async {
    final normalized = normalizeThankYouMessage(message);
    await DBHelper.instance.setAppSetting(settingKey, normalized);
  }
}
