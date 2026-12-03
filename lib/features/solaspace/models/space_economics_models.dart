import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Kategori biaya operasional / variabel dalam satu siklus budidaya SOLASPACE.
enum SpaceOperationalCostCategory {
  seedOrSeedling,
  growingMedia,
  fertilizer,
  pestControl,
  waterAndElectricity,
  labor,
  packaging,
  transportAndSelling,
  disposableContainer,
  structureRental,
  otherOperational;

  String get displayName {
    switch (this) {
      case SpaceOperationalCostCategory.seedOrSeedling:
        return 'Benih / Bibit';
      case SpaceOperationalCostCategory.growingMedia:
        return 'Media Tanam';
      case SpaceOperationalCostCategory.fertilizer:
        return 'Pupuk / Nutrisi';
      case SpaceOperationalCostCategory.pestControl:
        return 'Pestisida / Pengendalian Hama';
      case SpaceOperationalCostCategory.waterAndElectricity:
        return 'Air dan Listrik';
      case SpaceOperationalCostCategory.labor:
        return 'Tenaga Kerja';
      case SpaceOperationalCostCategory.packaging:
        return 'Kemasan';
      case SpaceOperationalCostCategory.transportAndSelling:
        return 'Transportasi & Biaya Penjualan';
      case SpaceOperationalCostCategory.disposableContainer:
        return 'Wadah Sekali Pakai (Polibag Habis Pakai)';
      case SpaceOperationalCostCategory.structureRental:
        return 'Sewa Greenhouse / Naungan / Struktur';
      case SpaceOperationalCostCategory.otherOperational:
        return 'Biaya Operasional Lainnya';
    }
  }

  static SpaceOperationalCostCategory fromKey(Object? raw) {
    if (raw == null) return SpaceOperationalCostCategory.otherOperational;
    final key = raw.toString();
    for (final value in SpaceOperationalCostCategory.values) {
      if (value.name == key) return value;
    }
    return SpaceOperationalCostCategory.otherOperational;
  }
}

/// Kategori biaya investasi aset budidaya yang dipakai lebih dari satu siklus.
enum SpaceInvestmentCategory {
  reusableContainer,
  rackOrStructure,
  irrigationSystem,
  greenhouseOrShade,
  cultivationEquipment;

  String get displayName {
    switch (this) {
      case SpaceInvestmentCategory.reusableContainer:
        return 'Pot / Polibag Pakai Ulang';
      case SpaceInvestmentCategory.rackOrStructure:
        return 'Rak / Kerangka Tanam';
      case SpaceInvestmentCategory.irrigationSystem:
        return 'Instalasi Irigasi / Fertigasi';
      case SpaceInvestmentCategory.greenhouseOrShade:
        return 'Greenhouse / Naungan Milik Sendiri';
      case SpaceInvestmentCategory.cultivationEquipment:
        return 'Peralatan Budidaya Lainnya';
    }
  }

  /// Menandai kategori aset yang lazim digunakan bersama oleh beberapa blok/rencana.
  bool get isPotentiallySharedAsset {
    switch (this) {
      case SpaceInvestmentCategory.greenhouseOrShade:
      case SpaceInvestmentCategory.irrigationSystem:
      case SpaceInvestmentCategory.cultivationEquipment:
      case SpaceInvestmentCategory.rackOrStructure:
        return true;
      case SpaceInvestmentCategory.reusableContainer:
        return false;
    }
  }

  static SpaceInvestmentCategory fromKey(Object? raw) {
    if (raw == null) return SpaceInvestmentCategory.cultivationEquipment;
    final key = raw.toString();
    for (final value in SpaceInvestmentCategory.values) {
      if (value.name == key) return value;
    }
    return SpaceInvestmentCategory.cultivationEquipment;
  }
}

/// Basis pengali kuantitas untuk satu item biaya operasional.
///
/// Field `quantityPerBasis` pada [SpaceOperationalCostItem] selalu menyatakan
/// kebutuhan per 1 satuan basis ini (bukan jumlah total seluruh lahan, kecuali
/// untuk [perCycleLumpSum]).
enum SpaceCostBasisUnit {
  perCycleLumpSum,
  perPlant,
  perContainer,
  perBed,
  perSquareMeterEffective,
  perKgSellable;

  String get displayName {
    switch (this) {
      case SpaceCostBasisUnit.perCycleLumpSum:
        return 'Total per Siklus';
      case SpaceCostBasisUnit.perPlant:
        return 'Per Tanaman';
      case SpaceCostBasisUnit.perContainer:
        return 'Per Wadah';
      case SpaceCostBasisUnit.perBed:
        return 'Per Bedengan';
      case SpaceCostBasisUnit.perSquareMeterEffective:
        return 'Per m² Area Efektif';
      case SpaceCostBasisUnit.perKgSellable:
        return 'Per kg Hasil Layak Jual';
    }
  }

  static SpaceCostBasisUnit fromKey(Object? raw) {
    return fromKeyOrNull(raw) ?? SpaceCostBasisUnit.perCycleLumpSum;
  }

