// Model input dan enum terkontrol untuk fitur AI Smart Garden Planner
// pada modul SOLASPACE.
//
// Seluruh parameter lokasi dan utilitas bersifat OPSIONAL agar foto lokasi
// menjadi input utama dan AI mengenali jenis lokasi secara objektif dari foto.

import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';

/// Jenis lokasi yang dideteksi AI langsung dari foto lokasi.
enum DetectedGardenLocationType {
  indoor('indoor', 'Ruangan Indoor'),
  kamar('kamar', 'Kamar'),
  ruangKosong('ruang_kosong', 'Ruang Kosong'),
  balkon('balkon', 'Balkon'),
  teras('teras', 'Teras'),
  rooftop('rooftop', 'Rooftop'),
  halaman('halaman', 'Halaman'),
  areaTerbukaLainnya('area_terbuka_lainnya', 'Area Terbuka Lainnya'),
  belumDapatDipastikan('belum_dapat_dipastikan', 'Belum Dapat Dipastikan');

  final String apiValue;
  final String displayName;

  const DetectedGardenLocationType(this.apiValue, this.displayName);

  bool get requiresStructuralLoadWarning =>
      this == DetectedGardenLocationType.balkon ||
      this == DetectedGardenLocationType.rooftop;

  bool get isIndoorSpace =>
      this == DetectedGardenLocationType.indoor ||
      this == DetectedGardenLocationType.kamar ||
      this == DetectedGardenLocationType.ruangKosong;

  bool get isIndoorOrGround =>
      isIndoorSpace ||
      this == DetectedGardenLocationType.halaman ||
      this == DetectedGardenLocationType.areaTerbukaLainnya;

  static DetectedGardenLocationType fromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final value in values) {
      if (value.apiValue == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return DetectedGardenLocationType.belumDapatDipastikan;
  }
}

/// Pilihan jenis lokasi opsional apabila pengguna ingin menambahkan konteks manual.
enum GardenLocationType {
  indoor('indoor', 'Indoor'),
  balkon('balkon', 'Balkon'),
  halaman('halaman', 'Halaman'),
  rooftop('rooftop', 'Rooftop'),
  lahanTerbuka('lahan_terbuka', 'Lahan Terbuka');

  final String apiValue;
  final String displayName;

  const GardenLocationType(this.apiValue, this.displayName);

  bool get requiresStructuralLoadWarning =>
      this == GardenLocationType.rooftop || this == GardenLocationType.balkon;

