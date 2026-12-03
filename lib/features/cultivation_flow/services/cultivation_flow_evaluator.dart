import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';

/// Mengevaluasi progres 7 tahap budidaya secara read-only langsung dari
/// [DashboardSnapshot] dan [CultivationContext] tanpa menduplikasi storage.
class CultivationFlowEvaluator {
  const CultivationFlowEvaluator();

  CultivationFlowSummary evaluate({
    required DashboardSnapshot snapshot,
    required CultivationContext context,
  }) {
    final stages = <CultivationStageProgress>[
      _evalSolaspace(snapshot),
      _evalSolaclimate(snapshot, context),
      _evalSolaseed(snapshot),
      _evalSolasoil(snapshot),
      _evalSolagrow(snapshot),
      _evalSolacare(snapshot),
      _evalSolaharvest(snapshot),
    ];

    final completedCount = stages.where((s) => s.isCompleted).length;
    final attentionCount = stages.where((s) => s.needsAttention).length;

    // Prioritas rekomendasi "Tahap Berikutnya":
    // 1. Tahap yang membutuhkan perhatian (needsAttention)
    // 2. Tahap yang sedang berjalan (inProgress)
    // 3. Tahap pertama yang belum dimulai (notStarted)
    // 4. Jika semua selesai, arahkan ke SOLAGROW (pemeliharaan/pencatatan rutin)
    final nextStage = stages.firstWhere(
      (s) => s.needsAttention,
      orElse: () => stages.firstWhere(
        (s) => s.isInProgress,
        orElse: () => stages.firstWhere(
          (s) => s.status == CultivationStageStatus.notStarted,
          orElse: () => stages[CultivationStageId.solagrow.index],
        ),
      ),
    );

    return CultivationFlowSummary(
      context: context,
      stages: stages,
      nextRecommendedStage: nextStage,
      completedCount: completedCount,
      attentionCount: attentionCount,
    );
  }

  CultivationStageProgress _evalSolaspace(DashboardSnapshot snapshot) {
    final manualCount = snapshot.activeManualSpacePlanCount;
    final aiOkCount = snapshot.aiGardenPlanCount;
    final aiFailed = snapshot.failedAiGardenPlanCount;
    final totalGood = manualCount + aiOkCount;

    if (totalGood > 0) {
      final parts = <String>[];
      if (manualCount > 0) parts.add('$manualCount rencana manual');
      if (aiOkCount > 0) parts.add('$aiOkCount AI Garden selesai');
      return CultivationStageProgress(
        id: CultivationStageId.solaspace,
        status: CultivationStageStatus.completed,
        statusDetail: parts.join(' • '),
        recordCount: totalGood,
      );
    }
    if (aiFailed > 0) {
      return CultivationStageProgress(
        id: CultivationStageId.solaspace,
        status: CultivationStageStatus.needsAttention,
        statusDetail: '$aiFailed analisis AI Garden gagal; belum ada rencana aktif',
        attentionReason: 'Ulangi analisis AI Garden atau buat rencana manual.',
        recordCount: aiFailed,
      );
    }
    return const CultivationStageProgress(
      id: CultivationStageId.solaspace,
      status: CultivationStageStatus.notStarted,
      statusDetail: 'Belum ada rencana lahan tersimpan.',
    );
  }