  /// Memetakan nilai mentah JSON secara defensif ke [SpaceCostBasisUnit],
  /// mengembalikan `null` bila nilai kosong atau tidak dikenal.
  static SpaceCostBasisUnit? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    if (key.isEmpty) return null;
    for (final value in SpaceCostBasisUnit.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Metode penentuan jumlah siklus efektif untuk penyusutan aset investasi.
enum SpaceDepreciationBasis {
  /// Berdasarkan jumlah siklus pemakaian langsung (`usableCycles >= 1`).
  byTotalCycles,

  /// Berdasarkan umur manfaat dalam tahun dikalikan jumlah siklus per tahun.
  byUsefulLifeYears;

  String get displayName {
    switch (this) {
      case SpaceDepreciationBasis.byTotalCycles:
        return 'Jumlah Siklus Pemakaian';
      case SpaceDepreciationBasis.byUsefulLifeYears:
        return 'Umur Manfaat (Tahun × Siklus/Tahun)';
    }
  }

  static SpaceDepreciationBasis fromKey(Object? raw) {
    if (raw == null) return SpaceDepreciationBasis.byTotalCycles;
    final key = raw.toString();
    for (final value in SpaceDepreciationBasis.values) {
      if (value.name == key) return value;
    }
    return SpaceDepreciationBasis.byTotalCycles;
  }
}

/// Satuan berat untuk harga jual hasil panen.
enum SpacePriceUnit {
  perKilogram,
  perGram,
  perTon;

  String get displayName {
    switch (this) {
      case SpacePriceUnit.perKilogram:
        return 'Rp/kg';
      case SpacePriceUnit.perGram:
        return 'Rp/g';
      case SpacePriceUnit.perTon:
        return 'Rp/ton';
    }
  }

  static SpacePriceUnit fromKey(Object? raw) {
    if (raw == null) return SpacePriceUnit.perKilogram;
    final key = raw.toString();
    for (final value in SpacePriceUnit.values) {
      if (value.name == key) return value;
    }
    return SpacePriceUnit.perKilogram;
  }
}

/// Asal data harga jual yang digunakan dalam perhitungan pendapatan.
enum SpacePriceOrigin {
  userInput,
  referenceData,
  userAdjustedReference;

  String get displayName {
    switch (this) {
      case SpacePriceOrigin.userInput:
        return 'Input Pengguna';
      case SpacePriceOrigin.referenceData:
        return 'Data Referensi Pasar';
      case SpacePriceOrigin.userAdjustedReference:
        return 'Referensi Disesuaikan Pengguna';
    }
  }

  static SpacePriceOrigin fromKey(Object? raw) {
    if (raw == null) return SpacePriceOrigin.userInput;
    final key = raw.toString();
    for (final value in SpacePriceOrigin.values) {
      if (value.name == key) return value;
    }
    return SpacePriceOrigin.userInput;
  }
}

/// Sumber dasar angka hasil panen yang dipakai untuk analisis keuntungan.
enum SpaceYieldInputOrigin {
  catalogPerPlantStudy,
  manualUserSimulation,
  unavailable;

  String get displayName {
    switch (this) {
      case SpaceYieldInputOrigin.catalogPerPlantStudy:
        return 'Estimasi Penelitian (g/tanaman)';
      case SpaceYieldInputOrigin.manualUserSimulation:
        return 'Simulasi Input Manual Pengguna';
      case SpaceYieldInputOrigin.unavailable:
        return 'Data Hasil Panen Tidak Tersedia';
    }
  }

  static SpaceYieldInputOrigin fromKey(Object? raw) {
    if (raw == null) return SpaceYieldInputOrigin.unavailable;
    final key = raw.toString();
    for (final value in SpaceYieldInputOrigin.values) {
      if (value.name == key) return value;
    }
    return SpaceYieldInputOrigin.unavailable;
  }
}

/// Jenis skenario analisis keuntungan yang dihasilkan.
enum SpaceProfitScenarioType {
  minimum,
  reference,
  maximum,
  lowerBoundOnly,
  manualSimulation;

  String get displayName {
    switch (this) {
      case SpaceProfitScenarioType.minimum:
        return 'Skenario Minimum';
      case SpaceProfitScenarioType.reference:
        return 'Skenario Referensi';
      case SpaceProfitScenarioType.maximum:
        return 'Skenario Maksimum';
      case SpaceProfitScenarioType.lowerBoundOnly:
        return 'Batas Bawah Observasi';
      case SpaceProfitScenarioType.manualSimulation:
        return 'Simulasi Input Manual';
    }
  }

  static SpaceProfitScenarioType fromKey(Object? raw) {
    if (raw == null) return SpaceProfitScenarioType.manualSimulation;
    final key = raw.toString();
    for (final value in SpaceProfitScenarioType.values) {
      if (value.name == key) return value;
    }
    return SpaceProfitScenarioType.manualSimulation;
  }
}

/// Status aritmetika keuntungan (dimensi matematis murni, terpisah dari keandalan).
enum SpaceProfitOutcomeStatus {
  profit,
  breakEven,
  loss,
  incomplete;

  String get label {
    switch (this) {
      case SpaceProfitOutcomeStatus.profit:
        return 'UNTUNG';
      case SpaceProfitOutcomeStatus.breakEven:
        return 'IMPAS';
      case SpaceProfitOutcomeStatus.loss:
        return 'RUGI';
      case SpaceProfitOutcomeStatus.incomplete:
        return 'BELUM LENGKAP';
    }
  }

  static SpaceProfitOutcomeStatus fromKey(Object? raw) {
    if (raw == null) return SpaceProfitOutcomeStatus.incomplete;
    final key = raw.toString();
    for (final value in SpaceProfitOutcomeStatus.values) {
      if (value.name == key) return value;
    }
    return SpaceProfitOutcomeStatus.incomplete;
  }
}

/// Status kelengkapan pos biaya pada satu kategori/kebutuhan metode budidaya.
enum SpaceCostCategoryStatus {
  filled,
  explicitZero,
  missingCore,
  notApplicable;

  String get displayName {
    switch (this) {
      case SpaceCostCategoryStatus.filled:
        return 'Terisi';
      case SpaceCostCategoryStatus.explicitZero:
        return 'Eksplisit Rp0';
      case SpaceCostCategoryStatus.missingCore:
        return 'Biaya Inti Belum Diisi';
      case SpaceCostCategoryStatus.notApplicable:
        return 'Tidak Relevan';
    }
  }

  static SpaceCostCategoryStatus fromKey(Object? raw) {
    if (raw == null) return SpaceCostCategoryStatus.notApplicable;
    final key = raw.toString();
    for (final value in SpaceCostCategoryStatus.values) {
      if (value.name == key) return value;
    }
    return SpaceCostCategoryStatus.notApplicable;
  }
}

/// Tingkat kelengkapan biaya produksi secara keseluruhan untuk metode terpilih.
enum SpaceCostCompleteness {
  empty,
  partial,
  complete;

  String get label {
    switch (this) {
      case SpaceCostCompleteness.empty:
        return 'BIAYA KOSONG';
      case SpaceCostCompleteness.partial:
        return 'BIAYA PARSIAL';
      case SpaceCostCompleteness.complete:
        return 'BIAYA INTI LENGKAP';
    }
  }

  static SpaceCostCompleteness fromKey(Object? raw) {
    if (raw == null) return SpaceCostCompleteness.empty;
    final key = raw.toString();
    for (final value in SpaceCostCompleteness.values) {
      if (value.name == key) return value;
    }
    return SpaceCostCompleteness.empty;
  }
}

/// Tingkat keandalan analisis ekonomi (dimensi keandalan, terpisah dari untung/rugi).
enum SpaceEconomicReliabilityStatus {
  terdukungStudiPenuh,
  estimasiParsial,
  simulasiManual,
  tidakMemadai;

  String get label {
    switch (this) {
      case SpaceEconomicReliabilityStatus.terdukungStudiPenuh:
        return 'ESTIMASI TERDUKUNG STUDI PENUH';
      case SpaceEconomicReliabilityStatus.estimasiParsial:
        return 'ESTIMASI PARSIAL';
      case SpaceEconomicReliabilityStatus.simulasiManual:
        return 'SIMULASI MANUAL PENGGUNA';
      case SpaceEconomicReliabilityStatus.tidakMemadai:
        return 'DATA BELUM MEMADAI';
    }
  }

  static SpaceEconomicReliabilityStatus fromKey(Object? raw) {
    if (raw == null) return SpaceEconomicReliabilityStatus.tidakMemadai;
    final key = raw.toString();
    for (final value in SpaceEconomicReliabilityStatus.values) {
      if (value.name == key) return value;
    }
    return SpaceEconomicReliabilityStatus.tidakMemadai;
  }
}

/// Satu komponen biaya operasional yang dapat ditambah, diubah, atau dihapus pengguna.
class SpaceOperationalCostItem {
  final String id;
  final String name;
  final SpaceOperationalCostCategory category;
  final SpaceCostBasisUnit basisUnit;

  /// Harga satuan dalam Rupiah (`>= 0`).
  final double unitCostIdr;

  /// Kebutuhan kuantitas per 1 satuan [basisUnit] (default `1`).
  ///
  /// Untuk [SpaceCostBasisUnit.perCycleLumpSum], nilai ini adalah jumlah
  /// satuan total untuk seluruh siklus.
  final double quantityPerBasis;

  /// Menandai bahwa biaya Rp0 diisi secara sadar oleh pengguna (mis. tenaga
  /// kerja sendiri), bukan pos biaya yang lupa diisi.
  final bool isExplicitZero;
  final String? note;

  const SpaceOperationalCostItem({
    required this.id,
    required this.name,
    required this.category,
    this.basisUnit = SpaceCostBasisUnit.perCycleLumpSum,
    required this.unitCostIdr,
    this.quantityPerBasis = 1.0,
    this.isExplicitZero = false,
    this.note,
  });

  SpaceOperationalCostItem copyWith({
    String? id,
    String? name,
    SpaceOperationalCostCategory? category,
    SpaceCostBasisUnit? basisUnit,
    double? unitCostIdr,
    double? quantityPerBasis,
    bool? isExplicitZero,
    String? note,
    bool clearNote = false,
  }) {
    return SpaceOperationalCostItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      basisUnit: basisUnit ?? this.basisUnit,
      unitCostIdr: unitCostIdr ?? this.unitCostIdr,
      quantityPerBasis: quantityPerBasis ?? this.quantityPerBasis,
      isExplicitZero: isExplicitZero ?? this.isExplicitZero,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category.name,
      'basisUnit': basisUnit.name,
      'unitCostIdr': unitCostIdr,
      'quantityPerBasis': quantityPerBasis,
      'isExplicitZero': isExplicitZero,
      'note': note,
    };
  }

  factory SpaceOperationalCostItem.fromJson(Map<String, dynamic> json) {
    final rawUnitCost = json['unitCostIdr'];
    final rawQty = json['quantityPerBasis'];

    return SpaceOperationalCostItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: SpaceOperationalCostCategory.fromKey(json['category']),
      basisUnit: SpaceCostBasisUnit.fromKey(json['basisUnit']),
      unitCostIdr: rawUnitCost is num ? rawUnitCost.toDouble() : 0.0,
      quantityPerBasis: rawQty is num ? rawQty.toDouble() : 1.0,
      isExplicitZero: json['isExplicitZero'] is bool
          ? json['isExplicitZero'] as bool
          : false,
      note: json['note'] is String ? json['note'] as String : null,
    );
  }
}

