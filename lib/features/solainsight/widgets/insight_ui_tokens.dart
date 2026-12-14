// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';

/// Token warna dan helper format tampilan untuk modul SOLAINSIGHT,
/// selaras dengan identitas warna logo SOLAINSIGHT (Ungu, Oranye, Hijau).
class InsightUiTokens {
  InsightUiTokens._();

  static const Color forestGreen = Color(0xFF7C3AED);
  static const Color leafGreen = Color(0xFF16A34A);
  static const Color eggplantPurple = Color(0xFF7C3AED);
  static const Color tomatoRed = Color(0xFFE11D48);
  static const Color potatoGold = Color(0xFFF59E0B);
  static const Color amberWarning = Color(0xFFEA580C);
  static const Color botanicalCream = Color(0xFFF5F0FF);
  static const Color slateBlue = Color(0xFF0284C7);

  static const List<Color> harvestBarPalette = [
    eggplantPurple,
    amberWarning,
    leafGreen,
    slateBlue,
    tomatoRed,
    potatoGold,
  ];

  static Color soilLevelColor(SoilSuitabilityLevel level) {
    switch (level) {
      case SoilSuitabilityLevel.sangatSesuai:
        return leafGreen;
      case SoilSuitabilityLevel.cukupSesuai:
        return amberWarning;
      case SoilSuitabilityLevel.kurangSesuai:
        return tomatoRed;
      case SoilSuitabilityLevel.belumDapatDinilai:
        return slateBlue;
    }
  }

  static Color moduleColor(CultivationActivityModule module) {
    switch (module) {
      case CultivationActivityModule.solagrow:
        return leafGreen;
      case CultivationActivityModule.solaharvest:
        return potatoGold;
      case CultivationActivityModule.solaseed:
        return eggplantPurple;
      case CultivationActivityModule.solasoil:
        return const Color(0xFF8D481C);
      case CultivationActivityModule.solacare:
        return tomatoRed;
      case CultivationActivityModule.solaspaceManual:
        return const Color(0xFF15803D);
      case CultivationActivityModule.solaspaceAiGarden:
        return slateBlue;
      case CultivationActivityModule.solaclimate:
        return slateBlue;
    }
  }

  static IconData moduleIcon(CultivationActivityModule module) {
    switch (module) {
      case CultivationActivityModule.solagrow:
        return Icons.trending_up_rounded;
      case CultivationActivityModule.solaharvest:
        return Icons.agriculture_rounded;
      case CultivationActivityModule.solaseed:
        return Icons.grass_rounded;
      case CultivationActivityModule.solasoil:
        return Icons.terrain_rounded;
      case CultivationActivityModule.solacare:
        return Icons.health_and_safety_outlined;
      case CultivationActivityModule.solaspaceManual:
        return Icons.calculate_outlined;
      case CultivationActivityModule.solaspaceAiGarden:
        return Icons.auto_awesome_outlined;
      case CultivationActivityModule.solaclimate:
        return Icons.cloud_outlined;
    }
  }

  static String formatKg(double kg) {
    if ((kg - kg.roundToDouble()).abs() < 0.005) {
      return kg.toStringAsFixed(1);
    }
    final oneDec = double.parse(kg.toStringAsFixed(1));
    if ((kg - oneDec).abs() < 0.005) {
      return kg.toStringAsFixed(1);
    }
    return kg.toStringAsFixed(2);
  }

  static String formatDayMonth(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  static String formatDateSlash(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year}';
  }

  static String formatTimeHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatDateTime(DateTime dt) =>
      '${formatDateSlash(dt)} • ${formatTimeHm(dt)}';
}
