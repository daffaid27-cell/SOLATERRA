/// Ringkasan konteks tanaman terpantau dari SOLAGROW (read-only).
class SolalyGrowPlantBrief {
  final String name;
  final double currentHeightCm;
  final int measurementCount;

  const SolalyGrowPlantBrief({
    required this.name,
    required this.currentHeightCm,
    required this.measurementCount,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'currentHeightCm': currentHeightCm,
        'measurementCount': measurementCount,
      };
}

class SolalyGrowSummary {
  final int monitoredPlantCount;
  final int growthRecordCount;
  final List<SolalyGrowPlantBrief> recentPlants;

  const SolalyGrowSummary({
    this.monitoredPlantCount = 0,
    this.growthRecordCount = 0,
    this.recentPlants = const [],
  });

  bool get hasData => monitoredPlantCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'monitoredPlantCount': monitoredPlantCount,
          'growthRecordCount': growthRecordCount,
          'recentPlants': recentPlants.map((e) => e.toJson()).toList(),
        }
      : {'available': false};
}

class SolalyHarvestPlantBrief {
  final String plantName;
  final double totalWeightKg;
  final int harvestCount;

  const SolalyHarvestPlantBrief({
    required this.plantName,
    required this.totalWeightKg,
    required this.harvestCount,
  });

  Map<String, dynamic> toJson() => {
        'plantName': plantName,
        'totalWeightKg': totalWeightKg,
        'harvestCount': harvestCount,
      };
}

class SolalyHarvestSummary {
  final int recordCount;
  final double totalHarvestKg;
  final List<SolalyHarvestPlantBrief> byPlant;

  const SolalyHarvestSummary({
    this.recordCount = 0,
    this.totalHarvestKg = 0.0,
    this.byPlant = const [],
  });

  bool get hasData => recordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'recordCount': recordCount,
          'totalHarvestKg': totalHarvestKg,
          'byPlant': byPlant.map((e) => e.toJson()).toList(),
        }
      : {'available': false};
}

class SolalySoilSummary {
  final int recordCount;
  final String? latestCropName;
  final double? latestPh;
  final double? latestMoisturePercent;
  final String? latestTextureLabel;
  final int? latestScore;
  final String? latestSuitabilityLabel;
  final List<String> latestLimitingFactors;
  final List<String> latestRecommendations;

  const SolalySoilSummary({
    this.recordCount = 0,
    this.latestCropName,
    this.latestPh,
    this.latestMoisturePercent,
    this.latestTextureLabel,
    this.latestScore,
    this.latestSuitabilityLabel,
    this.latestLimitingFactors = const [],
    this.latestRecommendations = const [],
  });

  bool get hasData => recordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'recordCount': recordCount,
          'latestCropName': latestCropName,
          if (latestPh != null) 'latestPh': latestPh,
          if (latestMoisturePercent != null)
            'latestMoisturePercent': latestMoisturePercent,
          if (latestTextureLabel != null)
            'latestTextureLabel': latestTextureLabel,
          'latestScore': latestScore,
          'latestSuitabilityLabel': latestSuitabilityLabel,
          if (latestLimitingFactors.isNotEmpty)
            'latestLimitingFactors': latestLimitingFactors,
          if (latestRecommendations.isNotEmpty)
            'latestRecommendations': latestRecommendations,
        }
      : {'available': false};
}

class SolalyCareSummary {
  final int recordCount;
  final String? latestPlantType;
  final String? latestStatus;
  final String? latestConditionName;
  final String? latestConfidenceLabel;
  final bool? latestIsUncertain;
  final List<String> latestTreatments;

  const SolalyCareSummary({
    this.recordCount = 0,
    this.latestPlantType,
    this.latestStatus,
    this.latestConditionName,
    this.latestConfidenceLabel,
    this.latestIsUncertain,
    this.latestTreatments = const [],
  });

  bool get hasData => recordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'recordCount': recordCount,
          'latestPlantType': latestPlantType,
          'latestStatus': latestStatus,
          if (latestConditionName != null)
            'latestConditionName': latestConditionName,
          if (latestConfidenceLabel != null)
            'latestConfidenceLabel': latestConfidenceLabel,
          if (latestIsUncertain != null) 'latestIsUncertain': latestIsUncertain,
          if (latestTreatments.isNotEmpty)
            'latestTreatments': latestTreatments,
        }
      : {'available': false};
}