/// Satu komponen aset investasi yang penyusutannya dialokasikan per siklus
/// sesuai umur manfaat dan persentase penggunaan aset.
class SpaceInvestmentCostItem {
  final String id;
  final String name;
  final SpaceInvestmentCategory category;

  /// Nilai perolehan penuh aset dalam Rupiah (`>= 0`).
  final double purchaseCostIdr;

  /// Estimasi nilai sisa aset di akhir umur manfaat (`0 <= salvage <= purchase`).
  final double salvageValueIdr;
  final SpaceDepreciationBasis depreciationBasis;

  /// Jumlah siklus pemakaian (wajib `>= 1` untuk [SpaceDepreciationBasis.byTotalCycles]).
  final int? usableCycles;

  /// Umur manfaat dalam tahun (wajib `> 0` untuk [SpaceDepreciationBasis.byUsefulLifeYears]).
  final double? usefulLifeYears;

  /// Jumlah siklus tanam per tahun (wajib `> 0` untuk [SpaceDepreciationBasis.byUsefulLifeYears]).
  final double? cyclesPerYear;

  /// Persentase alokasi pemakaian aset untuk rencana ini (`> 0` s.d. `<= 100`).
  /// Jika `null`, diasumsikan konservatif `100%` dengan peringatan eksplisit.
  final double? assetAllocationPercent;

  /// Pengenal opsional aset fisik bersama untuk validasi total alokasi `<= 100%`.
  final String? sharedAssetGroupId;

  /// Menandai bahwa pos investasi Rp0 diisi secara sadar (mis. aset sudah lunas).
  final bool isExplicitZero;
  final String? note;

  const SpaceInvestmentCostItem({
    required this.id,
    required this.name,
    required this.category,
    required this.purchaseCostIdr,
    this.salvageValueIdr = 0.0,
    this.depreciationBasis = SpaceDepreciationBasis.byTotalCycles,
    this.usableCycles,
    this.usefulLifeYears,
    this.cyclesPerYear,
    this.assetAllocationPercent,
    this.sharedAssetGroupId,
    this.isExplicitZero = false,
    this.note,
  });