  CultivationStageProgress _evalSolaclimate(
    DashboardSnapshot snapshot,
    CultivationContext context,
  ) {
    final latest = snapshot.latestWeatherEntry;
    if (latest == null) {
      return const CultivationStageProgress(
        id: CultivationStageId.solaclimate,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada observasi cuaca aktual.',
      );
    }

    final rule = ClimateAgronomyRules.ruleFor(context.activeCropId);
    final tempOutOfRange = latest.temperatureC < rule.optimalTempMinC ||
        latest.temperatureC > rule.optimalTempMaxC;
    final humOutOfRange = latest.humidityPercent < rule.optimalHumidityMin ||
        latest.humidityPercent > rule.optimalHumidityMax;

    final summary =
        '${latest.locationLabel} • ${latest.temperatureC.toStringAsFixed(1)}°C • ${latest.humidityPercent}% RH';

    if (tempOutOfRange || humOutOfRange) {
      final reasons = <String>[];
      if (tempOutOfRange) {
        reasons.add(
          'Suhu di luar rentang optimal ${context.activeCropName} (${rule.optimalTempMinC.toStringAsFixed(0)}–${rule.optimalTempMaxC.toStringAsFixed(0)}°C)',
        );
      }
      if (humOutOfRange) {
        reasons.add(
          'Kelembapan di luar rentang optimal (${rule.optimalHumidityMin}–${rule.optimalHumidityMax}%)',
        );
      }
      return CultivationStageProgress(
        id: CultivationStageId.solaclimate,
        status: CultivationStageStatus.needsAttention,
        statusDetail: summary,
        attentionReason: reasons.join('; '),
        recordCount: snapshot.climateHistory.length,
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solaclimate,
      status: CultivationStageStatus.completed,
      statusDetail: summary,
      recordCount: snapshot.climateHistory.length,
    );
  }

  CultivationStageProgress _evalSolaseed(DashboardSnapshot snapshot) {
    final latest = snapshot.latestSeedAnalysis;
    if (latest == null) {
      return const CultivationStageProgress(
        id: CultivationStageId.solaseed,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada evaluasi visual benih atau bibit.',
      );
    }

    final result = latest.result;
    final count = snapshot.seedAnalyses.length;
    if (latest.isFailed ||
        result == null ||
        result.visualGrade == SeedVisualGrade.fotoTidakMemadai ||
        result.visualGrade == SeedVisualGrade.kurang) {
      return CultivationStageProgress(
        id: CultivationStageId.solaseed,
        status: CultivationStageStatus.needsAttention,
        statusDetail:
            '${latest.plantType} • ${DashboardSnapshot.formatSeedStatus(latest)}',
        attentionReason:
            'Evaluasi terakhir kurang optimal atau foto belum memadai; pertimbangkan cek ulang.',
        recordCount: count,
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solaseed,
      status: CultivationStageStatus.completed,
      statusDetail:
          '${latest.plantType} (${latest.sampleType.displayName}) • ${DashboardSnapshot.formatSeedStatus(latest)}',
      recordCount: count,
    );
  }

  CultivationStageProgress _evalSolasoil(DashboardSnapshot snapshot) {
    final latest = snapshot.latestSoilAnalysis;
    if (latest == null) {
      return const CultivationStageProgress(
        id: CultivationStageId.solasoil,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada catatan analisis kondisi tanah.',
      );
    }

    final count = snapshot.soilAnalyses.length;
    final detail =
        '${latest.cropId.displayName} • ${DashboardSnapshot.formatSoilStatus(latest)}';
    if (latest.suitabilityLevel == SoilSuitabilityLevel.kurangSesuai ||
        latest.suitabilityLevel == SoilSuitabilityLevel.belumDapatDinilai) {
      return CultivationStageProgress(
        id: CultivationStageId.solasoil,
        status: CultivationStageStatus.needsAttention,
        statusDetail: detail,
        attentionReason:
            'Kondisi tanah memerlukan perbaikan atau data pH belum lengkap.',
        recordCount: count,
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solasoil,
      status: CultivationStageStatus.completed,
      statusDetail: detail,
      recordCount: count,
    );
  }

  CultivationStageProgress _evalSolagrow(DashboardSnapshot snapshot) {
    final plants = snapshot.monitoredPlantCount;
    final measurements = snapshot.growthRecordCount;

    if (plants == 0) {
      return const CultivationStageProgress(
        id: CultivationStageId.solagrow,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada tanaman yang dipantau di SOLAGROW.',
      );
    }

    if (measurements == 0) {
      return CultivationStageProgress(
        id: CultivationStageId.solagrow,
        status: CultivationStageStatus.inProgress,
        statusDetail: '$plants tanaman dipantau • belum ada catatan pertumbuhan',
        recordCount: plants,
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solagrow,
      status: CultivationStageStatus.completed,
      statusDetail: '$plants tanaman dipantau • $measurements catatan pertumbuhan',
      recordCount: plants,
    );
  }

  CultivationStageProgress _evalSolacare(DashboardSnapshot snapshot) {
    final latest = snapshot.latestCareRecord;
    if (latest == null) {
      return const CultivationStageProgress(
        id: CultivationStageId.solacare,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada pemeriksaan kesehatan tanaman.',
      );
    }

    final count = snapshot.careRecords.length;
    final title = latest.analysisResult?.conditionName ?? latest.analysisStatus;
    final lowerTitle = title.toLowerCase();
    final isHealthy =
        lowerTitle.contains('sehat') && !lowerTitle.contains('tidak sehat');

    if (!isHealthy) {
      return CultivationStageProgress(
        id: CultivationStageId.solacare,
        status: CultivationStageStatus.needsAttention,
        statusDetail: '${latest.plantType} • $title',
        attentionReason:
            'Pemeriksaan terakhir menunjukkan gejala/tindak lanjut di SOLACARE.',
        recordCount: count,
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solacare,
      status: CultivationStageStatus.completed,
      statusDetail: '${latest.plantType} • $title',
      recordCount: count,
    );
  }

  CultivationStageProgress _evalSolaharvest(DashboardSnapshot snapshot) {
    final count = snapshot.harvestRecordCount;
    if (count == 0) {
      return const CultivationStageProgress(
        id: CultivationStageId.solaharvest,
        status: CultivationStageStatus.notStarted,
        statusDetail: 'Belum ada catatan hasil panen.',
      );
    }

    return CultivationStageProgress(
      id: CultivationStageId.solaharvest,
      status: CultivationStageStatus.completed,
      statusDetail:
          '$count catatan panen • total ${snapshot.totalHarvestKg.toStringAsFixed(1)} kg',
      recordCount: count,
    );
  }
}
