// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Token warna dan helper format waktu untuk tampilan percakapan SOLALY,
/// selaras dengan identitas warna logo SOLALY (Ungu, Biru Langit, Mint).
class SolalyUiTokens {
  SolalyUiTokens._();

  static const Color forestGreen = Color(0xFF6D28D9);
  static const Color leafGreen = Color(0xFF10B981);
  static const Color potatoGold = Color(0xFFF59E0B);
  static const Color botanicalCream = Color(0xFFF3EEFF);
  static const Color slateBlue = Color(0xFF0284C7);
  static const Color tomatoRed = Color(0xFFE11D48);

  static String formatTimeHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