  SpaceInvestmentCostItem copyWith({
    String? id,
    String? name,
    SpaceInvestmentCategory? category,
    double? purchaseCostIdr,
    double? salvageValueIdr,
    SpaceDepreciationBasis? depreciationBasis,
    int? usableCycles,
    bool clearUsableCycles = false,
    double? usefulLifeYears,
    bool clearUsefulLifeYears = false,
    double? cyclesPerYear,
    bool clearCyclesPerYear = false,
    double? assetAllocationPercent,
    bool clearAssetAllocationPercent = false,
    String? sharedAssetGroupId,
    bool clearSharedAssetGroupId = false,
    bool? isExplicitZero,
    String? note,
    bool clearNote = false,
  }) {
    return SpaceInvestmentCostItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      purchaseCostIdr: purchaseCostIdr ?? this.purchaseCostIdr,
      salvageValueIdr: salvageValueIdr ?? this.salvageValueIdr,
      depreciationBasis: depreciationBasis ?? this.depreciationBasis,
      usableCycles: clearUsableCycles ? null : (usableCycles ?? this.usableCycles),
      usefulLifeYears:
          clearUsefulLifeYears ? null : (usefulLifeYears ?? this.usefulLifeYears),
      cyclesPerYear:
          clearCyclesPerYear ? null : (cyclesPerYear ?? this.cyclesPerYear),
      assetAllocationPercent: clearAssetAllocationPercent
          ? null
          : (assetAllocationPercent ?? this.assetAllocationPercent),
      sharedAssetGroupId: clearSharedAssetGroupId
          ? null
          : (sharedAssetGroupId ?? this.sharedAssetGroupId),
      isExplicitZero: isExplicitZero ?? this.isExplicitZero,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category.name,
      'purchaseCostIdr': purchaseCostIdr,
      'salvageValueIdr': salvageValueIdr,
      'depreciationBasis': depreciationBasis.name,
      'usableCycles': usableCycles,
      'usefulLifeYears': usefulLifeYears,
      'cyclesPerYear': cyclesPerYear,
      'assetAllocationPercent': assetAllocationPercent,
      'sharedAssetGroupId': sharedAssetGroupId,
      'isExplicitZero': isExplicitZero,
      'note': note,
    };
  }

  factory SpaceInvestmentCostItem.fromJson(Map<String, dynamic> json) {
    return SpaceInvestmentCostItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: SpaceInvestmentCategory.fromKey(json['category']),
      purchaseCostIdr: json['purchaseCostIdr'] is num
          ? (json['purchaseCostIdr'] as num).toDouble()
          : 0.0,
      salvageValueIdr: json['salvageValueIdr'] is num
          ? (json['salvageValueIdr'] as num).toDouble()
          : 0.0,
      depreciationBasis:
          SpaceDepreciationBasis.fromKey(json['depreciationBasis']),
      usableCycles: json['usableCycles'] is num
          ? (json['usableCycles'] as num).toInt()
          : null,
      usefulLifeYears: json['usefulLifeYears'] is num
          ? (json['usefulLifeYears'] as num).toDouble()
          : null,
      cyclesPerYear: json['cyclesPerYear'] is num
          ? (json['cyclesPerYear'] as num).toDouble()
          : null,
      assetAllocationPercent: json['assetAllocationPercent'] is num
          ? (json['assetAllocationPercent'] as num).toDouble()
          : null,
      sharedAssetGroupId: json['sharedAssetGroupId'] is String
          ? json['sharedAssetGroupId'] as String
          : null,
      isExplicitZero: json['isExplicitZero'] is bool
          ? json['isExplicitZero'] as bool
          : false,
      note: json['note'] is String ? json['note'] as String : null,
    );
  }
}

/// Konfigurasi hasil panen layak jual, susut pascapanen, dan opsi simulasi
/// panen manual pengguna (terpisah dari angka penelitian katalog).
class SpaceMarketableYieldConfig {
  /// Persentase hasil panen biologis yang lolos sortasi layak jual (`0–100`).
  /// Jika `null`, diasumsikan sementara `100%` dengan flag asumsi sistem.
  final double? marketablePercent;

  /// Persentase kehilangan / susut pascapanen setelah sortasi (`0–100`).
  /// Jika `null`, diasumsikan sementara `0%` dengan flag asumsi sistem.
  final double? postHarvestLossPercent;

  /// Catatan referensi jika persentase berasal dari sumber tertentu.
  final String? referenceNote;

  /// Simulasi manual bobot panen biologis per tanaman (g/tanaman).
  /// Tidak boleh diisi bersamaan dengan [manualTotalYieldKg].
  final double? manualYieldPerPlantGram;

  /// Simulasi manual total hasil panen biologis seluruh lahan (kg).
  /// Tidak boleh diisi bersamaan dengan [manualYieldPerPlantGram].
  final double? manualTotalYieldKg;

  const SpaceMarketableYieldConfig({
    this.marketablePercent,
    this.postHarvestLossPercent,
    this.referenceNote,
    this.manualYieldPerPlantGram,
    this.manualTotalYieldKg,
  });

  bool get hasManualYieldInput =>
      manualYieldPerPlantGram != null || manualTotalYieldKg != null;

  Map<String, dynamic> toJson() {
    return {
      'marketablePercent': marketablePercent,
      'postHarvestLossPercent': postHarvestLossPercent,
      'referenceNote': referenceNote,
      'manualYieldPerPlantGram': manualYieldPerPlantGram,
      'manualTotalYieldKg': manualTotalYieldKg,
    };
  }

  factory SpaceMarketableYieldConfig.fromJson(Map<String, dynamic> json) {
    return SpaceMarketableYieldConfig(
      marketablePercent: json['marketablePercent'] is num
          ? (json['marketablePercent'] as num).toDouble()
          : null,
      postHarvestLossPercent: json['postHarvestLossPercent'] is num
          ? (json['postHarvestLossPercent'] as num).toDouble()
          : null,
      referenceNote: json['referenceNote'] is String
          ? json['referenceNote'] as String
          : null,
      manualYieldPerPlantGram: json['manualYieldPerPlantGram'] is num
          ? (json['manualYieldPerPlantGram'] as num).toDouble()
          : null,
      manualTotalYieldKg: json['manualTotalYieldKg'] is num
          ? (json['manualTotalYieldKg'] as num).toDouble()
          : null,
    );
  }
}

/// Data harga jual hasil panen beserta satuan dan metadata referensi opsional.
class SpaceSellingPriceSpec {
  final double? pricePerUnitIdr;
  final SpacePriceUnit unit;
  final SpacePriceOrigin origin;
  final String? sourceName;
  final String? location;
  final DateTime? referenceDate;
  final String? qualityGradeNote;

  const SpaceSellingPriceSpec({
    this.pricePerUnitIdr,
    this.unit = SpacePriceUnit.perKilogram,
    this.origin = SpacePriceOrigin.userInput,
    this.sourceName,
    this.location,
    this.referenceDate,
    this.qualityGradeNote,
  });

  SpaceSellingPriceSpec copyWith({
    double? pricePerUnitIdr,
    bool clearPricePerUnitIdr = false,
    SpacePriceUnit? unit,
    SpacePriceOrigin? origin,
    String? sourceName,
    String? location,
    DateTime? referenceDate,
    String? qualityGradeNote,
  }) {
    return SpaceSellingPriceSpec(
      pricePerUnitIdr:
          clearPricePerUnitIdr ? null : (pricePerUnitIdr ?? this.pricePerUnitIdr),
      unit: unit ?? this.unit,
      origin: origin ?? this.origin,
      sourceName: sourceName ?? this.sourceName,
      location: location ?? this.location,
      referenceDate: referenceDate ?? this.referenceDate,
      qualityGradeNote: qualityGradeNote ?? this.qualityGradeNote,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pricePerUnitIdr': pricePerUnitIdr,
      'unit': unit.name,
      'origin': origin.name,
      'sourceName': sourceName,
      'location': location,
      'referenceDate': referenceDate?.toIso8601String(),
      'qualityGradeNote': qualityGradeNote,
    };
  }

