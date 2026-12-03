import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Tingkat risiko peringatan cuaca ekstrem.
enum AlertRiskLevel {
  rendah('Rendah'),
  sedang('Sedang'),
  tinggi('Tinggi');

  final String label;

  const AlertRiskLevel(this.label);

  int get weight {
    switch (this) {
      case AlertRiskLevel.rendah:
        return 1;
      case AlertRiskLevel.sedang:
        return 2;
      case AlertRiskLevel.tinggi:
        return 3;
    }
  }
}

/// Kategori peringatan cuaca utama (memisahkan hujan sedang, hujan lebat, dan badai petir).
enum WeatherAlertCategory {
  hujanLebat('Hujan Lebat'),
  hujanSedang('Hujan Sedang'),
  badaiPetir('Badai Petir'),
  suhuEkstrem('Suhu Ekstrem'),
  kelembapanTinggi('Kelembapan Tinggi'),
  anginKencang('Angin Kencang');

  final String label;

  const WeatherAlertCategory(this.label);
}

/// Sumber dasar waktu peringatan atau analisis.
enum WeatherDataBasis {
  aktual('Data Aktual'),
  prakiraan('Prakiraan'),
  aktualDanPrakiraan('Aktual & Prakiraan');

  final String label;

  const WeatherDataBasis(this.label);
}

/// Peringatan kondisi cuaca berisiko untuk budidaya pertanian.
class WeatherAlert {
  final String id;
  final WeatherAlertCategory category;
  final AlertRiskLevel riskLevel;
  final WeatherDataBasis dataBasis;
  final String title;
  final String reason;
  final String metricSummary;

  const WeatherAlert({
    required this.id,
    required this.category,
    required this.riskLevel,
    required this.dataBasis,
    required this.title,
    required this.reason,
    required this.metricSummary,
  });
}

/// Status dampak cuaca terhadap komoditas Solanaceae pilihan pengguna.
enum CropImpactStatus {
  kondusif('Kondusif'),
  perluPerhatian('Perlu Perhatian'),
  berisiko('Berisiko');

  final String label;

  const CropImpactStatus(this.label);

  int get severityRank {
    switch (this) {
      case CropImpactStatus.kondusif:
        return 0;
      case CropImpactStatus.perluPerhatian:
        return 1;
      case CropImpactStatus.berisiko:
        return 2;
    }
  }
}

/// Penjelasan faktor cuaca penyebab status dampak komoditas.
class CropWeatherFactor {
  final String parameterName;
  final String observedValue;
  final String optimalRange;
  final CropImpactStatus impactStatus;
  final WeatherDataBasis dataBasis;
  final String explanation;

  const CropWeatherFactor({
    required this.parameterName,
    required this.observedValue,
    required this.optimalRange,
    required this.impactStatus,
    required this.dataBasis,
    required this.explanation,
  });
}

/// Hasil analisis dampak cuaca spesifik untuk satu komoditas Solanaceae.
class CropImpactAnalysis {
  final SpaceCropId cropId;
  final String cropName;
  final String scientificName;
  final CropImpactStatus overallStatus;
  final CropImpactStatus actualStatus;
  final CropImpactStatus forecastStatus;
  final String summary;
  final String forecastSummary;
  final String precautionNote;
  final List<CropWeatherFactor> causingFactors;
  final String literatureThresholdNote;
  final String meteorologyStandardNote;
  final String heuristicThresholdNote;
  final String thresholdBasis;
  final List<AgronomyReference> references;

  const CropImpactAnalysis({
    required this.cropId,
    required this.cropName,
    required this.scientificName,
    required this.overallStatus,
    required this.actualStatus,
    required this.forecastStatus,
    required this.summary,
    required this.forecastSummary,
    required this.precautionNote,
    required this.causingFactors,
    required this.literatureThresholdNote,
    required this.meteorologyStandardNote,
    required this.heuristicThresholdNote,
    required this.thresholdBasis,
    required this.references,
  });
}

/// Kategori aktivitas Smart Farming Recommendation.
enum RecommendationCategory {
  penyiraman('Pengaturan Penyiraman'),
  pemupukan('Waktu Pemupukan'),
  pemantauanHamaPenyakit('Pemantauan Hama & Penyakit'),
  perlindunganCuaca('Perlindungan Hujan & Panas Ekstrem'),
  pemeliharaan('Aktivitas Pemeliharaan'),
  aktivitasDitunda('Aktivitas yang Sebaiknya Ditunda');

  final String label;

  const RecommendationCategory(this.label);
}

/// Tingkat prioritas pelaksanaan rekomendasi budidaya.
enum RecommendationPriority {
  tinggi('Prioritas Tinggi'),
  sedang('Prioritas Sedang'),
  rendah('Prioritas Rendah');

  final String label;

  const RecommendationPriority(this.label);

  int get rank {
    switch (this) {
      case RecommendationPriority.tinggi:
        return 0;
      case RecommendationPriority.sedang:
        return 1;
      case RecommendationPriority.rendah:
        return 2;
    }
  }
}

/// Rekomendasi aktivitas budidaya pintar berbasis cuaca aktual, prakiraan, lokasi, dan komoditas.
class SmartFarmingRecommendation {
  final RecommendationCategory category;
  final RecommendationPriority priority;
  final WeatherDataBasis dataBasis;
  final String title;
  final String action;
  final String reason;
  final String suggestedTiming;

  const SmartFarmingRecommendation({
    required this.category,
    required this.priority,
    required this.dataBasis,
    required this.title,
    required this.action,
    required this.reason,
    required this.suggestedTiming,
  });
}

/// Bundel lengkap hasil analisis SOLACLIMATE atau alasan ketidaktersediaan data.
class ClimateInsightBundle {
  final bool isAvailable;
  final String? unavailableReason;
  final List<WeatherAlert> alerts;
  final CropImpactAnalysis? cropImpact;
  final List<SmartFarmingRecommendation> recommendations;

  const ClimateInsightBundle._({
    required this.isAvailable,
    this.unavailableReason,
    this.alerts = const [],
    this.cropImpact,
    this.recommendations = const [],
  });

  factory ClimateInsightBundle.available({
    required List<WeatherAlert> alerts,
    required CropImpactAnalysis cropImpact,
    required List<SmartFarmingRecommendation> recommendations,
  }) {
    return ClimateInsightBundle._(
      isAvailable: true,
      alerts: alerts,
      cropImpact: cropImpact,
      recommendations: recommendations,
    );
  }

  factory ClimateInsightBundle.unavailable(String reason) {
    return ClimateInsightBundle._(
      isAvailable: false,
      unavailableReason: reason,
    );
  }
}
