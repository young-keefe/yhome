import 'package:flutter/material.dart';

class AppTheme {
  // Primary Colors - Gray Theme
  static const Color primaryGray = Color(0xFF6B6B6B);
  static const Color primaryLightGray = Color(0xFF9E9E9E);
  
  // Secondary Colors
  static const Color secondaryGray = Color(0xFF6B6B6B);
  static const Color secondaryLightGray = Color(0xFFE0E0E0);
  static const Color secondaryDarkGray = Color(0xFF2C2C2C);
  
  // Background Colors
  static const Color backgroundWhite = Color(0xFFFFFFFF);
  static const Color backgroundGray = Color(0xFFF5F5F5);
  
  // Text Colors
  static const Color textPrimary = Color(0xFF2C2C2C);
  static const Color textSecondary = Color(0xFF6B6B6B);
  static const Color textWhite = Color(0xFFFFFFFF);
  static const Color textWhite70 = Color(0xB3FFFFFF);
  
  // Gradient Colors - Gray Theme
  static const List<Color> splashGradient = [
    primaryGray,
    primaryLightGray,
  ];
  
  // Server Card Colors
  static const Color serverCardBackground = secondaryGray;
  static const Color serverCardIconBackground = secondaryLightGray;
  static const Color serverCardIconColor = secondaryDarkGray;
  
  // Shadow Colors
  static const Color shadowColor = Color(0x1A000000);
  
  // Theme Data
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryGray,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: backgroundWhite,
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundWhite,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: textWhite,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: textWhite70,
        ),
      ),
    );
  }
}