  factory SpaceSellingPriceSpec.fromJson(Map<String, dynamic> json) {
    final rawDate = json['referenceDate'];
    return SpaceSellingPriceSpec(
      pricePerUnitIdr: json['pricePerUnitIdr'] is num
          ? (json['pricePerUnitIdr'] as num).toDouble()
          : null,
      unit: SpacePriceUnit.fromKey(json['unit']),
      origin: SpacePriceOrigin.fromKey(json['origin']),
      sourceName:
          json['sourceName'] is String ? json['sourceName'] as String : null,
      location: json['location'] is String ? json['location'] as String : null,
      referenceDate:
          rawDate is String ? DateTime.tryParse(rawDate) : null,
      qualityGradeNote: json['qualityGradeNote'] is String
          ? json['qualityGradeNote'] as String
          : null,
    );
  }
}

/// Kumpulan seluruh input biaya, investasi, kelayakan jual, dan harga jual
/// yang disimpan untuk satu rencana SOLASPACE.
class SpaceEconomicsInput {
  final List<SpaceOperationalCostItem> operationalCosts;
  final List<SpaceInvestmentCostItem> investmentCosts;
  final SpaceMarketableYieldConfig marketableConfig;
  final SpaceSellingPriceSpec? sellingPrice;

  const SpaceEconomicsInput({
    this.operationalCosts = const [],
    this.investmentCosts = const [],
    this.marketableConfig = const SpaceMarketableYieldConfig(),
    this.sellingPrice,
  });

  SpaceEconomicsInput copyWith({
    List<SpaceOperationalCostItem>? operationalCosts,
    List<SpaceInvestmentCostItem>? investmentCosts,
    SpaceMarketableYieldConfig? marketableConfig,
    SpaceSellingPriceSpec? sellingPrice,
    bool clearSellingPrice = false,
  }) {
    return SpaceEconomicsInput(
      operationalCosts: operationalCosts ?? this.operationalCosts,
      investmentCosts: investmentCosts ?? this.investmentCosts,
      marketableConfig: marketableConfig ?? this.marketableConfig,
      sellingPrice:
          clearSellingPrice ? null : (sellingPrice ?? this.sellingPrice),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'operationalCosts':
          operationalCosts.map((item) => item.toJson()).toList(),
      'investmentCosts': investmentCosts.map((item) => item.toJson()).toList(),
      'marketableConfig': marketableConfig.toJson(),
      'sellingPrice': sellingPrice?.toJson(),
    };
  }

