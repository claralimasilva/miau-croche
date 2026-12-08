// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

abstract final class AppColors {
  static const pink = Color(0xFFE98EAE);
  static const palePink = Color(0xFFFFEEF4);
  static const ink = Color(0xFF493B43);
  static const background = Color(0xFFFFFAFC);
  static const border = Color(0xFFF4DCE5);
}

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.pink,
          surface: AppColors.background,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.ink,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
      );
}
