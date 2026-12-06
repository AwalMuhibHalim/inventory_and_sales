import 'package:flutter/material.dart';

import '../services/db_helper.dart';

class FontScaleProvider extends ChangeNotifier {
  static const settingKey = 'home_font_scale';
  static const minScale = 0.85;
  static const maxScale = 1.2;

  double _scale = 1;

  double get scale => _scale;

  Future<void> load() async {
    final stored = await DBHelper.instance.getAppSetting(settingKey);
    if (stored == null) return;

    final scale = double.tryParse(stored);
    if (scale == null ||
        !scale.isFinite ||
        scale < minScale ||
        scale > maxScale) {
      throw const FormatException('Ukuran teks tersimpan tidak valid.');
    }

    _scale = scale;
    notifyListeners();
  }

  Future<void> setScale(double scale) async {
    if (!scale.isFinite || scale < minScale || scale > maxScale) {
      throw ArgumentError.value(
        scale,
        'scale',
        'Ukuran teks harus antara $minScale dan $maxScale.',
      );
    }

    await DBHelper.instance.setAppSetting(settingKey, scale.toStringAsFixed(2));
    _scale = scale;
    notifyListeners();
  }
}

class UserTextScaler extends TextScaler {
  const UserTextScaler(this.systemScaler, this.userScale);

  final TextScaler systemScaler;
  final double userScale;

  @override
  double scale(double fontSize) => systemScaler.scale(fontSize * userScale);

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is UserTextScaler &&
      other.systemScaler == systemScaler &&
      other.userScale == userScale;

  @override
  int get hashCode => Object.hash(systemScaler, userScale);
}
