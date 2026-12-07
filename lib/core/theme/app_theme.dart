import 'package:flutter/material.dart';

class AppColors {
  static const green = Color(0xFF1A4331);
  static const cream = Color(0xFFF8F3EC);
  static const orange = Color(0xFFC8643A);
  static const soft = Color(0xFFE3EDE6);
  static const peach = Color(0xFFFBE9DE);
  static const text = Color(0xFF1F2D26);
  static const muted = Color(0xFF8A8F8C);
}

ThemeData buildTheme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE0DACF)),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      secondary: AppColors.orange,
    ),
    scaffoldBackgroundColor: AppColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.green,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
          color: AppColors.green, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: AppColors.green, width: 1.5)),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.soft,
    ),
  );
}