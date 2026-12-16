// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

abstract final class AppTheme {
  static final light = _build(
    ColorScheme.fromSeed(
      seedColor: const Color(0xFFE98EAE),
      surface: const Color(0xFFFFFAFC),
      onSurface: const Color(0xFF493B43),
      primaryContainer: const Color(0xFFFFEEF4),
      outlineVariant: const Color(0xFFF4DCE5),
    ),
    cardColor: Colors.white,
  );

  static final dark = _build(
    ColorScheme.fromSeed(
      seedColor: const Color(0xFFE98EAE),
      brightness: Brightness.dark,
    ),
  );

  static ThemeData _build(ColorScheme colors, {Color? cardColor}) => ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontFamily: 'Quicksand'),
      displayMedium: TextStyle(fontFamily: 'Quicksand'),
      displaySmall: TextStyle(fontFamily: 'Quicksand'),
      headlineLarge: TextStyle(fontFamily: 'Quicksand'),
      headlineMedium: TextStyle(fontFamily: 'Quicksand'),
      headlineSmall: TextStyle(
        fontFamily: 'Quicksand',
        fontWeight: FontWeight.w700,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Quicksand',
        fontWeight: FontWeight.w700,
      ),
    ),
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: cardColor ?? colors.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: colors.primaryContainer,
    ),
  );
}
