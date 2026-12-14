import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class PosTheme {
  static const canvas = Color(0xFFF7F6F1);
  static const ink = Color(0xFF202A27);
  static const pine = Color(0xFF176B58);
  static const mint = Color(0xFFE2F1EB);
  static const border = Color(0xFFE6E8E2);

  static final ThemeData light = _buildMaterialTheme();
  static final ShadThemeData components = _buildShadTheme();

  static ThemeData _buildMaterialTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: pine,
      surface: canvas,
    ).copyWith(
      primary: pine,
      onPrimary: Colors.white,
      primaryContainer: mint,
      onPrimaryContainer: const Color(0xFF124B3E),
      secondary: const Color(0xFFB85F55),
      onSecondary: Colors.white,
      tertiary: const Color(0xFFD49A43),
      surface: canvas,
      onSurface: ink,
      surfaceContainerLow: const Color(0xFFF1F0EA),
      outline: const Color(0xFFD5D9D2),
      outlineVariant: border,
    );
    final textTheme = Typography.material2021().black.apply(
          fontFamily: 'Geist',
          bodyColor: ink,
          displayColor: ink,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Geist',
      textTheme: textTheme.copyWith(
        headlineLarge: textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Geist',
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: pine, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: pine,
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: pine,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: pine,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        height: 76,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: mint,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Geist', fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(
          fontFamily: 'Geist',
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 8,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: pine,
        linearTrackColor: mint,
      ),
    );
  }

  static ShadThemeData _buildShadTheme() => ShadThemeData(
        brightness: Brightness.light,
        colorScheme: const ShadGreenColorScheme.light(
          background: canvas,
          foreground: ink,
          card: Colors.white,
          cardForeground: ink,
          popover: Colors.white,
          popoverForeground: ink,
          primary: pine,
          primaryForeground: Colors.white,
          secondary: mint,
          secondaryForeground: Color(0xFF124B3E),
          muted: Color(0xFFF1F0EA),
          mutedForeground: Color(0xFF69736F),
          accent: mint,
          accentForeground: Color(0xFF124B3E),
          destructive: Color(0xFFB93838),
          destructiveForeground: Colors.white,
          border: border,
          input: border,
          ring: pine,
          selection: Color(0xFFB8DCCB),
        ),
        radius: BorderRadius.circular(15),
        cardTheme: ShadCardTheme(
          backgroundColor: Colors.white,
          radius: BorderRadius.circular(20),
          padding: const EdgeInsets.all(18),
          border: ShadBorder.all(color: border, width: 1),
          shadows: const [
            BoxShadow(
              color: Color(0x080E382E),
              blurRadius: 16,
              offset: Offset(0, 5),
            ),
          ],
        ),
      );
}
