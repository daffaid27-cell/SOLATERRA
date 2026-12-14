// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Token warna dan helper tampilan bersama untuk modul SOLACLIMATE (Ungu, Kuning, Biru Langit).
class ClimateUiTokens {
  ClimateUiTokens._();

  static const Color forestGreen = Color(0xFF7C3AED);
  static const Color leafGreen = Color(0xFF0284C7);
  static const Color tomatoRed = Color(0xFFE11D48);
  static const Color potatoGold = Color(0xFFEAB308);
  static const Color botanicalCream = Color(0xFFF3EEFF);
  static const Color slateBlue = Color(0xFF0284C7);

  static IconData weatherIconForWmoCode(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 2) return Icons.wb_cloudy_rounded;
    if (code <= 48) return Icons.cloud_rounded;
    if (code <= 67 || (code >= 80 && code <= 82)) {
      return Icons.umbrella_rounded;
    }
    if (code <= 77 || (code >= 85 && code <= 86)) {
      return Icons.ac_unit_rounded;
    }
    if (code >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_queue_rounded;
  }

  static String formatTimeHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatDateSlash(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year}';
  }

  static String formatForecastDate(DateTime date, DateTime today) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final diff = normalizedDate.difference(normalizedToday).inDays;

    if (diff == 0) return 'Hari Ini';
    if (diff == 1) return 'Besok';

    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final dayName = days[date.weekday - 1];
    final monthName = months[date.month - 1];
    return '$dayName, ${date.day} $monthName';
  }
}