  static GardenLocationType? tryFromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final value in values) {
      if (value.apiValue == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  static GardenLocationType fromApiValue(String? raw) {
    return tryFromApiValue(raw) ?? GardenLocationType.halaman;
  }
}

enum GardenLightCondition {
  minim('minim', 'Minim (<2 jam)'),
  parsial('parsial', 'Parsial (2–5 jam)'),
  penuh('penuh', 'Penuh (>5 jam)'),
  tidakYakin('tidak_yakin', 'Tidak Yakin');

  final String apiValue;
  final String displayName;

  const GardenLightCondition(this.apiValue, this.displayName);

  static GardenLightCondition? tryFromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final value in values) {
      if (value.apiValue == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  static GardenLightCondition fromApiValue(String? raw) {
    return tryFromApiValue(raw) ?? GardenLightCondition.tidakYakin;
  }
}

enum GardenPowerAvailability {
  tersediaDekat('tersedia_dekat', 'Tersedia Dekat'),
  kabelTambahan('kabel_tambahan', 'Perlu Kabel Tambahan'),
  tidakTersedia('tidak_tersedia', 'Tidak Tersedia'),
  belumDiketahui('belum_diketahui', 'Belum Diketahui');

  final String apiValue;
  final String displayName;

  const GardenPowerAvailability(this.apiValue, this.displayName);

  static GardenPowerAvailability? tryFromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final value in values) {
      if (value.apiValue == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  static GardenPowerAvailability fromApiValue(String? raw) {
    return tryFromApiValue(raw) ?? GardenPowerAvailability.belumDiketahui;
  }
}

enum GardenWaterAvailability {
  dekatKeran('dekat_keran', 'Dekat Keran'),
  manual('manual', 'Manual (Siram/Ember)'),
  terbatas('terbatas', 'Terbatas'),
  belumDiketahui('belum_diketahui', 'Belum Diketahui');

  final String apiValue;
  final String displayName;

  const GardenWaterAvailability(this.apiValue, this.displayName);

  static GardenWaterAvailability? tryFromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final value in values) {
      if (value.apiValue == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  static GardenWaterAvailability fromApiValue(String? raw) {
    return tryFromApiValue(raw) ?? GardenWaterAvailability.belumDiketahui;
  }
}

/// Daftar resmi 7 komoditas famili Solanaceae yang diizinkan pada SOLATERRA
/// AI Smart Garden Planner. Tanaman di luar daftar ini dilarang direkomendasikan.
class GardenPlantPreferences {
  GardenPlantPreferences._();

  static const String freeRecommendationLabel = 'Bebas Rekomendasi AI';

  static const List<String> selectablePlants = [
    'Cabai Merah Besar',
    'Cabai Rawit',
    'Tomat Determinate',
    'Tomat Indeterminate',
    'Terong Ungu',
    'Kentang Konsumsi',
    'Paprika',
  ];

  static final Map<String, String> _canonicalByLower = {
    for (final name in selectablePlants) name.toLowerCase(): name,
  };

  /// Mengembalikan nama kanonis salah satu dari 7 komoditas Solanaceae bila
  /// cocok (case-insensitive), atau `null` jika berada di luar daftar.
  static String? normalizeAllowedPlant(String? raw) {
    if (raw == null) return null;
    final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
    if (normalized.isEmpty) return null;
    return _canonicalByLower[normalized];
  }

  /// `true` hanya jika [raw] termasuk 7 komoditas Solanaceae target SOLATERRA.
  static bool isAllowedSolanaceae(String? raw) =>
      normalizeAllowedPlant(raw) != null;

  static const double minDimensionM = 0.2;
  static const double maxDimensionM = 1000.0;
  static const double minHeightM = 0.5;
  static const double maxHeightM = 50.0;
}

/// Input opsional pengguna untuk permintaan analisis AI Smart Garden Planner.
///
/// Seluruh field bersifat opsional agar pengguna cukup mengunggah foto lokasi
/// tanpa harus memilih jenis lokasi, mengisi dimensi, atau informasi teknis lain.
class GardenPlannerInput {
  final GardenLocationType? locationType;
  final double? estimatedLengthM;
  final double? estimatedWidthM;
  final double? estimatedHeightM;
  final DimensionReference? dimensionReference;
  final GardenLightCondition? lightCondition;
  final GardenPowerAvailability? powerAvailability;
  final GardenWaterAvailability? waterAvailability;
  final List<String> desiredPlants;

  const GardenPlannerInput({
    this.locationType,
    this.estimatedLengthM,
    this.estimatedWidthM,
    this.estimatedHeightM,
    this.dimensionReference,
    this.lightCondition,
    this.powerAvailability,
    this.waterAvailability,
    this.desiredPlants = const [],
  });

  bool get hasManualLengthAndWidth =>
      estimatedLengthM != null && estimatedWidthM != null;

  double? get estimatedAreaSqm =>
      hasManualLengthAndWidth ? estimatedLengthM! * estimatedWidthM! : null;

  bool get isFreePlantRecommendation => desiredPlants.isEmpty;

  String get desiredPlantsSummary => desiredPlants.isEmpty
      ? GardenPlantPreferences.freeRecommendationLabel
      : desiredPlants.join(', ');

  /// Validasi input opsional pengguna sebelum dikirim ke backend AI.
  /// Seluruh field boleh kosong; validasi hanya dijalankan pada field yang diisi.
  List<String> validate() {
    final errors = <String>[];
    if (estimatedLengthM != null) {
      final l = estimatedLengthM!;
      if (!l.isFinite ||
          l < GardenPlantPreferences.minDimensionM ||
          l > GardenPlantPreferences.maxDimensionM) {
        errors.add(
          'Perkiraan panjang harus antara ${GardenPlantPreferences.minDimensionM} m '
          'hingga ${GardenPlantPreferences.maxDimensionM.toInt()} m.',
        );
      }
    }
    if (estimatedWidthM != null) {
      final w = estimatedWidthM!;
      if (!w.isFinite ||
          w < GardenPlantPreferences.minDimensionM ||
          w > GardenPlantPreferences.maxDimensionM) {
        errors.add(
          'Perkiraan lebar harus antara ${GardenPlantPreferences.minDimensionM} m '
          'hingga ${GardenPlantPreferences.maxDimensionM.toInt()} m.',
        );
      }
    }
    if (estimatedHeightM != null) {
      final h = estimatedHeightM!;
      if (!h.isFinite ||
          h < GardenPlantPreferences.minHeightM ||
          h > GardenPlantPreferences.maxHeightM) {
        errors.add(
          'Perkiraan tinggi (opsional) harus antara '
          '${GardenPlantPreferences.minHeightM} m hingga '
          '${GardenPlantPreferences.maxHeightM.toInt()} m.',
        );
      }
    }
    if (dimensionReference != null) {
      errors.addAll(dimensionReference!.validate());
    }
    for (final rawPlant in desiredPlants) {
      final trimmed = rawPlant.trim();
      if (trimmed.isEmpty ||
          trimmed == GardenPlantPreferences.freeRecommendationLabel) {
        continue;
      }
      if (!GardenPlantPreferences.isAllowedSolanaceae(trimmed)) {
        errors.add(
          'Tanaman "$trimmed" berada di luar ruang lingkup Solanaceae SOLATERRA. '
          'Pilih dari: ${GardenPlantPreferences.selectablePlants.join(', ')}.',
        );
      }
    }
    return errors;
  }

  /// Payload konteks opsional yang dikirim bersama foto Base64 ke `/garden-analyze`.
  /// Field yang tidak diisi pengguna TIDAK dikirim (tidak pernah mengirim default buatan).
  Map<String, dynamic> toApiPayload() {
    final seen = <String>{};
    final cleanPlants = <String>[];
    for (final raw in desiredPlants) {
      final canonical = GardenPlantPreferences.normalizeAllowedPlant(raw);
      if (canonical != null && seen.add(canonical)) {
        cleanPlants.add(canonical);
      }
    }

    return {
      if (locationType != null) 'locationType': locationType!.apiValue,
      if (estimatedLengthM != null) 'estimatedLengthM': estimatedLengthM,
      if (estimatedWidthM != null) 'estimatedWidthM': estimatedWidthM,
      if (estimatedHeightM != null) 'estimatedHeightM': estimatedHeightM,
      if (dimensionReference != null && dimensionReference!.hasValidReference)
        'dimensionReference': dimensionReference!.toJson(),
      if (lightCondition != null) 'lightCondition': lightCondition!.apiValue,
      if (powerAvailability != null)
        'powerAvailability': powerAvailability!.apiValue,
      if (waterAvailability != null)
        'waterAvailability': waterAvailability!.apiValue,
      if (cleanPlants.isNotEmpty) 'desiredPlants': cleanPlants,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'locationType': locationType?.apiValue,
      'estimatedLengthM': estimatedLengthM,
      'estimatedWidthM': estimatedWidthM,
      'estimatedHeightM': estimatedHeightM,
      'dimensionReference': dimensionReference?.toJson(),
      'lightCondition': lightCondition?.apiValue,
      'powerAvailability': powerAvailability?.apiValue,
      'waterAvailability': waterAvailability?.apiValue,
      'desiredPlants': desiredPlants,
    };
  }

  factory GardenPlannerInput.fromJson(Map<String, dynamic> json) {
    final rawLength = json['estimatedLengthM'];
    final rawWidth = json['estimatedWidthM'];
    final rawHeight = json['estimatedHeightM'];
    final rawRef = json['dimensionReference'];

    double? parseNullableDouble(dynamic value) {
      if (value == null) return null;
      if (value is num && value.isFinite) return value.toDouble();
      if (value is String && value.trim().isNotEmpty) {
        final parsed = double.tryParse(value.replaceAll(',', '.'));
        if (parsed != null && parsed.isFinite) return parsed;
      }
      return null;
    }

    final rawPlants = json['desiredPlants'];
    final plants = rawPlants is List
        ? rawPlants
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    return GardenPlannerInput(
      locationType:
          GardenLocationType.tryFromApiValue(json['locationType'] as String?),
      estimatedLengthM: parseNullableDouble(rawLength),
      estimatedWidthM: parseNullableDouble(rawWidth),
      estimatedHeightM: parseNullableDouble(rawHeight),
      dimensionReference: rawRef is Map
          ? DimensionReference.fromJson(Map<String, dynamic>.from(rawRef))
          : null,
      lightCondition: GardenLightCondition.tryFromApiValue(
        json['lightCondition'] as String?,
      ),
      powerAvailability: GardenPowerAvailability.tryFromApiValue(
        json['powerAvailability'] as String?,
      ),
      waterAvailability: GardenWaterAvailability.tryFromApiValue(
        json['waterAvailability'] as String?,
      ),
      desiredPlants: plants,
    );
  }
}
