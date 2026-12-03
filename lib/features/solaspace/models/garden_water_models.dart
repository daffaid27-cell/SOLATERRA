// Model deterministik untuk Analisis Kebutuhan Air & Pompa (AI Smart Garden Planner V2).
//
// Tidak mengarang kebutuhan air tanaman atau debit titik distribusi.
// Membedakan debit per titik vs debit total, mempertimbangkan kehilangan
// tekanan pipa, serta tidak memaksa pompa untuk metode yang tidak membutuhkannya.

/// Input perhitungan air dan pompa yang dikonfirmasi pengguna.
class GardenWaterCalculationInput {
  final String cultivationSystemCategory;
  final bool usePumpedIrrigation;
  final int? plantCount;

  /// Kebutuhan air per tanaman dalam liter/hari (opsional, jangan dikarang).
  final double? waterPerPlantLitersPerDay;

  /// Alternatif: kebutuhan air total per sistem dalam liter/hari (opsional).
  final double? systemDailyWaterLiters;

  /// Hari cadangan reservoir (asumsi operasional yang dapat diubah pengguna).
  final double reservoirBufferDays;

  /// Jumlah titik distribusi (dripper / gully / saluran).
  final int? distributionPoints;

  /// Debit per titik distribusi dalam L/jam (opsional).
  final double? flowRatePerPointLph;

  /// Panjang total jalur pipa distribusi dalam meter (opsional).
  final double? pipeLengthM;

  /// Perbedaan ketinggian vertikal dari permukaan reservoir ke titik tertinggi (m).
  final double? elevationHeightM;

  /// Diameter dalam pipa dalam milimeter (mm).
  final double? pipeDiameterMm;

  /// Spesifikasi pompa yang sudah dimiliki/direncanakan pengguna (opsional).
  final double? pumpSpecMaxFlowLph;
  final double? pumpSpecMaxHeadM;

  const GardenWaterCalculationInput({
    this.cultivationSystemCategory = 'rak_pot',
    this.usePumpedIrrigation = false,
    this.plantCount,
    this.waterPerPlantLitersPerDay,
    this.systemDailyWaterLiters,
    this.reservoirBufferDays = 3.0,
    this.distributionPoints,
    this.flowRatePerPointLph,
    this.pipeLengthM,
    this.elevationHeightM,
    this.pipeDiameterMm,
    this.pumpSpecMaxFlowLph,
    this.pumpSpecMaxHeadM,
  });

  GardenWaterCalculationInput copyWith({
    String? cultivationSystemCategory,
    bool? usePumpedIrrigation,
    int? plantCount,
    bool clearPlantCount = false,
    double? waterPerPlantLitersPerDay,
    bool clearWaterPerPlant = false,
    double? systemDailyWaterLiters,
    bool clearSystemDailyWater = false,
    double? reservoirBufferDays,
    int? distributionPoints,
    bool clearDistributionPoints = false,
    double? flowRatePerPointLph,
    bool clearFlowRatePerPoint = false,
    double? pipeLengthM,
    bool clearPipeLength = false,
    double? elevationHeightM,
    bool clearElevationHeight = false,
    double? pipeDiameterMm,
    bool clearPipeDiameter = false,
    double? pumpSpecMaxFlowLph,
    bool clearPumpMaxFlow = false,
    double? pumpSpecMaxHeadM,
    bool clearPumpMaxHead = false,
  }) {
    return GardenWaterCalculationInput(
      cultivationSystemCategory:
          cultivationSystemCategory ?? this.cultivationSystemCategory,
      usePumpedIrrigation: usePumpedIrrigation ?? this.usePumpedIrrigation,
      plantCount: clearPlantCount ? null : (plantCount ?? this.plantCount),
      waterPerPlantLitersPerDay: clearWaterPerPlant
          ? null
          : (waterPerPlantLitersPerDay ?? this.waterPerPlantLitersPerDay),
      systemDailyWaterLiters: clearSystemDailyWater
          ? null
          : (systemDailyWaterLiters ?? this.systemDailyWaterLiters),
      reservoirBufferDays: reservoirBufferDays ?? this.reservoirBufferDays,
      distributionPoints: clearDistributionPoints
          ? null
          : (distributionPoints ?? this.distributionPoints),
      flowRatePerPointLph: clearFlowRatePerPoint
          ? null
          : (flowRatePerPointLph ?? this.flowRatePerPointLph),
      pipeLengthM: clearPipeLength ? null : (pipeLengthM ?? this.pipeLengthM),
      elevationHeightM: clearElevationHeight
          ? null
          : (elevationHeightM ?? this.elevationHeightM),
      pipeDiameterMm:
          clearPipeDiameter ? null : (pipeDiameterMm ?? this.pipeDiameterMm),
      pumpSpecMaxFlowLph: clearPumpMaxFlow
          ? null
          : (pumpSpecMaxFlowLph ?? this.pumpSpecMaxFlowLph),
      pumpSpecMaxHeadM: clearPumpMaxHead
          ? null
          : (pumpSpecMaxHeadM ?? this.pumpSpecMaxHeadM),
    );
  }

