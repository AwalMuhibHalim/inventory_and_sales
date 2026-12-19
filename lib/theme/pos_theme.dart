import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class PosTheme {
  static const bodyFontFamily = 'Rajdhani';
  static const displayFontFamily = 'Orbitron';
  static const canvas = Color(0xFFF7F6F1);
  static const ink = Color(0xFF202A27);
  static const pine = Color(0xFF176B58);
  static const mint = Color(0xFFE2F1EB);
  static const border = Color(0xFFE6E8E2);

  static ThemeData light({Color backgroundColor = canvas}) {
    final isDarkBackground = backgroundColor.computeLuminance() < 0.35;
    final foreground = isDarkBackground ? Colors.white : ink;
    final actionColor = isDarkBackground ? const Color(0xFF83DDBB) : pine;
    final cardSurface = isDarkBackground
        ? Color.lerp(backgroundColor, Colors.white, 0.1)!
        : Colors.white;
    final borderColor =
        isDarkBackground ? Colors.white.withValues(alpha: 0.2) : border;
    final scheme = ColorScheme.fromSeed(
      seedColor: pine,
      brightness: isDarkBackground ? Brightness.dark : Brightness.light,
      surface: backgroundColor,
    ).copyWith(
      primary: pine,
      onPrimary: Colors.white,
      primaryContainer: mint,
      onPrimaryContainer: const Color(0xFF124B3E),
      secondary: const Color(0xFFB85F55),
      onSecondary: Colors.white,
      tertiary: const Color(0xFFD49A43),
      surface: backgroundColor,
      onSurface: foreground,
      onSurfaceVariant: foreground.withValues(alpha: 0.72),
      surfaceContainerLow: Color.lerp(
        backgroundColor,
        foreground,
        isDarkBackground ? 0.12 : 0.035,
      )!,
      outline: borderColor,
      outlineVariant: borderColor,
    );
    final textTheme = Typography.material2021().black.apply(
          fontFamily: bodyFontFamily,
          bodyColor: foreground,
          displayColor: foreground,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: isDarkBackground ? Brightness.dark : Brightness.light,
      fontFamily: bodyFontFamily,
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontFamily: displayFontFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        displayMedium: textTheme.displayMedium?.copyWith(
          fontFamily: displayFontFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        headlineSmall: textTheme.headlineSmall?.copyWith(
          fontFamily: displayFontFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        headlineLarge: textTheme.headlineLarge?.copyWith(
          fontFamily: displayFontFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontFamily: displayFontFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.15,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: foreground,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: actionColor, width: 1.6),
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
          foregroundColor: actionColor,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: actionColor,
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
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color.lerp(backgroundColor, pine, 0.18),
        elevation: 0,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: bodyFontFamily, fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(
          fontFamily: bodyFontFamily,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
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

  static ShadThemeData components({Color backgroundColor = canvas}) {
    final isDarkBackground = backgroundColor.computeLuminance() < 0.35;
    final foreground = isDarkBackground ? Colors.white : ink;
    final actionColor = isDarkBackground ? const Color(0xFF83DDBB) : pine;
    final cardSurface = isDarkBackground
        ? Color.lerp(backgroundColor, Colors.white, 0.1)!
        : Colors.white;
    final borderColor =
        isDarkBackground ? Colors.white.withValues(alpha: 0.2) : border;
    return ShadThemeData(
      brightness: isDarkBackground ? Brightness.dark : Brightness.light,
      colorScheme: ShadGreenColorScheme.light(
        background: backgroundColor,
        foreground: foreground,
        card: cardSurface,
        cardForeground: foreground,
        popover: cardSurface,
        popoverForeground: foreground,
        primary: pine,
        primaryForeground: Colors.white,
        secondary: mint,
        secondaryForeground: const Color(0xFF124B3E),
        muted: Color.lerp(
          backgroundColor,
          foreground,
          isDarkBackground ? 0.12 : 0.035,
        )!,
        mutedForeground: foreground.withValues(alpha: 0.72),
        accent: mint,
        accentForeground: const Color(0xFF124B3E),
        destructive: const Color(0xFFB93838),
        destructiveForeground: Colors.white,
        border: borderColor,
        input: borderColor,
        ring: actionColor,
        selection: const Color(0xFFB8DCCB),
      ),
      radius: BorderRadius.circular(15),
      textTheme: ShadTextTheme(
        family: bodyFontFamily,
        h1Large: const TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 36,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        h1: const TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        h2: const TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.15,
        ),
      ),
      cardTheme: ShadCardTheme(
        backgroundColor: cardSurface,
        radius: BorderRadius.circular(20),
        padding: const EdgeInsets.all(18),
        border: ShadBorder.all(color: borderColor, width: 1),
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
}
