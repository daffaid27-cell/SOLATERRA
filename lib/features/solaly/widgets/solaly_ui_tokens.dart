// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Token warna dan helper format waktu untuk tampilan percakapan SOLALY.
class SolalyUiTokens {
  SolalyUiTokens._();

  static const Color forestGreen = Color(0xFF24543A);
  static const Color leafGreen = Color(0xFF79A95B);
  static const Color potatoGold = Color(0xFFE6C77A);
  static const Color botanicalCream = Color(0xFFF4F1E7);
  static const Color slateBlue = Color(0xFF456478);
  static const Color tomatoRed = Color(0xFFD94B45);

  static String formatTimeHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
