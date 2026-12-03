import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';

/// Pembentuk konteks ringkas lintas modul SOLATERRA untuk SOLALY secara read-only.
///
/// Memanfaatkan [SolainsightAggregatorService] dan [DashboardSnapshot] tanpa
/// menduplikasi parser penyimpanan, tanpa mengirim koordinat GPS, dan tanpa
/// menyertakan path file foto lokal (`imagePath`) maupun data biner.
class SolalyContextBuilder {
  static const int maxRecentPlants = 5;
  static const int maxHarvestPlants = 5;
  static const int maxRecentPlans = 3;
  static const int maxAdviceItems = 3;

  final SolainsightAggregatorService _aggregator;

  SolalyContextBuilder({SolainsightAggregatorService? aggregatorService})
      : _aggregator = aggregatorService ?? SolainsightAggregatorService();

  /// Membaca seluruh modul secara read-only dan menyusun [SolalyContext].
  Future<SolalyContext> buildContext() async {
    final snapshot = await _aggregator.loadSnapshot();
    return buildFromSnapshot(snapshot);
  }

  /// Mengonversi [DashboardSnapshot] menjadi [SolalyContext] yang ringkas dan aman.
  SolalyContext buildFromSnapshot(DashboardSnapshot snapshot) {
    final growSummary = SolalyGrowSummary(
      monitoredPlantCount: snapshot.monitoredPlantCount,
      growthRecordCount: snapshot.growthRecordCount,
      recentPlants: snapshot.growHarvest.monitoredPlants
          .take(maxRecentPlants)
          .map(
            (p) => SolalyGrowPlantBrief(
              name: p.name,
              currentHeightCm: p.currentHeightCm,
              measurementCount: p.history.length,
            ),
          )
          .toList(growable: false),
    );

    final harvestSummary = SolalyHarvestSummary(
      recordCount: snapshot.harvestRecordCount,
      totalHarvestKg: snapshot.totalHarvestKg,
      byPlant: snapshot.harvestByPlant
          .take(maxHarvestPlants)
          .map(
            (h) => SolalyHarvestPlantBrief(
              plantName: h.plantName,
              totalWeightKg: h.totalWeightKg,
              harvestCount: h.harvestCount,
            ),
          )
          .toList(growable: false),
    );

    final latestSoil = snapshot.latestSoilAnalysis;
    final soilSummary = SolalySoilSummary(
      recordCount: snapshot.soilAnalyses.length,
      latestCropName: latestSoil == null
          ? null
          : (latestSoil.isPhotoAnalysis
                ? 'Analisis Visual Foto Tanah'
                : latestSoil.cropId.displayName),
      latestPh: latestSoil?.isPhotoAnalysis == true
          ? null
          : latestSoil?.input.soilPh,
      latestMoisturePercent: latestSoil?.isPhotoAnalysis == true
          ? null
          : latestSoil?.input.soilMoisturePercent,
      latestTextureLabel: latestSoil?.isPhotoAnalysis == true
          ? latestSoil?.photoResult?.estimatedTexture
          : latestSoil?.input.soilTexture?.label,
      latestScore: latestSoil?.isPhotoAnalysis == true
          ? null
          : latestSoil?.suitabilityScore,
      latestSuitabilityLabel: latestSoil != null
          ? DashboardSnapshot.formatSoilStatus(latestSoil)
          : null,
      latestLimitingFactors:
          latestSoil?.limitingFactors.take(maxAdviceItems).toList(growable: false) ??
              const [],
      latestRecommendations:
          latestSoil?.recommendations.take(maxAdviceItems).toList(growable: false) ??
              const [],
    );

    final latestCare = snapshot.latestCareRecord;
    final careSummary = SolalyCareSummary(
      recordCount: snapshot.careRecords.length,
      latestPlantType: latestCare?.plantType,
      latestStatus: latestCare?.analysisStatus,
      latestConditionName: latestCare?.analysisResult?.conditionName,
      latestConfidenceLabel: latestCare != null
          ? DashboardSnapshot.formatCareStatus(latestCare)
          : null,
      latestIsUncertain: latestCare?.analysisResult?.isUncertain,
      latestTreatments: latestCare?.analysisResult?.treatments
              .take(maxAdviceItems)
              .toList(growable: false) ??
          const [],
    );

    final latestWeather = snapshot.latestWeatherEntry;
    final climateSummary = SolalyClimateSummary(
      recordCount: snapshot.climateHistory.length,
      latestLocationLabel: latestWeather?.locationLabel,
      latestTemperatureC: latestWeather?.temperatureC,
      latestHumidityPercent: latestWeather?.humidityPercent,
      latestConditionLabel: latestWeather?.conditionLabel,
      latestWindSpeedKmh: latestWeather?.windSpeedKmh,
      latestPrecipitationMm: latestWeather?.precipitationMm,
      latestDateKey: latestWeather?.dateKey,
    );

    final activeManualPlans = snapshot.manualSpacePlans
        .where((p) => p.isActivePlan)
        .take(maxRecentPlans)
        .map(
          (p) => SolalySpaceManualPlanBrief(
            title: p.title,
            cropName: p.cropId.displayName,
            methodName: p.method.displayName,
            estimatedCapacity: p.result?.estimatedPlantCapacity,
            effectiveAreaSqm: p.result?.effectiveAreaSqm,
            economicsReliability: p.economicsResult?.reliabilityStatus.label,
            baseOperationalCostIdr:
                p.economicsResult?.baseOperationalCostPerCycleIdr,
          ),
        )
        .toList(growable: false);

    final spaceManualSummary = SolalySpaceManualSummary(
      activeCount: snapshot.activeManualSpacePlanCount,
      archivedCount: snapshot.archivedManualSpacePlanCount,
      totalCount: snapshot.totalManualSpacePlanCount,
      recentActivePlans: activeManualPlans,
    );

    final successfulAiPlans = snapshot.aiGardenPlans
        .where(
          (p) =>
              p.analysisStatus == GardenAnalysisStatus.completed &&
              p.hasResult,
        )
        .take(maxRecentPlans)
        .map(
          (p) => SolalyAiGardenPlanBrief(
            title: p.title,
            locationDisplay: p.effectiveLocationDisplayName,
            recommendedSystemName: p.result?.recommendedSystem.name,
            suitablePlants: p.result?.suitablePlants
                    .take(maxAdviceItems)
                    .map((s) => s.name)
                    .toList(growable: false) ??
                const [],
          ),
        )
        .toList(growable: false);

    final spaceAiSummary = SolalySpaceAiGardenSummary(
      successfulCount: snapshot.aiGardenPlanCount,
      failedCount: snapshot.failedAiGardenPlanCount,
      totalRecordCount: snapshot.totalAiGardenRecordCount,
      recentSuccessfulPlans: successfulAiPlans,
    );

    final latestSeed = snapshot.latestSeedAnalysis;
    final seedSummary = SolalySeedSummary(
      recordCount: snapshot.seedAnalyses.length,
      latestPlantType: latestSeed?.plantType,
      latestSampleTypeLabel: latestSeed?.sampleType.displayName,
      latestStatus: latestSeed?.analysisStatus,
      latestVisualGrade: latestSeed?.result?.visualGrade.label,
      latestObservations: latestSeed?.result?.visualObservations
              .take(maxAdviceItems)
              .toList(growable: false) ??
          const [],
      latestRecommendations: latestSeed?.result?.recommendations
              .take(maxAdviceItems)
              .toList(growable: false) ??
          const [],
      latestLimitations: latestSeed?.result?.limitations
              .take(maxAdviceItems)
              .toList(growable: false) ??
          const [],
    );

    return SolalyContext(
      generatedAt: snapshot.loadedAt,
      isCompletelyEmpty: snapshot.isCompletelyEmpty,
      solagrow: growSummary,
      solaharvest: harvestSummary,
      solasoil: soilSummary,
      solacare: careSummary,
      solaclimate: climateSummary,
      solaspaceManual: spaceManualSummary,
      solaspaceAiGarden: spaceAiSummary,
      solaseed: seedSummary,
    );
  }

