import 'package:flutter/material.dart';

class AppTheme {
  // Colors
  static const Color textMain = Color(0xFF111827);
  static const Color textMuted = Color(0xFF6A688B);
  static const Color primary = Color(0xFF4338CA);
  static const Color primaryDark = Color(0xFF312E81);
  static const Color background = Color(0xFFF3F4F6);

  // Opacity values as doubles (replacing withOpacity)
  static const double emphasizedOpacity = 0.87;
  static const double mediumOpacity = 0.60;
  static const double disabledOpacity = 0.38;
  static const double dividerOpacity = 0.12;

  // Method to get color with values (replacing withOpacity)
  static Color withOpacityValue(Color color, double opacity) {
    return Color.fromRGBO(
      color.red,
      color.green,
      color.blue,
      opacity,
    );
  }

  // Status colors
  static const Color success = Colors.green;
  static const Color warning = Colors.orange;
  static const Color error = Colors.red;

  // ThemeData
  static ThemeData get theme {
    return ThemeData(
      primaryColor: primary,
      colorScheme: ColorScheme.light(
        primary: primary,
        secondary: primaryDark,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textMain,
        elevation: 0,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textMain),
        bodyMedium: TextStyle(color: textMuted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}
