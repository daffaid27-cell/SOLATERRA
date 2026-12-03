// Model deterministik untuk Analisis Kebutuhan Listrik (AI Smart Garden Planner V2).
//
// Seluruh perhitungan daya dan energi dilakukan di Dart berdasarkan spesifikasi
// perangkat yang dikonfirmasi pengguna. Tidak memuat instruksi penyambungan
// kabel DIY atau penentuan ukuran kabel/proteksi final tanpa standar lapangan.

enum GardenElectricalDeviceCategory {
  growLight('grow_light', 'Grow Light', 'Zona Atas (Pencahayaan)'),
  waterPump('water_pump', 'Pompa Air', 'Zona Bawah (Reservoir / Basah)'),
  timer('timer', 'Timer Otomatis', 'Zona Kering (Kontrol / Terlindung)'),
  other('other', 'Perangkat Pendukung Lain', 'Zona Kering / Pendukung');

  final String apiValue;
  final String displayName;
  final String defaultZone;

  const GardenElectricalDeviceCategory(
    this.apiValue,
    this.displayName,
    this.defaultZone,
  );

  static GardenElectricalDeviceCategory fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final value in values) {
      if (value.apiValue == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return GardenElectricalDeviceCategory.other;
  }
}

/// Satu jenis perangkat listrik kebun dengan spesifikasi yang dikonfirmasi pengguna.
class GardenElectricalDevice {
  final String id;
  final String name;
  final GardenElectricalDeviceCategory category;
  final double wattage;
  final int quantity;
  final double hoursPerDay;
  final String zoneLabel;

  const GardenElectricalDevice({
    required this.id,
    required this.name,
    required this.category,
    required this.wattage,
    this.quantity = 1,
    required this.hoursPerDay,
    String? zoneLabel,
  }) : zoneLabel = zoneLabel ?? '';

  String get effectiveZoneLabel =>
      zoneLabel.trim().isNotEmpty ? zoneLabel.trim() : category.defaultZone;

  GardenElectricalDevice copyWith({
    String? id,
    String? name,
    GardenElectricalDeviceCategory? category,
    double? wattage,
    int? quantity,
    double? hoursPerDay,
    String? zoneLabel,
  }) {
    return GardenElectricalDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      wattage: wattage ?? this.wattage,
      quantity: quantity ?? this.quantity,
      hoursPerDay: hoursPerDay ?? this.hoursPerDay,
      zoneLabel: zoneLabel ?? this.zoneLabel,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.apiValue,
        'wattage': wattage,
        'quantity': quantity,
        'hoursPerDay': hoursPerDay,
        'zoneLabel': zoneLabel,
      };

  factory GardenElectricalDevice.fromJson(Map<String, dynamic> json) {
    final category =
        GardenElectricalDeviceCategory.fromKey(json['category'] as String?);
    return GardenElectricalDevice(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? category.displayName).toString(),
      category: category,
      wattage: json['wattage'] is num ? (json['wattage'] as num).toDouble() : 0,
      quantity: json['quantity'] is num ? (json['quantity'] as num).toInt() : 1,
      hoursPerDay: json['hoursPerDay'] is num
          ? (json['hoursPerDay'] as num).toDouble()
          : 0,
      zoneLabel: json['zoneLabel'] is String ? json['zoneLabel'] as String : '',
    );
  }
}

/// Input perhitungan kebutuhan listrik kebun.
class GardenElectricalCalculationInput {
  final List<GardenElectricalDevice> devices;

  /// Tarif listrik per kWh dalam Rupiah (opsional — tidak pernah dikarang).
  final double? electricityTariffPerKwhIdr;
  final String tariffSourceNote;
  final int daysPerMonth;

  const GardenElectricalCalculationInput({
    this.devices = const [],
    this.electricityTariffPerKwhIdr,
    this.tariffSourceNote = '',
    this.daysPerMonth = 30,
  });

  GardenElectricalCalculationInput copyWith({
    List<GardenElectricalDevice>? devices,
    double? electricityTariffPerKwhIdr,
    bool clearTariff = false,
    String? tariffSourceNote,
    int? daysPerMonth,
  }) {
    return GardenElectricalCalculationInput(
      devices: devices ?? this.devices,
      electricityTariffPerKwhIdr: clearTariff
          ? null
          : (electricityTariffPerKwhIdr ?? this.electricityTariffPerKwhIdr),
      tariffSourceNote: tariffSourceNote ?? this.tariffSourceNote,
      daysPerMonth: daysPerMonth ?? this.daysPerMonth,
    );
  }

  Map<String, dynamic> toJson() => {
        'devices': devices.map((d) => d.toJson()).toList(),
        'electricityTariffPerKwhIdr': electricityTariffPerKwhIdr,
        'tariffSourceNote': tariffSourceNote,
        'daysPerMonth': daysPerMonth,
      };

  factory GardenElectricalCalculationInput.fromJson(Map<String, dynamic> json) {
    final rawDevices = json['devices'];
    return GardenElectricalCalculationInput(
      devices: rawDevices is List
          ? rawDevices
              .whereType<Map>()
              .map((item) => GardenElectricalDevice.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
      electricityTariffPerKwhIdr: json['electricityTariffPerKwhIdr'] is num
          ? (json['electricityTariffPerKwhIdr'] as num).toDouble()
          : null,
      tariffSourceNote: json['tariffSourceNote'] is String
          ? json['tariffSourceNote'] as String
          : '',
      daysPerMonth: json['daysPerMonth'] is num
          ? (json['daysPerMonth'] as num).toInt()
          : 30,
    );
  }
}

/// Rincian daya dan energi per perangkat.
class GardenElectricalDeviceBreakdown {
  final GardenElectricalDevice device;
  final double totalWatt;
  final double dailyEnergyWh;
  final double dailyEnergyKwh;
  final double monthlyEnergyKwh;

  const GardenElectricalDeviceBreakdown({
    required this.device,
    required this.totalWatt,
    required this.dailyEnergyWh,
    required this.dailyEnergyKwh,
    required this.monthlyEnergyKwh,
  });
}

/// Hasil perhitungan deterministik kebutuhan listrik kebun.
class GardenElectricalCalculationResult {
  final double totalInstalledWatt;
  final double dailyEnergyWh;
  final double dailyEnergyKwh;
  final double monthlyEnergyKwh;
  final double? monthlyCostIdr;
  final double? tariffPerKwhIdr;
  final int daysPerMonth;
  final List<GardenElectricalDeviceBreakdown> deviceBreakdowns;
  final List<String> validationErrors;
  final List<String> missingDataPrompts;
  final List<String> safetyWarnings;
  final List<String> formulas;

  const GardenElectricalCalculationResult({
    this.totalInstalledWatt = 0,
    this.dailyEnergyWh = 0,
    this.dailyEnergyKwh = 0,
    this.monthlyEnergyKwh = 0,
    this.monthlyCostIdr,
    this.tariffPerKwhIdr,
    this.daysPerMonth = 30,
    this.deviceBreakdowns = const [],
    this.validationErrors = const [],
    this.missingDataPrompts = const [],
    this.safetyWarnings = const [],
    this.formulas = const [],
  });

  bool get hasDevices => deviceBreakdowns.isNotEmpty;
}
