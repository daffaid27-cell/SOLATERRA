// Model konfigurasi input analisis ekonomi khusus AI Smart Garden Planner V2.
//
// Menggunakan ulang model inti SOLASPACE (`SpaceOperationalCostItem`,
// `SpaceInvestmentCostItem`, `SpaceSellingPriceSpec`, `SpaceMarketableYieldConfig`)
// agar terintegrasi langsung dengan `SpaceEconomicsService` tanpa duplikasi mesin hitung.

import 'package:solaterra/features/solaspace/models/space_economics_models.dart';

/// Konfigurasi ekonomi kebun yang diisi atau dikonfirmasi pengguna pada V2.
class GardenEconomicsConfig {
  final String plantName;
  final int? plantCount;
  final SpaceEconomicsInput economicsInput;

  const GardenEconomicsConfig({
    this.plantName = '',
    this.plantCount,
    this.economicsInput = const SpaceEconomicsInput(),
  });

  GardenEconomicsConfig copyWith({
    String? plantName,
    int? plantCount,
    bool clearPlantCount = false,
    SpaceEconomicsInput? economicsInput,
  }) {
    return GardenEconomicsConfig(
      plantName: plantName ?? this.plantName,
      plantCount: clearPlantCount ? null : (plantCount ?? this.plantCount),
      economicsInput: economicsInput ?? this.economicsInput,
    );
  }

  Map<String, dynamic> toJson() => {
        'plantName': plantName,
        'plantCount': plantCount,
        'economicsInput': economicsInput.toJson(),
      };

  factory GardenEconomicsConfig.fromJson(Map<String, dynamic> json) {
    final rawInput = json['economicsInput'];
    return GardenEconomicsConfig(
      plantName:
          json['plantName'] is String ? (json['plantName'] as String).trim() : '',
      plantCount: json['plantCount'] is num
          ? (json['plantCount'] as num).toInt()
          : null,
      economicsInput: rawInput is Map
          ? SpaceEconomicsInput.fromJson(Map<String, dynamic>.from(rawInput))
          : const SpaceEconomicsInput(),
    );
  }
}

/// Hasil evaluasi ekonomi kebun yang membungkus [SpaceEconomicsResult] dari
/// `SpaceEconomicsService` beserta validasi metadata harga & daftar input kurang.
class GardenEconomicsEvaluation {
  final SpaceEconomicsResult? economicsResult;
  final List<String> validationErrors;
  final List<String> missingInputs;
  final List<String> suggestedCostCategories;

  const GardenEconomicsEvaluation({
    this.economicsResult,
    this.validationErrors = const [],
    this.missingInputs = const [],
    this.suggestedCostCategories = const [],
  });

  bool get hasResult => economicsResult != null;
  bool get isCompleteForProfit =>
      economicsResult != null &&
      economicsResult!.scenarios.isNotEmpty &&
      economicsResult!.scenarios.first.netProfitIdr != null &&
      !economicsResult!.scenarios.first.isProvisionalBecausePartialCost &&
      missingInputs.isEmpty;
}