  factory SpaceEconomicsInput.fromJson(Map<String, dynamic> json) {
    final rawOp = json['operationalCosts'];
    final rawInv = json['investmentCosts'];
    final rawMarket = json['marketableConfig'];
    final rawPrice = json['sellingPrice'];

    return SpaceEconomicsInput(
      operationalCosts: rawOp is List
          ? rawOp
              .whereType<Map>()
              .map(
                (item) => SpaceOperationalCostItem.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      investmentCosts: rawInv is List
          ? rawInv
              .whereType<Map>()
              .map(
                (item) => SpaceInvestmentCostItem.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      marketableConfig: rawMarket is Map
          ? SpaceMarketableYieldConfig.fromJson(
              Map<String, dynamic>.from(rawMarket),
            )
          : const SpaceMarketableYieldConfig(),
      sellingPrice: rawPrice is Map
          ? SpaceSellingPriceSpec.fromJson(Map<String, dynamic>.from(rawPrice))
          : null,
    );
  }
}

/// Rincian evaluasi status satu pos kebutuhan biaya terhadap metode budidaya.
class SpaceCostRequirementCheck {
  final String requirementKey;
  final String label;
  final SpaceCostCategoryStatus status;

  const SpaceCostRequirementCheck({
    required this.requirementKey,
    required this.label,
    required this.status,
  });

  Map<String, dynamic> toJson() {
    return {
      'requirementKey': requirementKey,
      'label': label,
      'status': status.name,
    };
  }

  factory SpaceCostRequirementCheck.fromJson(Map<String, dynamic> json) {
    return SpaceCostRequirementCheck(
      requirementKey: (json['requirementKey'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      status: SpaceCostCategoryStatus.fromKey(json['status']),
    );
  }
}

/// Rincian hasil kalkulasi per baris komponen biaya operasional atau investasi.
///
/// Untuk item operasional dengan [basisUnit] == [SpaceCostBasisUnit.perKgSellable]
/// ([isPerKgRate] == `true`), field [computedCostIdr] menyimpan tarif per kg
/// layak jual (`Rp/kg`), bukan total biaya per siklus. Untuk basis lainnya dan
/// investasi, [computedCostIdr] menyatakan biaya total per siklus (`Rp/siklus`).
class SpaceCostLineBreakdown {
  final String itemId;
  final String name;
  final String categoryKey;
  final bool isInvestment;
  final SpaceCostBasisUnit? basisUnit;
  final double computedCostIdr;
  final double? fullPurchaseCostIdr;
  final double? allocatedInitialCapitalIdr;
  final double? effectiveAllocationPercent;
  final bool isAllocationAssumedFull;
  final bool isExplicitZero;
  final String formulaNote;

  const SpaceCostLineBreakdown({
    required this.itemId,
    required this.name,
    required this.categoryKey,
    required this.isInvestment,
    this.basisUnit,
    required this.computedCostIdr,
    this.fullPurchaseCostIdr,
    this.allocatedInitialCapitalIdr,
    this.effectiveAllocationPercent,
    this.isAllocationAssumedFull = false,
    this.isExplicitZero = false,
    required this.formulaNote,
  });

  /// `true` jika [computedCostIdr] merupakan tarif per kg layak jual (`Rp/kg`)
  /// dan tidak boleh dijumlahkan langsung dengan biaya tetap per siklus.
  bool get isPerKgRate => basisUnit == SpaceCostBasisUnit.perKgSellable;

  Map<String, dynamic> toJson() {
    return {
      'itemId': itemId,
      'name': name,
      'categoryKey': categoryKey,
      'isInvestment': isInvestment,
      'basisUnit': basisUnit?.name,
      'computedCostIdr': computedCostIdr,
      'fullPurchaseCostIdr': fullPurchaseCostIdr,
      'allocatedInitialCapitalIdr': allocatedInitialCapitalIdr,
      'effectiveAllocationPercent': effectiveAllocationPercent,
      'isAllocationAssumedFull': isAllocationAssumedFull,
      'isExplicitZero': isExplicitZero,
      'formulaNote': formulaNote,
    };
  }

  factory SpaceCostLineBreakdown.fromJson(Map<String, dynamic> json) {
    return SpaceCostLineBreakdown(
      itemId: (json['itemId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      categoryKey: (json['categoryKey'] ?? '').toString(),
      isInvestment:
          json['isInvestment'] is bool ? json['isInvestment'] as bool : false,
      basisUnit: SpaceCostBasisUnit.fromKeyOrNull(json['basisUnit']),
      computedCostIdr: json['computedCostIdr'] is num
          ? (json['computedCostIdr'] as num).toDouble()
          : 0.0,
      fullPurchaseCostIdr: json['fullPurchaseCostIdr'] is num
          ? (json['fullPurchaseCostIdr'] as num).toDouble()
          : null,
      allocatedInitialCapitalIdr: json['allocatedInitialCapitalIdr'] is num
          ? (json['allocatedInitialCapitalIdr'] as num).toDouble()
          : null,
      effectiveAllocationPercent: json['effectiveAllocationPercent'] is num
          ? (json['effectiveAllocationPercent'] as num).toDouble()
          : null,
      isAllocationAssumedFull: json['isAllocationAssumedFull'] is bool
          ? json['isAllocationAssumedFull'] as bool
          : false,
      isExplicitZero: json['isExplicitZero'] is bool
          ? json['isExplicitZero'] as bool
          : false,
      formulaNote: (json['formulaNote'] ?? '').toString(),
    );
  }
}

/// Ringkasan aset investasi yang memisahkan nilai pembelian aset penuh,
/// modal awal yang dialokasikan ke rencana, dan beban penyusutan per siklus.
class SpaceInvestmentSummary {
  /// Total nilai pembelian penuh seluruh aset investasi yang dicatat (Rp).
  final double totalFullPurchaseCostIdr;

  /// Total modal awal yang dialokasikan ke rencana ini sesuai persentase (Rp).
  final double totalAllocatedInitialCapitalIdr;

  /// Total beban penyusutan/alokasi investasi per satu siklus budidaya (Rp).
  final double totalAllocationPerCycleIdr;

  /// `true` jika minimal satu aset memakai asumsi alokasi default 100%.
  final bool hasAssumedFullAllocation;
  final List<SpaceCostLineBreakdown> items;

  const SpaceInvestmentSummary({
    this.totalFullPurchaseCostIdr = 0.0,
    this.totalAllocatedInitialCapitalIdr = 0.0,
    this.totalAllocationPerCycleIdr = 0.0,
    this.hasAssumedFullAllocation = false,
    this.items = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'totalFullPurchaseCostIdr': totalFullPurchaseCostIdr,
      'totalAllocatedInitialCapitalIdr': totalAllocatedInitialCapitalIdr,
      'totalAllocationPerCycleIdr': totalAllocationPerCycleIdr,
      'hasAssumedFullAllocation': hasAssumedFullAllocation,
      'items': items.map((item) => item.toJson()).toList(),
    };
  }

  factory SpaceInvestmentSummary.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return SpaceInvestmentSummary(
      totalFullPurchaseCostIdr: json['totalFullPurchaseCostIdr'] is num
          ? (json['totalFullPurchaseCostIdr'] as num).toDouble()
          : 0.0,
      totalAllocatedInitialCapitalIdr:
          json['totalAllocatedInitialCapitalIdr'] is num
              ? (json['totalAllocatedInitialCapitalIdr'] as num).toDouble()
              : 0.0,
      totalAllocationPerCycleIdr: json['totalAllocationPerCycleIdr'] is num
          ? (json['totalAllocationPerCycleIdr'] as num).toDouble()
          : 0.0,
      hasAssumedFullAllocation: json['hasAssumedFullAllocation'] is bool
          ? json['hasAssumedFullAllocation'] as bool
          : false,
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map(
                (item) => SpaceCostLineBreakdown.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
    );
  }
}

/// Hasil kalkulasi satu skenario analisis keuntungan (minimum, referensi,
/// maksimum, batas bawah observasi, atau simulasi manual).
class SpaceProfitScenarioResult {
  final SpaceProfitScenarioType scenarioType;
  final String label;
  final double biologicalYieldKg;
  final double gradedMarketableKg;
  final double netSellableKg;
  final double? normalizedPricePerKgIdr;
  final double? grossRevenueIdr;
  final double baseOperationalCostIdr;
  final double sellableLinkedOperationalCostIdr;
  final double totalOperationalCostIdr;
  final double investmentAllocationPerCycleIdr;
  final double totalCostIdr;
  final double? netProfitIdr;
  final double? profitMarginPercent;
  final double? revenueCostRatio;
  final double? breakEvenSellableKg;
  final double? breakEvenPricePerKgIdr;
  final SpaceProfitOutcomeStatus outcomeStatus;

  /// `true` bila biaya inti masih parsial sehingga angka keuntungan bersifat
  /// surplus/defisit sementara, bukan keuntungan bersih aktual.
  final bool isProvisionalBecausePartialCost;

  /// Label tampilan aman untuk UI yang sudah memisahkan hasil matematis dan
  /// kelengkapan/keandalan data.
  final String displayOutcomeLabel;

  const SpaceProfitScenarioResult({
    required this.scenarioType,
    required this.label,
    required this.biologicalYieldKg,
    required this.gradedMarketableKg,
    required this.netSellableKg,
    this.normalizedPricePerKgIdr,
    this.grossRevenueIdr,
    required this.baseOperationalCostIdr,
    required this.sellableLinkedOperationalCostIdr,
    required this.totalOperationalCostIdr,
    required this.investmentAllocationPerCycleIdr,
    required this.totalCostIdr,
    this.netProfitIdr,
    this.profitMarginPercent,
    this.revenueCostRatio,
    this.breakEvenSellableKg,
    this.breakEvenPricePerKgIdr,
    required this.outcomeStatus,
    this.isProvisionalBecausePartialCost = false,
    required this.displayOutcomeLabel,
  });

  Map<String, dynamic> toJson() {
    return {
      'scenarioType': scenarioType.name,
      'label': label,
      'biologicalYieldKg': biologicalYieldKg,
      'gradedMarketableKg': gradedMarketableKg,
      'netSellableKg': netSellableKg,
      'normalizedPricePerKgIdr': normalizedPricePerKgIdr,
      'grossRevenueIdr': grossRevenueIdr,
      'baseOperationalCostIdr': baseOperationalCostIdr,
      'sellableLinkedOperationalCostIdr': sellableLinkedOperationalCostIdr,
      'totalOperationalCostIdr': totalOperationalCostIdr,
      'investmentAllocationPerCycleIdr': investmentAllocationPerCycleIdr,
      'totalCostIdr': totalCostIdr,
      'netProfitIdr': netProfitIdr,
      'profitMarginPercent': profitMarginPercent,
      'revenueCostRatio': revenueCostRatio,
      'breakEvenSellableKg': breakEvenSellableKg,
      'breakEvenPricePerKgIdr': breakEvenPricePerKgIdr,
      'outcomeStatus': outcomeStatus.name,
      'isProvisionalBecausePartialCost': isProvisionalBecausePartialCost,
      'displayOutcomeLabel': displayOutcomeLabel,
    };
  }

  factory SpaceProfitScenarioResult.fromJson(Map<String, dynamic> json) {
    return SpaceProfitScenarioResult(
      scenarioType: SpaceProfitScenarioType.fromKey(json['scenarioType']),
      label: (json['label'] ?? '').toString(),
      biologicalYieldKg: json['biologicalYieldKg'] is num
          ? (json['biologicalYieldKg'] as num).toDouble()
          : 0.0,
      gradedMarketableKg: json['gradedMarketableKg'] is num
          ? (json['gradedMarketableKg'] as num).toDouble()
          : 0.0,
      netSellableKg: json['netSellableKg'] is num
          ? (json['netSellableKg'] as num).toDouble()
          : 0.0,
      normalizedPricePerKgIdr: json['normalizedPricePerKgIdr'] is num
          ? (json['normalizedPricePerKgIdr'] as num).toDouble()
          : null,
      grossRevenueIdr: json['grossRevenueIdr'] is num
          ? (json['grossRevenueIdr'] as num).toDouble()
          : null,
      baseOperationalCostIdr: json['baseOperationalCostIdr'] is num
          ? (json['baseOperationalCostIdr'] as num).toDouble()
          : 0.0,
      sellableLinkedOperationalCostIdr:
          json['sellableLinkedOperationalCostIdr'] is num
              ? (json['sellableLinkedOperationalCostIdr'] as num).toDouble()
              : 0.0,
      totalOperationalCostIdr: json['totalOperationalCostIdr'] is num
          ? (json['totalOperationalCostIdr'] as num).toDouble()
          : 0.0,
      investmentAllocationPerCycleIdr:
          json['investmentAllocationPerCycleIdr'] is num
              ? (json['investmentAllocationPerCycleIdr'] as num).toDouble()
              : 0.0,
      totalCostIdr: json['totalCostIdr'] is num
          ? (json['totalCostIdr'] as num).toDouble()
          : 0.0,
      netProfitIdr: json['netProfitIdr'] is num
          ? (json['netProfitIdr'] as num).toDouble()
          : null,
      profitMarginPercent: json['profitMarginPercent'] is num
          ? (json['profitMarginPercent'] as num).toDouble()
          : null,
      revenueCostRatio: json['revenueCostRatio'] is num
          ? (json['revenueCostRatio'] as num).toDouble()
          : null,
      breakEvenSellableKg: json['breakEvenSellableKg'] is num
          ? (json['breakEvenSellableKg'] as num).toDouble()
          : null,
      breakEvenPricePerKgIdr: json['breakEvenPricePerKgIdr'] is num
          ? (json['breakEvenPricePerKgIdr'] as num).toDouble()
          : null,
      outcomeStatus: SpaceProfitOutcomeStatus.fromKey(json['outcomeStatus']),
      isProvisionalBecausePartialCost:
          json['isProvisionalBecausePartialCost'] is bool
              ? json['isProvisionalBecausePartialCost'] as bool
              : false,
      displayOutcomeLabel: (json['displayOutcomeLabel'] ?? '').toString(),
    );
  }
}

/// Hasil lengkap analisis biaya produksi, pendapatan, dan keuntungan usaha tani
/// untuk satu rencana SOLASPACE beserta snapshot asumsi dan keandalannya.
class SpaceEconomicsResult {
  final SpaceCultivationMethod method;
  final SpaceYieldInputOrigin yieldOrigin;
  final SpaceEconomicReliabilityStatus reliabilityStatus;
  final SpaceCostCompleteness costCompleteness;
  final List<SpaceCostRequirementCheck> costRequirementChecks;
  final List<String> missingCoreCostKeys;

  /// Persentase layak jual efektif yang dipakai (default 100% jika asumsi sistem).
  final double effectiveMarketablePercent;
  final bool isMarketablePercentAssumed;

  /// Persentase susut pascapanen efektif yang dipakai (default 0% jika asumsi sistem).
  final double effectivePostHarvestLossPercent;
  final bool isPostHarvestLossAssumed;

  final double baseOperationalCostPerCycleIdr;
  final double variableCostPerSellableKgIdr;
  final List<SpaceCostLineBreakdown> operationalBreakdowns;
  final SpaceInvestmentSummary investmentSummary;
  final List<SpaceProfitScenarioResult> scenarios;

  final SpaceSellingPriceSpec? priceSnapshot;
  final String? specIdSnapshot;
  final SpaceValidationStatus capacityStatusSnapshot;
  final SpaceValidationStatus yieldStatusSnapshot;
  final List<String> sourceSummaries;
  final List<String> formulas;
  final List<String> assumptions;
  final List<String> warnings;

  const SpaceEconomicsResult({
    required this.method,
    required this.yieldOrigin,
    required this.reliabilityStatus,
    required this.costCompleteness,
    this.costRequirementChecks = const [],
    this.missingCoreCostKeys = const [],
    this.effectiveMarketablePercent = 100.0,
    this.isMarketablePercentAssumed = true,
    this.effectivePostHarvestLossPercent = 0.0,
    this.isPostHarvestLossAssumed = true,
    this.baseOperationalCostPerCycleIdr = 0.0,
    this.variableCostPerSellableKgIdr = 0.0,
    this.operationalBreakdowns = const [],
    this.investmentSummary = const SpaceInvestmentSummary(),
    this.scenarios = const [],
    this.priceSnapshot,
    this.specIdSnapshot,
    this.capacityStatusSnapshot = SpaceValidationStatus.belumTervalidasi,
    this.yieldStatusSnapshot = SpaceValidationStatus.belumTervalidasi,
    this.sourceSummaries = const [],
    this.formulas = const [],
    this.assumptions = const [],
    this.warnings = const [],
  });

  /// Biaya tetap per siklus (operasional non-volume + penyusutan investasi).
  double get fixedCycleCostIdr =>
      baseOperationalCostPerCycleIdr +
      investmentSummary.totalAllocationPerCycleIdr;

  Map<String, dynamic> toJson() {
    return {
      'method': method.name,
      'yieldOrigin': yieldOrigin.name,
      'reliabilityStatus': reliabilityStatus.name,
      'costCompleteness': costCompleteness.name,
      'costRequirementChecks':
          costRequirementChecks.map((item) => item.toJson()).toList(),
      'missingCoreCostKeys': missingCoreCostKeys,
      'effectiveMarketablePercent': effectiveMarketablePercent,
      'isMarketablePercentAssumed': isMarketablePercentAssumed,
      'effectivePostHarvestLossPercent': effectivePostHarvestLossPercent,
      'isPostHarvestLossAssumed': isPostHarvestLossAssumed,
      'baseOperationalCostPerCycleIdr': baseOperationalCostPerCycleIdr,
      'variableCostPerSellableKgIdr': variableCostPerSellableKgIdr,
      'operationalBreakdowns':
          operationalBreakdowns.map((item) => item.toJson()).toList(),
      'investmentSummary': investmentSummary.toJson(),
      'scenarios': scenarios.map((item) => item.toJson()).toList(),
      'priceSnapshot': priceSnapshot?.toJson(),
      'specIdSnapshot': specIdSnapshot,
      'capacityStatusSnapshot': capacityStatusSnapshot.name,
      'yieldStatusSnapshot': yieldStatusSnapshot.name,
      'sourceSummaries': sourceSummaries,
      'formulas': formulas,
      'assumptions': assumptions,
      'warnings': warnings,
    };
  }

  factory SpaceEconomicsResult.fromJson(Map<String, dynamic> json) {
    final rawChecks = json['costRequirementChecks'];
    final rawOpBreakdowns = json['operationalBreakdowns'];
    final rawInvSummary = json['investmentSummary'];
    final rawScenarios = json['scenarios'];
    final rawPrice = json['priceSnapshot'];

    return SpaceEconomicsResult(
      method: SpaceCultivationMethod.fromKey((json['method'] ?? '').toString()),
      yieldOrigin: SpaceYieldInputOrigin.fromKey(json['yieldOrigin']),
      reliabilityStatus:
          SpaceEconomicReliabilityStatus.fromKey(json['reliabilityStatus']),
      costCompleteness: SpaceCostCompleteness.fromKey(json['costCompleteness']),
      costRequirementChecks: rawChecks is List
          ? rawChecks
              .whereType<Map>()
              .map(
                (item) => SpaceCostRequirementCheck.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      missingCoreCostKeys: _readStringList(json['missingCoreCostKeys']),
      effectiveMarketablePercent: json['effectiveMarketablePercent'] is num
          ? (json['effectiveMarketablePercent'] as num).toDouble()
          : 100.0,
      isMarketablePercentAssumed: json['isMarketablePercentAssumed'] is bool
          ? json['isMarketablePercentAssumed'] as bool
          : true,
      effectivePostHarvestLossPercent:
          json['effectivePostHarvestLossPercent'] is num
              ? (json['effectivePostHarvestLossPercent'] as num).toDouble()
              : 0.0,
      isPostHarvestLossAssumed: json['isPostHarvestLossAssumed'] is bool
          ? json['isPostHarvestLossAssumed'] as bool
          : true,
      baseOperationalCostPerCycleIdr:
          json['baseOperationalCostPerCycleIdr'] is num
              ? (json['baseOperationalCostPerCycleIdr'] as num).toDouble()
              : 0.0,
      variableCostPerSellableKgIdr: json['variableCostPerSellableKgIdr'] is num
          ? (json['variableCostPerSellableKgIdr'] as num).toDouble()
          : 0.0,
      operationalBreakdowns: rawOpBreakdowns is List
          ? rawOpBreakdowns
              .whereType<Map>()
              .map(
                (item) => SpaceCostLineBreakdown.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      investmentSummary: rawInvSummary is Map
          ? SpaceInvestmentSummary.fromJson(
              Map<String, dynamic>.from(rawInvSummary),
            )
          : const SpaceInvestmentSummary(),
      scenarios: rawScenarios is List
          ? rawScenarios
              .whereType<Map>()
              .map(
                (item) => SpaceProfitScenarioResult.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      priceSnapshot: rawPrice is Map
          ? SpaceSellingPriceSpec.fromJson(Map<String, dynamic>.from(rawPrice))
          : null,
      specIdSnapshot: json['specIdSnapshot'] is String
          ? json['specIdSnapshot'] as String
          : null,
      capacityStatusSnapshot: SpaceValidationStatus.fromKey(
        (json['capacityStatusSnapshot'] ?? '').toString(),
      ),
      yieldStatusSnapshot: SpaceValidationStatus.fromKey(
        (json['yieldStatusSnapshot'] ?? '').toString(),
      ),
      sourceSummaries: _readStringList(json['sourceSummaries']),
      formulas: _readStringList(json['formulas']),
      assumptions: _readStringList(json['assumptions']),
      warnings: _readStringList(json['warnings']),
    );
  }

  static List<String> _readStringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((item) => item.toString()).toList();
  }
}

/// Rincian ketidakkonsistenan atribut aset pada satu `sharedAssetGroupId`.
class SpaceSharedAssetConflict {
  /// Pengenal grup aset bersama yang sudah dinormalisasi (`trim().toLowerCase()`).
  final String groupId;

  /// Nama atribut aset yang bertentangan (mis. `category`, `purchaseCostIdr`,
  /// `salvageValueIdr`, `usableCycles`, `depreciationBasis`, `usefulLifeYears`,
  /// `cyclesPerYear`).
  final String attributeName;

  /// Penjelasan perbedaan nilai antar rencana tanpa memilih nilai secara otomatis.
  final String message;

  const SpaceSharedAssetConflict({
    required this.groupId,
    required this.attributeName,
    required this.message,
  });
}

/// Hasil validasi alokasi dan konsistensi atribut aset bersama
/// (`sharedAssetGroupId`) lintas rencana paralel.
class SpaceSharedAssetValidationResult {
  final Map<String, double> totalAllocationPercentByGroup;
  final List<String> errors;
  final List<String> warnings;
  final List<SpaceSharedAssetConflict> conflicts;

  const SpaceSharedAssetValidationResult({
    this.totalAllocationPercentByGroup = const {},
    this.errors = const [],
    this.warnings = const [],
    this.conflicts = const [],
  });

  bool get isValid => errors.isEmpty && conflicts.isEmpty;
}
