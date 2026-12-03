// Model Rekomendasi Pembelian Peralatan & Ringkasan Biaya Keseluruhan (V2).
//
// Tidak pernah memuat nama merek/produk, harga, atau tautan toko fiktif.
// Jika belum ada sumber harga nyata, item ditampilkan sebagai spesifikasi
// minimum yang perlu dicari pengguna.

enum GardenEquipmentGroup {
  rackAndStructure('rack_and_structure', 'Rak & Struktur'),
  containersAndPipes('containers_and_pipes', 'Pot / Wadah / Pipa'),
  growLight('grow_light', 'Grow Light'),
  pumpAndReservoir('pump_and_reservoir', 'Pompa & Reservoir'),
  pipesAndConnectors('pipes_and_connectors', 'Pipa & Konektor'),
  nutrientsAndMedia('nutrients_and_media', 'Nutrisi & Media'),
  timerAndInstruments('timer_and_instruments', 'Timer & Alat Ukur'),
  safetyGear('safety_gear', 'Perlengkapan Keselamatan');

  final String key;
  final String displayName;

  const GardenEquipmentGroup(this.key, this.displayName);

  static GardenEquipmentGroup fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final value in values) {
      if (value.key == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return GardenEquipmentGroup.rackAndStructure;
  }
}

/// Catatan kisaran harga yang dimasukkan pengguna atau dari sumber nyata terverifikasi.
class GardenEquipmentPriceEntry {
  final double? priceMinIdr;
  final double? priceMaxIdr;
  final String priceSource;
  final String priceDate;

  const GardenEquipmentPriceEntry({
    this.priceMinIdr,
    this.priceMaxIdr,
    this.priceSource = '',
    this.priceDate = '',
  });

  bool get hasPriceRange =>
      priceMinIdr != null &&
      priceMinIdr!.isFinite &&
      priceMinIdr! >= 0 &&
      (priceMaxIdr == null || (priceMaxIdr!.isFinite && priceMaxIdr! >= priceMinIdr!));

  double? get effectiveMaxIdr => priceMaxIdr ?? priceMinIdr;

  Map<String, dynamic> toJson() => {
        'priceMinIdr': priceMinIdr,
        'priceMaxIdr': priceMaxIdr,
        'priceSource': priceSource,
        'priceDate': priceDate,
      };

  factory GardenEquipmentPriceEntry.fromJson(Map<String, dynamic> json) {
    double? parseNum(dynamic raw) =>
        raw is num && raw.isFinite ? raw.toDouble() : null;
    return GardenEquipmentPriceEntry(
      priceMinIdr: parseNum(json['priceMinIdr']),
      priceMaxIdr: parseNum(json['priceMaxIdr']),
      priceSource:
          json['priceSource'] is String ? (json['priceSource'] as String).trim() : '',
      priceDate:
          json['priceDate'] is String ? (json['priceDate'] as String).trim() : '',
    );
  }
}

/// Satu item rekomendasi kategori/spesifikasi peralatan kebun.
class GardenEquipmentItem {
  final String id;
  final GardenEquipmentGroup group;
  final String categoryOrItemName;
  final String minimumSpec;
  final String quantityLabel;
  final int? quantityCount;
  final String purpose;
  final GardenEquipmentPriceEntry? priceEntry;
  final String economicalAlternative;

  const GardenEquipmentItem({
    required this.id,
    required this.group,
    required this.categoryOrItemName,
    required this.minimumSpec,
    required this.quantityLabel,
    this.quantityCount,
    required this.purpose,
    this.priceEntry,
    required this.economicalAlternative,
  });

  bool get hasVerifiedPrice => priceEntry?.hasPriceRange == true;

  /// `true` apabila belum ada data harga/produk nyata sehingga item berfungsi
  /// sebagai panduan spesifikasi yang perlu dicari pengguna.
  bool get isSpecificationOnly => !hasVerifiedPrice;
}

/// Ringkasan estimasi biaya keseluruhan secara deterministik.
class GardenOverallCostSummary {
  final int totalEquipmentItems;
  final int pricedEquipmentItems;
  final int unpricedEquipmentItems;
  final double equipmentCapitalMinIdr;
  final double equipmentCapitalMaxIdr;
  final double? operationalCostPerCycleIdr;
  final double? investmentDepreciationPerCycleIdr;
  final double? monthlyElectricityCostIdr;
  final List<String> completenessNotes;

  const GardenOverallCostSummary({
    this.totalEquipmentItems = 0,
    this.pricedEquipmentItems = 0,
    this.unpricedEquipmentItems = 0,
    this.equipmentCapitalMinIdr = 0,
    this.equipmentCapitalMaxIdr = 0,
    this.operationalCostPerCycleIdr,
    this.investmentDepreciationPerCycleIdr,
    this.monthlyElectricityCostIdr,
    this.completenessNotes = const [],
  });

  bool get hasCompleteEquipmentPricing =>
      totalEquipmentItems > 0 && unpricedEquipmentItems == 0;
}
