// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';

/// Urutan resmi 7 tahap alur budidaya terintegrasi SOLATERRA.
enum CultivationStageId {
  solaspace,
  solaclimate,
  solaseed,
  solasoil,
  solagrow,
  solacare,
  solaharvest;

  int get stepNumber => index + 1;

  String get moduleName {
    switch (this) {
      case CultivationStageId.solaspace:
        return 'SOLASPACE';
      case CultivationStageId.solaclimate:
        return 'SOLACLIMATE';
      case CultivationStageId.solaseed:
        return 'SOLASEED';
      case CultivationStageId.solasoil:
        return 'SOLASOIL';
      case CultivationStageId.solagrow:
        return 'SOLAGROW';
      case CultivationStageId.solacare:
        return 'SOLACARE';
      case CultivationStageId.solaharvest:
        return 'SOLAHARVEST';
    }
  }

  String get shortTitle {
    switch (this) {
      case CultivationStageId.solaspace:
        return 'Persiapan Lahan';
      case CultivationStageId.solaclimate:
        return 'Analisis Cuaca';
      case CultivationStageId.solaseed:
        return 'Cek Benih & Bibit';
      case CultivationStageId.solasoil:
        return 'Analisis Tanah';
      case CultivationStageId.solagrow:
        return 'Pelaksanaan & Catat';
      case CultivationStageId.solacare:
        return 'Pantau Kesehatan';
      case CultivationStageId.solaharvest:
        return 'Pencatatan Panen';
    }
  }

  String get description {
    switch (this) {
      case CultivationStageId.solaspace:
        return 'Persiapan lahan, desain ruang tanam, dan perencanaan budidaya.';
      case CultivationStageId.solaclimate:
        return 'Analisis cuaca aktual dan kesesuaian kondisi lingkungan.';
      case CultivationStageId.solaseed:
        return 'Evaluasi visual benih kering dan bibit semai menggunakan foto.';
      case CultivationStageId.solasoil:
        return 'Analisis kondisi dan kesesuaian pH serta media tanah.';
      case CultivationStageId.solagrow:
        return 'Pelaksanaan budidaya, penyiraman, dan catatan pertumbuhan.';
      case CultivationStageId.solacare:
        return 'Pemantauan hama & penyakit dengan foto serta saran penanganan.';
      case CultivationStageId.solaharvest:
        return 'Pencatatan bobot dan riwayat hasil panen aktual.';
    }
  }

  IconData get icon {
    switch (this) {
      case CultivationStageId.solaspace:
        return Icons.grid_view_rounded;
      case CultivationStageId.solaclimate:
        return Icons.wb_sunny_outlined;
      case CultivationStageId.solaseed:
        return Icons.grass_rounded;
      case CultivationStageId.solasoil:
        return Icons.terrain_rounded;
      case CultivationStageId.solagrow:
        return Icons.eco_rounded;
      case CultivationStageId.solacare:
        return Icons.health_and_safety_outlined;
      case CultivationStageId.solaharvest:
        return Icons.inventory_2_outlined;
    }
  }

  Color get color {
    switch (this) {
      case CultivationStageId.solaspace:
        return const Color(0xFF4338CA);
      case CultivationStageId.solaclimate:
        return const Color(0xFF0284C7);
      case CultivationStageId.solaseed:
        return const Color(0xFF2E7D32);
      case CultivationStageId.solasoil:
        return const Color(0xFF8D5B3A);
      case CultivationStageId.solagrow:
        return const Color(0xFF24543A);
      case CultivationStageId.solacare:
        return const Color(0xFFC62828);
      case CultivationStageId.solaharvest:
        return const Color(0xFFD97706);
    }
  }

  String get ctaLabel {
    switch (this) {
      case CultivationStageId.solaspace:
        return 'Rencanakan Lahan';
      case CultivationStageId.solaclimate:
        return 'Cek Cuaca';
      case CultivationStageId.solaseed:
        return 'Periksa Benih';
      case CultivationStageId.solasoil:
        return 'Uji Tanah';
      case CultivationStageId.solagrow:
        return 'Catat Budidaya';
      case CultivationStageId.solacare:
        return 'Periksa Tanaman';
      case CultivationStageId.solaharvest:
        return 'Catat Panen';
    }
  }
}

/// Status masing-masing tahap pada alur budidaya terintegrasi.
enum CultivationStageStatus {
  completed,
  inProgress,
  needsAttention,
  notStarted;

  String get label {
    switch (this) {
      case CultivationStageStatus.completed:
        return 'Selesai';
      case CultivationStageStatus.inProgress:
        return 'Sedang Berjalan';
      case CultivationStageStatus.needsAttention:
        return 'Perlu Perhatian';
      case CultivationStageStatus.notStarted:
        return 'Belum Dimulai';
    }
  }

  Color get badgeColor {
    switch (this) {
      case CultivationStageStatus.completed:
        return const Color(0xFF1B7F46);
      case CultivationStageStatus.inProgress:
        return const Color(0xFF0284C7);
      case CultivationStageStatus.needsAttention:
        return const Color(0xFFC62828);
      case CultivationStageStatus.notStarted:
        return const Color(0xFF6B7280);
    }
  }
}

/// Ringkasan satu tahap budidaya beserta data aktualnya.
class CultivationStageProgress {
  final CultivationStageId id;
  final CultivationStageStatus status;
  final String statusDetail;
  final String? attentionReason;
  final int recordCount;

  const CultivationStageProgress({
    required this.id,
    required this.status,
    required this.statusDetail,
    this.attentionReason,
    this.recordCount = 0,
  });

  bool get isCompleted => status == CultivationStageStatus.completed;
  bool get needsAttention => status == CultivationStageStatus.needsAttention;
  bool get isInProgress => status == CultivationStageStatus.inProgress;
}

/// Snapshot menyeluruh progres 7 tahap budidaya terintegrasi.
class CultivationFlowSummary {
  final CultivationContext context;
  final List<CultivationStageProgress> stages;
  final CultivationStageProgress nextRecommendedStage;
  final int completedCount;
  final int attentionCount;

  const CultivationFlowSummary({
    required this.context,
    required this.stages,
    required this.nextRecommendedStage,
    required this.completedCount,
    required this.attentionCount,
  });

  int get totalStages => stages.length;

  double get completionRatio =>
      totalStages == 0 ? 0 : (completedCount / totalStages).clamp(0.0, 1.0);

  CultivationStageProgress stageById(CultivationStageId id) {
    return stages.firstWhere((s) => s.id == id);
  }
}
