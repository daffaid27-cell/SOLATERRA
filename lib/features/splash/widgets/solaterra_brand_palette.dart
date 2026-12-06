// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Palet warna resmi identitas visual SOLATERRA untuk tampilan
/// colorful, minimalist, modern, playful, dan premium.
class SolaterraBrandPalette {
  const SolaterraBrandPalette._();

  static const Color warmCream = Color(0xFFFAF6EE);
  static const Color offWhite = Color(0xFFFFFDF9);
  static const Color softSand = Color(0xFFF2E9D8);

  static const Color forestGreen = Color(0xFF1F4E38);
  static const Color botanicalGreen = Color(0xFF6FAF5C);
  static const Color tomatoRed = Color(0xFFE15549);
  static const Color eggplantPurple = Color(0xFF7B4F8E);
  static const Color waterBlue = Color(0xFF3E9FD8);
  static const Color soilBrown = Color(0xFF7C553A);
  static const Color goldenYellow = Color(0xFFF2BE42);

  static const String fontFamily = 'Montserrat';
  static const List<String> fontFamilyFallback = <String>[
    'Roboto',
    'sans-serif',
  ];

  static TextStyle textStyle({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}
