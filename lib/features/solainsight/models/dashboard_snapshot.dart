import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';

/// Snapshot data read-only terpusat dari seluruh modul SOLATERRA yang tersedia
/// untuk digunakan bersama oleh Beranda dan SOLAINSIGHT.
///
/// Memisahkan secara tegas:
/// - [monitoredPlantCount] (tanaman dipantau di SOLAGROW)
/// - [activeManualSpacePlanCount] (rencana lahan aktif di SOLASPACE manual)
/// - [aiGardenPlanCount] (rencana di SOLASPACE AI Garden)
class DashboardSnapshot {
  final DateTime loadedAt;
  final GrowHarvestSummary growHarvest;
  final List<SpacePlanRecord> manualSpacePlans;
  final List<GardenPlanRecord> aiGardenPlans;
  final List<SeedAnalysisRecord> seedAnalyses;
  final List<SoilAnalysisRecord> soilAnalyses;
  final List<CareRecord> careRecords;
  final List<WeatherHistoryEntry> climateHistory;
  final List<CultivationActivityItem> activityLog;

  const DashboardSnapshot({
    required this.loadedAt,
    required this.growHarvest,
    required this.manualSpacePlans,
    required this.aiGardenPlans,
    this.seedAnalyses = const [],
    required this.soilAnalyses,
    required this.careRecords,
    required this.climateHistory,
    required this.activityLog,
  });

  factory DashboardSnapshot.empty({DateTime? loadedAt}) {
    return DashboardSnapshot(
      loadedAt: loadedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      growHarvest: const GrowHarvestSummary(),
      manualSpacePlans: const [],
      aiGardenPlans: const [],
      seedAnalyses: const [],
      soilAnalyses: const [],
      careRecords: const [],
      climateHistory: const [],
      activityLog: const [],
    );
  }

  /// Jumlah tanaman yang dipantau pada modul SOLAGROW (terpisah dari rencana lahan).
  int get monitoredPlantCount => growHarvest.monitoredPlantCount;

  /// Jumlah catatan pengukuran pertumbuhan (`history`) pada SOLAGROW.
  int get growthRecordCount => growHarvest.growthMeasurementCount;

  /// Total hasil panen (kg) yang tercatat pada SOLAHARVEST.
  double get totalHarvestKg => growHarvest.totalHarvestKg;

  /// Jumlah catatan panen pada SOLAHARVEST.
  int get harvestRecordCount => growHarvest.harvestRecordCount;

  /// Agregasi panen per nama tanaman bebas dari SOLAHARVEST.
  List<HarvestByPlantSummary> get harvestByPlant => growHarvest.harvestByPlant;

  /// Jumlah rencana lahan aktif pada SOLASPACE mode manual.
  int get activeManualSpacePlanCount =>
      manualSpacePlans.where((plan) => plan.isActivePlan).length;

  /// Jumlah rencana lahan non-aktif (selesai/diarsipkan) pada SOLASPACE manual.
  int get archivedManualSpacePlanCount =>
      manualSpacePlans.where((plan) => !plan.isActivePlan).length;

  /// Total rencana pada SOLASPACE mode manual.
  int get totalManualSpacePlanCount => manualSpacePlans.length;

  /// Jumlah rencana AI Garden yang BERHASIL dibuat: status `Selesai` dan
  /// memiliki `result`. Status `Sedang Dianalisis`, `Foto Kurang Jelas`, dan
  /// `Gagal Analisis` tidak dihitung.
  int get aiGardenPlanCount => countSuccessfulGardenPlans(aiGardenPlans);

  /// Total seluruh record proses analisis AI Garden (semua status).
  int get totalAiGardenRecordCount => aiGardenPlans.length;

  /// Jumlah record AI Garden berstatus `Gagal Analisis`.
  int get failedAiGardenPlanCount => countFailedGardenPlans(aiGardenPlans);

  /// Menghitung record AI Garden yang berhasil (Selesai + memiliki result).
  static int countSuccessfulGardenPlans(List<GardenPlanRecord> plans) =>
      plans
          .where(
            (p) =>
                p.analysisStatus == GardenAnalysisStatus.completed &&
                p.hasResult,
          )
          .length;