  /// Menyusun konteks ringkas dari satu rencana SOLASPACE Manual tanpa mengarang nilai kosong.
  static Map<String, dynamic>? buildManualPlanFocusContext(
    SpacePlanRecord record,
  ) {
    final result = record.result;
    if (result == null) return null;

    final map = <String, dynamic>{
      'source': 'SOLASPACE Manual',
      'title': record.title,
      'cropName': record.cropId.displayName,
      'scientificName': record.cropId.scientificName,
      'method': record.method.displayName,
      'dimensionsCm':
          '${record.dimensions.lengthCm.toStringAsFixed(0)}x${record.dimensions.widthCm.toStringAsFixed(0)}',
      'effectiveAreaSqm': result.effectiveAreaSqm,
      'estimatedPlantCapacity': result.estimatedPlantCapacity,
    };

    final site = record.siteCondition;
    if (site != null && site.isNotEmpty) {
      map['locationCondition'] = {
        if (site.locationType != null)
          'locationType': site.locationType!.displayName,
        if (site.lightCondition != null)
          'lightCondition': site.lightCondition!.displayName,
        if (site.powerAvailability != null)
          'powerAvailability': site.powerAvailability!.displayName,
        if (site.waterAvailability != null)
          'waterAvailability': site.waterAvailability!.displayName,
      };
    }

    if (result.estimatedYieldMinGram != null &&
        result.estimatedYieldMaxGram != null) {
      map['estimatedYieldGramRange'] =
          '${result.estimatedYieldMinGram!.toStringAsFixed(0)}–${result.estimatedYieldMaxGram!.toStringAsFixed(0)}';
    }

    if (result.warnings.isNotEmpty) {
      map['warnings'] = result.warnings.take(3).toList(growable: false);
    }

    final econ = record.economicsResult;
    if (econ != null) {
      map['economics'] = {
        'reliability': econ.reliabilityStatus.label,
        'baseOperationalCostPerCycleIdr': econ.baseOperationalCostPerCycleIdr,
        'allocatedInitialCapitalIdr':
            econ.investmentSummary.totalAllocatedInitialCapitalIdr,
      };
    }

    return map;
  }

