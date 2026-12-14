// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';

/// Token warna dan helper tampilan bersama untuk modul SOLASOIL,
/// selaras dengan identitas warna logo SOLASOIL (Cokelat Tanah, Hijau Daun, Kuning Emas).
class SoilUiTokens {
  SoilUiTokens._();

  static const Color soilBrown = Color(0xFF8D481C);
  static const Color forestGreen = Color(0xFF8D481C);
  static const Color leafGreen = Color(0xFF2E9E47);
  static const Color eggplantPurple = Color(0xFF80518D);
  static const Color tomatoRed = Color(0xFFD94B45);
  static const Color potatoGold = Color(0xFFEAB308);
  static const Color amberWarning = Color(0xFFD97706);
  static const Color botanicalCream = Color(0xFFFAF2EA);
  static const Color slateBlue = Color(0xFF456478);

  static Color suitabilityColor(SoilSuitabilityLevel level) {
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

  static Color completenessColor(SoilDataCompleteness completeness) {
    switch (completeness) {
      case SoilDataCompleteness.lengkap:
        return forestGreen;
      case SoilDataCompleteness.parsial:
        return amberWarning;
      case SoilDataCompleteness.catatanSaja:
        return slateBlue;
      case SoilDataCompleteness.kosong:
        return Colors.black54;
    }
  }

  static (Color fg, Color bg) verificationColors(
    SoilReferenceVerificationStatus status,
  ) {
    switch (status) {
      case SoilReferenceVerificationStatus.terverifikasi:
        return (forestGreen, forestGreen.withValues(alpha: 0.10));
      case SoilReferenceVerificationStatus.terverifikasiSebagian:
        return (amberWarning, const Color(0xFFFFF4E0));
      case SoilReferenceVerificationStatus.belumTerverifikasi:
        return (tomatoRed, tomatoRed.withValues(alpha: 0.10));
    }
  }

  static (Color fg, Color bg) evidenceColors(
    SoilParameterEvidenceLevel level,
  ) {
    switch (level) {
      case SoilParameterEvidenceLevel.berbasisLiteratur:
        return (forestGreen, forestGreen.withValues(alpha: 0.10));
      case SoilParameterEvidenceLevel.adaptasiHeuristik:
        return (amberWarning, const Color(0xFFFFF4E0));
      case SoilParameterEvidenceLevel.belumTerverifikasi:
        return (slateBlue, slateBlue.withValues(alpha: 0.12));
    }
  }

  static String formatSuitabilityBadge(SoilAnalysisRecord record) {
    if (!record.hasScore) {
      return SoilSuitabilityLevel.belumDapatDinilai.label;
    }
    return '${record.suitabilityLevel.label} (${record.suitabilityScore}/100)';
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