  /// Menghitung record AI Garden berstatus `Gagal Analisis`.
  static int countFailedGardenPlans(List<GardenPlanRecord> plans) => plans
      .where((p) => p.analysisStatus == GardenAnalysisStatus.failed)
      .length;

  /// Teks ringkas hitungan AI Garden, mis. `1 berhasil • 3 gagal analisis`.
  /// Mengembalikan `null` bila tidak ada kegagalan.
  static String? gardenFailureSummary(List<GardenPlanRecord> plans) {
    final failed = countFailedGardenPlans(plans);
    if (failed == 0) return null;
    return '${countSuccessfulGardenPlans(plans)} berhasil • $failed gagal analisis';
  }

  /// Riwayat analisis SOLASEED terbaru bila ada.
  SeedAnalysisRecord? get latestSeedAnalysis =>
      seedAnalyses.isEmpty ? null : seedAnalyses.first;

  /// Riwayat analisis SOLASOIL terbaru bila ada.
  SoilAnalysisRecord? get latestSoilAnalysis =>
      soilAnalyses.isEmpty ? null : soilAnalyses.first;

  /// Riwayat pemeriksaan SOLACARE terbaru bila ada.
  CareRecord? get latestCareRecord =>
      careRecords.isEmpty ? null : careRecords.first;

  /// Observasi cuaca aktual terakhir yang tercatat di SOLACLIMATE (tanpa simulasi).
  WeatherHistoryEntry? get latestWeatherEntry =>
      climateHistory.isEmpty ? null : climateHistory.first;

  /// Mengambil sejumlah [limit] aktivitas budidaya terbaru lintas modul.
  List<CultivationActivityItem> recentActivities([int limit = 5]) {
    if (limit <= 0 || activityLog.isEmpty) return const [];
    return activityLog.take(limit).toList(growable: false);
  }

  /// Bernilai `true` bila belum ada satu pun data aktual pada seluruh modul.
  bool get isCompletelyEmpty =>
      monitoredPlantCount == 0 &&
      harvestRecordCount == 0 &&
      totalManualSpacePlanCount == 0 &&
      totalAiGardenRecordCount == 0 &&
      seedAnalyses.isEmpty &&
      soilAnalyses.isEmpty &&
      careRecords.isEmpty &&
      climateHistory.isEmpty;

  /// Memformat status SOLASEED secara jujur menggunakan mutu visual kualitatif
  /// atau status proses tanpa mengklaim persentase daya kecambah.
  static String formatSeedStatus(SeedAnalysisRecord record) {
    final result = record.result;
    if (result == null) {
      final status = record.analysisStatus.trim();
      return status.isEmpty ? 'Menunggu Analisis' : status;
    }
    return 'Mutu Visual: ${result.visualGrade.label}';
  }

  /// Memformat status SOLASOIL secara jujur: bila `suitabilityScore == null`,
  /// selalu menampilkan `Belum Dapat Dinilai` tanpa angka buatan.
  static String formatSoilStatus(SoilAnalysisRecord record) {
    if (record.isPhotoAnalysis) {
      final category = record.photoResult?.visualCategory.trim() ?? '';
      return category.isNotEmpty ? 'Visual: $category' : record.analysisStatus;
    }
    if (!record.hasScore) {
      return SoilSuitabilityLevel.belumDapatDinilai.label;
    }
    return '${record.suitabilityLevel.label} (${record.suitabilityScore}/100)';
  }

  /// Memformat status SOLACARE berdasarkan `confidenceLevel` kualitatif atau
  /// `analysisStatus` tanpa pernah mengarang persentase kepercayaan.
  static String formatCareStatus(CareRecord record) {
    final result = record.analysisResult;
    if (result == null) {
      final status = record.analysisStatus.trim();
      return status.isEmpty ? 'Menunggu Analisis' : status;
    }

    final normalized = result.confidenceLevel.trim().toLowerCase();
    switch (normalized) {
      case 'tinggi':
        return 'Keyakinan Tinggi';
      case 'sedang':
        return 'Keyakinan Sedang';
      case 'rendah':
        return 'Keyakinan Rendah';
      default:
        final status = record.analysisStatus.trim();
        return status.isEmpty ? 'Selesai' : status;
    }
  }
}