  /// Menyusun konteks ringkas dari hasil SOLASPACE AI Garden yang sudah selesai dan valid.
  /// Mengembalikan `null` jika analisis gagal, belum selesai, atau tidak punya result.
  static Map<String, dynamic>? buildAiGardenFocusContext(
    GardenPlanRecord record,
  ) {
    final result = record.result;
    if (record.analysisStatus != GardenAnalysisStatus.completed ||
        result == null) {
      return null;
    }

    final map = <String, dynamic>{
      'source': 'SOLASPACE AI Garden',
      'title': record.title,
      'locationType': record.effectiveLocationDisplayName,
      'isPhotoSufficient': result.isPhotoSufficient,
      'recommendedSystem': result.recommendedSystem.name,
      'systemCategory': result.recommendedSystem.category,
      'suitabilityReason': result.recommendedSystem.suitabilityReason,
    };

    final dim = record.effectiveDimensionEstimation;
    if (dim != null) {
      final len = dim.lengthRange.representativeM;
      final wid = dim.widthRange.representativeM;
      if (len != null && wid != null) {
        map['estimatedDimensionsM'] =
            '${len.toStringAsFixed(1)}x${wid.toStringAsFixed(1)}';
      }
    }

    if (result.suitablePlants.isNotEmpty) {
      map['suitablePlants'] = result.suitablePlants
          .map((p) => p.name)
          .toList(growable: false);
    }

    if (result.rackAndContainerNeeds.summary.trim().isNotEmpty) {
      map['rackAndContainerSummary'] = result.rackAndContainerNeeds.summary;
    }
    map['electricityRequired'] = result.electricalNeeds.isElectricityRequired;
    map['electricitySummary'] = result.electricalNeeds.summary;
    map['pumpRequired'] = result.waterAndPumpNeeds.isPumpRequired;
    map['irrigationType'] = result.waterAndPumpNeeds.irrigationType;

    return map;
  }
}
