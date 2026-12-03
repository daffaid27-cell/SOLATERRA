import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';

/// Adapter deterministik yang menghubungkan hasil AI Smart Garden Planner
/// dengan mesin perhitungan [SpaceEconomicsService] yang sudah ada di SOLASPACE.
///
/// Prinsip:
/// - TIDAK menduplikasi rumus ekonomi; seluruh perhitungan (panen layak jual,
///   pendapatan kotor, total biaya, penyusutan investasi, keuntungan bersih,
///   margin, R/C ratio, BEP volume, BEP harga) didelegasikan penuh ke
///   [SpaceEconomicsService.calculateEconomics].
/// - TIDAK pernah mengarang harga pasar atau hasil panen.
/// - Memvalidasi sumber, lokasi, dan tanggal jika harga berasal dari data eksternal.
class GardenEconomicsAdapter {
  final SpaceEconomicsService economicsService;

  const GardenEconomicsAdapter({
    this.economicsService = const SpaceEconomicsService(),
  });

  /// Memetakan kategori sistem kebun AI ke [SpaceCultivationMethod] SOLASPACE.
  SpaceCultivationMethod mapSystemCategoryToMethod(String category) {
    switch (category.trim().toLowerCase()) {
      case 'bedengan':
        return SpaceCultivationMethod.bedengan;
      case 'hidroponik_vertikal':
      case 'rak_pot':
        return SpaceCultivationMethod.rakVertical;
      case 'nft':
        return SpaceCultivationMethod.greenhouseSubstrat;
      case 'wick_system':
      case 'kombinasi':
      default:
        return SpaceCultivationMethod.polybag;
    }
  }

  /// Menyusun daftar kategori biaya relevan yang diidentifikasi dari hasil AI
  /// (tanpa mengarang angka harga apa pun).
  List<String> identifyRelevantCostCategories(GardenAnalysisResult? aiResult) {
    final categories = <String>[
      'Operasional: Benih / Bibit',
      'Operasional: Media Tanam / Substrat',
      'Operasional: Pupuk / Nutrisi',
      'Operasional: Tenaga Kerja (isi Rp0 eksplisit bila dikerjakan sendiri)',
    ];
    if (aiResult == null) return categories;

    if (aiResult.electricalNeeds.isElectricityRequired ||
        aiResult.growLightNeeds.isRequired ||
        aiResult.waterAndPumpNeeds.isPumpRequired) {
      categories.add('Operasional: Air dan Listrik');
    } else {
      categories.add('Operasional: Air (penyiraman manual)');
    }
    categories.add('Investasi: Rak, Wadah & Peralatan (dipakai multi-siklus)');
    return categories;
  }

  /// Menjalankan evaluasi ekonomi deterministik melalui [SpaceEconomicsService].
  GardenEconomicsEvaluation evaluate({
    required GardenEconomicsConfig config,
    GardenAnalysisResult? aiResult,
    double? areaSqm,
  }) {
    final suggested = identifyRelevantCostCategories(aiResult);
    final errors = <String>[];
    final missing = <String>[];

    final input = config.economicsInput;
    final plantCount = config.plantCount;
    final hasYield = input.marketableConfig.hasManualYieldInput;

    if (plantCount == null || plantCount <= 0) {
      missing.add('Jumlah tanaman (isi jumlah tanaman yang direncanakan).');
    }
    if (!hasYield) {
      missing.add(
        'Perkiraan hasil panen (isi gram/tanaman atau total kg per siklus).',
      );
    }

    final price = input.sellingPrice;
    if (price?.pricePerUnitIdr == null) {
      missing.add('Harga jual hasil panen belum dimasukkan pengguna.');
    } else if (price!.origin == SpacePriceOrigin.referenceData) {
      if ((price.sourceName ?? '').trim().isEmpty) {
        errors.add(
          'Harga jual berstatus Data Referensi Pasar wajib menyertakan nama sumber harga.',
        );
      }
      if ((price.location ?? '').trim().isEmpty) {
        errors.add(
          'Harga jual berstatus Data Referensi Pasar wajib menyertakan lokasi pasar/wilayah.',
        );
      }
      if (price.referenceDate == null) {
        errors.add(
          'Harga jual berstatus Data Referensi Pasar wajib menyertakan tanggal referensi harga.',
        );
      }
    }

    if (input.operationalCosts.isEmpty && input.investmentCosts.isEmpty) {
      missing.add(
        'Biaya operasional (benih, media, pupuk, air/listrik, tenaga kerja) atau investasi belum diisi.',
      );
    }

    if (errors.isNotEmpty) {
      return GardenEconomicsEvaluation(
        validationErrors: errors,
        missingInputs: missing,
        suggestedCostCategories: suggested,
      );
    }

    final effectiveArea = (areaSqm != null && areaSqm.isFinite && areaSqm > 0)
        ? areaSqm
        : 1.0;
    final effectivePlants = (plantCount != null && plantCount > 0) ? plantCount : 1;

    final method = mapSystemCategoryToMethod(
      aiResult?.recommendedSystem.category ?? 'rak_pot',
    );

    final syntheticPlan = SpacePlanResult(
      totalAreaSqm: effectiveArea,
      effectiveAreaSqm: effectiveArea,
      estimatedPlantCapacity: effectivePlants,
      containerCount: effectivePlants,
      bedCount: method == SpaceCultivationMethod.bedengan ? 1 : null,
      capacityStatus: SpaceValidationStatus.belumTervalidasi,
      yieldStatus: SpaceValidationStatus.belumTervalidasi,
    );

    try {
      final result = economicsService.calculateEconomics(
        method: method,
        planResult: syntheticPlan,
        input: input,
      );

      if (result.costCompleteness == SpaceCostCompleteness.partial &&
          result.missingCoreCostKeys.isNotEmpty) {
        final missingCore = result.costRequirementChecks
            .where((c) => c.status == SpaceCostCategoryStatus.missingCore)
            .map((c) => c.label)
            .join(', ');
        if (missingCore.isNotEmpty) {
          missing.add('Biaya inti belum dilengkapi: $missingCore.');
        }
      }

      return GardenEconomicsEvaluation(
        economicsResult: result,
        missingInputs: missing,
        suggestedCostCategories: suggested,
      );
    } on SpaceValidationException catch (e) {
      return GardenEconomicsEvaluation(
        validationErrors: e.errors,
        missingInputs: missing,
        suggestedCostCategories: suggested,
      );
    }
  }
}