  Map<String, dynamic> toJson() => {
        'cultivationSystemCategory': cultivationSystemCategory,
        'usePumpedIrrigation': usePumpedIrrigation,
        'plantCount': plantCount,
        'waterPerPlantLitersPerDay': waterPerPlantLitersPerDay,
        'systemDailyWaterLiters': systemDailyWaterLiters,
        'reservoirBufferDays': reservoirBufferDays,
        'distributionPoints': distributionPoints,
        'flowRatePerPointLph': flowRatePerPointLph,
        'pipeLengthM': pipeLengthM,
        'elevationHeightM': elevationHeightM,
        'pipeDiameterMm': pipeDiameterMm,
        'pumpSpecMaxFlowLph': pumpSpecMaxFlowLph,
        'pumpSpecMaxHeadM': pumpSpecMaxHeadM,
      };

  factory GardenWaterCalculationInput.fromJson(Map<String, dynamic> json) {
    double? numOrNull(dynamic raw) =>
        raw is num && raw.isFinite ? raw.toDouble() : null;
    return GardenWaterCalculationInput(
      cultivationSystemCategory:
          json['cultivationSystemCategory'] is String
              ? (json['cultivationSystemCategory'] as String)
              : 'rak_pot',
      usePumpedIrrigation: json['usePumpedIrrigation'] == true,
      plantCount:
          json['plantCount'] is num ? (json['plantCount'] as num).toInt() : null,
      waterPerPlantLitersPerDay: numOrNull(json['waterPerPlantLitersPerDay']),
      systemDailyWaterLiters: numOrNull(json['systemDailyWaterLiters']),
      reservoirBufferDays: numOrNull(json['reservoirBufferDays']) ?? 3.0,
      distributionPoints: json['distributionPoints'] is num
          ? (json['distributionPoints'] as num).toInt()
          : null,
      flowRatePerPointLph: numOrNull(json['flowRatePerPointLph']),
      pipeLengthM: numOrNull(json['pipeLengthM']),
      elevationHeightM: numOrNull(json['elevationHeightM']),
      pipeDiameterMm: numOrNull(json['pipeDiameterMm']),
      pumpSpecMaxFlowLph: numOrNull(json['pumpSpecMaxFlowLph']),
      pumpSpecMaxHeadM: numOrNull(json['pumpSpecMaxHeadM']),
    );
  }
}

/// Hasil perhitungan deterministik kebutuhan air, reservoir, debit, head, dan pompa.
class GardenWaterCalculationResult {
  final bool isPumpRequired;
  final String irrigationModeNote;
  final double? dailyWaterLiters;
  final double? recommendedReservoirLiters;
  final double? flowPerPointLph;
  final double? totalSystemFlowLph;
  final double? staticHeadM;
  final double? estimatedFrictionAndFittingLossM;
  final double? estimatedTotalDynamicHeadM;
  final double? recommendedPumpFlowMinLph;
  final double? recommendedPumpFlowMaxLph;
  final double? recommendedPumpHeadMinM;
  final double? recommendedPumpHeadMaxM;
  final String? existingPumpCheckNote;
  final List<String> validationErrors;
  final List<String> missingInputs;
  final List<String> limitations;
  final List<String> formulas;

  const GardenWaterCalculationResult({
    required this.isPumpRequired,
    required this.irrigationModeNote,
    this.dailyWaterLiters,
    this.recommendedReservoirLiters,
    this.flowPerPointLph,
    this.totalSystemFlowLph,
    this.staticHeadM,
    this.estimatedFrictionAndFittingLossM,
    this.estimatedTotalDynamicHeadM,
    this.recommendedPumpFlowMinLph,
    this.recommendedPumpFlowMaxLph,
    this.recommendedPumpHeadMinM,
    this.recommendedPumpHeadMaxM,
    this.existingPumpCheckNote,
    this.validationErrors = const [],
    this.missingInputs = const [],
    this.limitations = const [],
    this.formulas = const [],
  });

  bool get hasPumpRange =>
      recommendedPumpFlowMinLph != null &&
      recommendedPumpFlowMaxLph != null &&
      recommendedPumpHeadMinM != null &&
      recommendedPumpHeadMaxM != null;
}
