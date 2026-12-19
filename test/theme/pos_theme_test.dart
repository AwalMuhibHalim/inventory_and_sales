import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/theme/pos_theme.dart';

void main() {
  test('applies the selected background to Material and Shad themes', () {
    const background = Color(0xFFEAF2F1);
    final materialTheme = PosTheme.light(backgroundColor: background);
    final shadTheme = PosTheme.components(backgroundColor: background);

    expect(materialTheme.scaffoldBackgroundColor, background);
    expect(materialTheme.colorScheme.surface, background);
    expect(materialTheme.appBarTheme.backgroundColor, background);
    expect(shadTheme.colorScheme.background, background);
  });

  test('uses contrasting foregrounds for a dark custom background', () {
    const background = Color(0xFF202020);
    final materialTheme = PosTheme.light(backgroundColor: background);
    final shadTheme = PosTheme.components(backgroundColor: background);

    expect(materialTheme.colorScheme.onSurface, Colors.white);
    expect(shadTheme.colorScheme.foreground, Colors.white);
    expect(materialTheme.cardTheme.color, isNot(background));
  });
}