/// Ringkasan cuaca aktual terakhir SOLACLIMATE (tanpa koordinat GPS presisi).
class SolalyClimateSummary {
  final int recordCount;
  final String? latestLocationLabel;
  final double? latestTemperatureC;
  final int? latestHumidityPercent;
  final String? latestConditionLabel;
  final double? latestWindSpeedKmh;
  final double? latestPrecipitationMm;
  final String? latestDateKey;

  const SolalyClimateSummary({
    this.recordCount = 0,
    this.latestLocationLabel,
    this.latestTemperatureC,
    this.latestHumidityPercent,
    this.latestConditionLabel,
    this.latestWindSpeedKmh,
    this.latestPrecipitationMm,
    this.latestDateKey,
  });

  bool get hasData => recordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'recordCount': recordCount,
          'latestLocationLabel': latestLocationLabel,
          'latestTemperatureC': latestTemperatureC,
          'latestHumidityPercent': latestHumidityPercent,
          'latestConditionLabel': latestConditionLabel,
          'latestWindSpeedKmh': latestWindSpeedKmh,
          if (latestPrecipitationMm != null)
            'latestPrecipitationMm': latestPrecipitationMm,
          'latestDateKey': latestDateKey,
        }
      : {'available': false};
}

class SolalySpaceManualPlanBrief {
  final String title;
  final String cropName;
  final String methodName;
  final int? estimatedCapacity;
  final double? effectiveAreaSqm;
  final String? economicsReliability;
  final double? baseOperationalCostIdr;

  const SolalySpaceManualPlanBrief({
    required this.title,
    required this.cropName,
    required this.methodName,
    this.estimatedCapacity,
    this.effectiveAreaSqm,
    this.economicsReliability,
    this.baseOperationalCostIdr,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'cropName': cropName,
        'methodName': methodName,
        if (estimatedCapacity != null) 'estimatedCapacity': estimatedCapacity,
        if (effectiveAreaSqm != null) 'effectiveAreaSqm': effectiveAreaSqm,
        if (economicsReliability != null)
          'economicsReliability': economicsReliability,
        if (baseOperationalCostIdr != null)
          'baseOperationalCostIdr': baseOperationalCostIdr,
      };
}

class SolalySpaceManualSummary {
  final int activeCount;
  final int archivedCount;
  final int totalCount;
  final List<SolalySpaceManualPlanBrief> recentActivePlans;

  const SolalySpaceManualSummary({
    this.activeCount = 0,
    this.archivedCount = 0,
    this.totalCount = 0,
    this.recentActivePlans = const [],
  });

  bool get hasData => totalCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'activeCount': activeCount,
          'archivedCount': archivedCount,
          'totalCount': totalCount,
          'recentActivePlans':
              recentActivePlans.map((e) => e.toJson()).toList(),
        }
      : {'available': false};
}

class SolalyAiGardenPlanBrief {
  final String title;
  final String locationDisplay;
  final String? recommendedSystemName;
  final List<String> suitablePlants;

  const SolalyAiGardenPlanBrief({
    required this.title,
    required this.locationDisplay,
    this.recommendedSystemName,
    this.suitablePlants = const [],
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'locationDisplay': locationDisplay,
        if (recommendedSystemName != null)
          'recommendedSystemName': recommendedSystemName,
        if (suitablePlants.isNotEmpty) 'suitablePlants': suitablePlants,
      };
}

class SolalySpaceAiGardenSummary {
  final int successfulCount;
  final int failedCount;
  final int totalRecordCount;
  final List<SolalyAiGardenPlanBrief> recentSuccessfulPlans;

  const SolalySpaceAiGardenSummary({
    this.successfulCount = 0,
    this.failedCount = 0,
    this.totalRecordCount = 0,
    this.recentSuccessfulPlans = const [],
  });

  bool get hasData => totalRecordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'successfulCount': successfulCount,
          'failedCount': failedCount,
          'totalRecordCount': totalRecordCount,
          'recentSuccessfulPlans':
              recentSuccessfulPlans.map((e) => e.toJson()).toList(),
        }
      : {'available': false};
}

/// Ringkasan hasil evaluasi visual benih/bibit SOLASEED (read-only, tanpa imagePath/EXIF/GPS).
class SolalySeedSummary {
  final int recordCount;
  final String? latestPlantType;
  final String? latestSampleTypeLabel;
  final String? latestStatus;
  final String? latestVisualGrade;
  final List<String> latestObservations;
  final List<String> latestRecommendations;
  final List<String> latestLimitations;

