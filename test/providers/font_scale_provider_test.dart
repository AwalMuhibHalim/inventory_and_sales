import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/providers/font_scale_provider.dart';

void main() {
  test('user font scale composes with the system text scale', () {
    const scaler = UserTextScaler(TextScaler.linear(1.3), 0.85);

    expect(scaler.scale(20), closeTo(22.1, 0.001));
  });
}
