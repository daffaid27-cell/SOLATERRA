// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Token warna dan helper format waktu untuk tampilan percakapan SOLALY.
class SolalyUiTokens {
  SolalyUiTokens._();

  static const Color forestGreen = Color(0xFF1B4D2E);
  static const Color leafGreen = Color(0xFF7EA84A);
  static const Color potatoGold = Color(0xFFF4B740);
  static const Color botanicalCream = Color(0xFFFFFFFF);
  static const Color slateBlue = Color(0xFF3B8EDC);
  static const Color tomatoRed = Color(0xFFC34449);

  static String formatTimeHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
