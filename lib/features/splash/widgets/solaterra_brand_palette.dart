// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Palet warna resmi identitas visual SOLATERRA untuk tampilan
/// colorful, minimalist, modern, playful, dan premium.
class SolaterraBrandPalette {
  const SolaterraBrandPalette._();

  static const Color warmCream = Color(0xFFF7F4E8);
  static const Color offWhite = Color(0xFFFFFCF6);
  static const Color softSand = Color(0xFFF2E9D8);

  static const Color forestGreen = Color(0xFF1B4D2E);
  static const Color botanicalGreen = Color(0xFF7EA84A);
  static const Color tomatoRed = Color(0xFFC34449);
  static const Color eggplantPurple = Color(0xFF6A3D7A);
  static const Color waterBlue = Color(0xFF3B8EDC);
  static const Color soilBrown = Color(0xFF8B5E3C);
  static const Color goldenYellow = Color(0xFFF4B740);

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
