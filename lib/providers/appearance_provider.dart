import 'package:flutter/material.dart';

import '../services/db_helper.dart';
import '../theme/pos_theme.dart';

class AppearanceProvider extends ChangeNotifier {
  static const settingKey = 'home_background_color';

  Color _backgroundColor = PosTheme.canvas;

  Color get backgroundColor => _backgroundColor;

  Future<void> load() async {
    final stored = await DBHelper.instance.getAppSetting(settingKey);
    if (stored == null) return;

    final color = parseHexColor(stored);
    if (color == null) {
      throw const FormatException('Warna latar tersimpan tidak valid.');
    }

    _backgroundColor = color;
    notifyListeners();
  }

  Future<void> setBackgroundColor(Color color) async {
    await DBHelper.instance.setAppSetting(settingKey, colorToHex(color));
    _backgroundColor = color;
    notifyListeners();
  }

  static Color? parseHexColor(String value) {
    final hex = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(hex)) return null;
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }

  static String colorToHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
}