  const SolalySeedSummary({
    this.recordCount = 0,
    this.latestPlantType,
    this.latestSampleTypeLabel,
    this.latestStatus,
    this.latestVisualGrade,
    this.latestObservations = const [],
    this.latestRecommendations = const [],
    this.latestLimitations = const [],
  });

  bool get isAvailable => true;
  bool get hasData => recordCount > 0;

  Map<String, dynamic> toJson() => hasData
      ? {
          'available': true,
          'recordCount': recordCount,
          'latestPlantType': latestPlantType,
          'latestSampleTypeLabel': latestSampleTypeLabel,
          'latestStatus': latestStatus,
          if (latestVisualGrade != null) 'latestVisualGrade': latestVisualGrade,
          if (latestObservations.isNotEmpty)
            'latestObservations': latestObservations,
          if (latestRecommendations.isNotEmpty)
            'latestRecommendations': latestRecommendations,
          if (latestLimitations.isNotEmpty)
            'latestLimitations': latestLimitations,
        }
      : {
          'available': true,
          'hasData': false,
          'note':
              'Belum ada riwayat analisis benih atau bibit pada modul SOLASEED.',
        };
}

/// Konteks ringkas seluruh modul SOLATERRA untuk digunakan oleh AI dan fallback lokal.
///
/// Tidak pernah memuat koordinat GPS, path file lokal (`imagePath`), maupun data biner foto.
class SolalyContext {
  final DateTime generatedAt;
  final bool isCompletelyEmpty;
  final SolalyGrowSummary solagrow;
  final SolalyHarvestSummary solaharvest;
  final SolalySoilSummary solasoil;
  final SolalyCareSummary solacare;
  final SolalyClimateSummary solaclimate;
  final SolalySpaceManualSummary solaspaceManual;
  final SolalySpaceAiGardenSummary solaspaceAiGarden;
  final SolalySeedSummary solaseed;
  final Map<String, dynamic>? focusedSpacePlan;

  const SolalyContext({
    required this.generatedAt,
    required this.isCompletelyEmpty,
    this.solagrow = const SolalyGrowSummary(),
    this.solaharvest = const SolalyHarvestSummary(),
    this.solasoil = const SolalySoilSummary(),
    this.solacare = const SolalyCareSummary(),
    this.solaclimate = const SolalyClimateSummary(),
    this.solaspaceManual = const SolalySpaceManualSummary(),
    this.solaspaceAiGarden = const SolalySpaceAiGardenSummary(),
    this.solaseed = const SolalySeedSummary(),
    this.focusedSpacePlan,
  });

  factory SolalyContext.empty({DateTime? generatedAt}) => SolalyContext(
        generatedAt: generatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        isCompletelyEmpty: true,
      );

  SolalyContext withFocusedSpacePlan(Map<String, dynamic>? focusedPlan) {
    if (focusedPlan == null || focusedPlan.isEmpty) return this;
    return SolalyContext(
      generatedAt: generatedAt,
      isCompletelyEmpty: isCompletelyEmpty,
      solagrow: solagrow,
      solaharvest: solaharvest,
      solasoil: solasoil,
      solacare: solacare,
      solaclimate: solaclimate,
      solaspaceManual: solaspaceManual,
      solaspaceAiGarden: solaspaceAiGarden,
      solaseed: solaseed,
      focusedSpacePlan: Map<String, dynamic>.unmodifiable(focusedPlan),
    );
  }

  /// Mengonversi konteks menjadi objek JSON ringkas untuk dikirim ke `/solaly-chat`.
  ///
  /// Mengembalikan `null` bila seluruh modul kosong dan tidak ada rencana terfokus.
  Map<String, dynamic>? toModuleContextJson() {
    final hasFocus = focusedSpacePlan != null && focusedSpacePlan!.isNotEmpty;
    if (isCompletelyEmpty && !hasFocus) return null;
    return {
      if (hasFocus) 'focusedSpacePlan': focusedSpacePlan,
      if (!isCompletelyEmpty) ...{
        'solagrow': solagrow.toJson(),
        'solaharvest': solaharvest.toJson(),
        'solasoil': solasoil.toJson(),
        'solacare': solacare.toJson(),
        'solaclimate': solaclimate.toJson(),
        'solaspaceManual': solaspaceManual.toJson(),
        'solaspaceAiGarden': solaspaceAiGarden.toJson(),
        'solaseed': solaseed.toJson(),
      },
    };
  }
}
