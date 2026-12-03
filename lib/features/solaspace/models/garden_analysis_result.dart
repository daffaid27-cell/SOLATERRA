// Model respons terstruktur dari endpoint `/garden-analyze` untuk fitur
// AI Smart Garden Planner pada SOLASPACE.
//
// Seluruh field dirancang agar ringkas, jujur terhadap keterbatasan foto,
// dan dipisahkan sepenuhnya dari model SOLACARE maupun SOLASPACE manual.

import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';

const String kGardenDimensionDisclaimer =
    'AI tidak dapat mengukur dimensi ruang secara presisi hanya dari foto. '
    'Rekomendasi menggunakan perkiraan ukuran yang Anda masukkan. '
    'Ukur ulang dengan meteran sebelum membeli atau memasang peralatan.';

const String kGardenDefaultGeneralDisclaimer =
    'Rekomendasi bersifat panduan perencanaan awal dan bukan pengganti '
    'pemeriksaan teknis struktur bangunan atau instalasi listrik di lokasi.';

List<String> _parseStringList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<String>()
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}

String _parseNonEmptyString(dynamic raw, [String fallback = '']) {
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return fallback;
}

Map<String, dynamic> _parseMap(dynamic raw) {
  if (raw is Map) {
    return Map<String, dynamic>.from(raw);
  }
  return const {};
}

/// Sistem kebun utama yang direkomendasikan AI.
class GardenRecommendedSystem {
  final String name;
  final String category;
  final String suitabilityReason;
  final String difficultyLevel;
  final String spaceUsageNote;

  const GardenRecommendedSystem({
    required this.name,
    required this.category,
    required this.suitabilityReason,
    required this.difficultyLevel,
    required this.spaceUsageNote,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'category': category,
        'suitabilityReason': suitabilityReason,
        'difficultyLevel': difficultyLevel,
        'spaceUsageNote': spaceUsageNote,
      };

  factory GardenRecommendedSystem.fromJson(Map<String, dynamic> json) {
    return GardenRecommendedSystem(
      name: _parseNonEmptyString(json['name'], 'Sistem Kebun Rekomendasi'),
      category: _parseNonEmptyString(json['category'], 'kombinasi'),
      suitabilityReason: _parseNonEmptyString(json['suitabilityReason']),
      difficultyLevel: _parseNonEmptyString(json['difficultyLevel'], 'pemula'),
      spaceUsageNote: _parseNonEmptyString(json['spaceUsageNote']),
    );
  }
}

/// Alternatif sistem kebun lain yang masih relevan dengan lokasi.
class GardenAlternativeSystem {
  final String name;
  final String reason;
  final String tradeOff;

  const GardenAlternativeSystem({
    required this.name,
    required this.reason,
    required this.tradeOff,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'reason': reason,
        'tradeOff': tradeOff,
      };

  factory GardenAlternativeSystem.fromJson(Map<String, dynamic> json) {
    return GardenAlternativeSystem(
      name: _parseNonEmptyString(json['name']),
      reason: _parseNonEmptyString(json['reason']),
      tradeOff: _parseNonEmptyString(json['tradeOff']),
    );
  }
}

/// Rekomendasi tanaman yang cocok dengan kondisi ruang dan sistem.
class GardenSuitablePlant {
  final String name;
  final String reason;
  final String careNote;

  const GardenSuitablePlant({
    required this.name,
    required this.reason,
    required this.careNote,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'reason': reason,
        'careNote': careNote,
      };

  factory GardenSuitablePlant.fromJson(Map<String, dynamic> json) {
    return GardenSuitablePlant(
      name: _parseNonEmptyString(json['name']),
      reason: _parseNonEmptyString(json['reason']),
      careNote: _parseNonEmptyString(json['careNote']),
    );
  }
}

/// Kebutuhan rak dan wadah tanam.
class GardenRackAndContainerNeeds {
  final String summary;
  final List<String> items;

  const GardenRackAndContainerNeeds({
    required this.summary,
    this.items = const [],
  });

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'items': items,
      };

  factory GardenRackAndContainerNeeds.fromJson(Map<String, dynamic> json) {
    return GardenRackAndContainerNeeds(
      summary: _parseNonEmptyString(json['summary']),
      items: _parseStringList(json['items']),
    );
  }
}

/// Kebutuhan lampu tanam (grow light).
class GardenGrowLightNeeds {
  final bool isRequired;
  final String summary;
  final List<String> specifications;
  final String placementNote;

  const GardenGrowLightNeeds({
    required this.isRequired,
    required this.summary,
    this.specifications = const [],
    this.placementNote = '',
  });

  Map<String, dynamic> toJson() => {
        'isRequired': isRequired,
        'summary': summary,
        'specifications': specifications,
        'placementNote': placementNote,
      };

  factory GardenGrowLightNeeds.fromJson(Map<String, dynamic> json) {
    return GardenGrowLightNeeds(
      isRequired: json['isRequired'] == true,
      summary: _parseNonEmptyString(json['summary']),
      specifications: _parseStringList(json['specifications']),
      placementNote: _parseNonEmptyString(json['placementNote']),
    );
  }
}

/// Kebutuhan listrik dan proteksi kelistrikan.
class GardenElectricalNeeds {
  final bool isElectricityRequired;
  final String summary;
  final List<String> requirements;
  final List<String> safetyNotes;

  const GardenElectricalNeeds({
    required this.isElectricityRequired,
    required this.summary,
    this.requirements = const [],
    this.safetyNotes = const [],
  });

  Map<String, dynamic> toJson() => {
        'isElectricityRequired': isElectricityRequired,
        'summary': summary,
        'requirements': requirements,
        'safetyNotes': safetyNotes,
      };

  factory GardenElectricalNeeds.fromJson(Map<String, dynamic> json) {
    return GardenElectricalNeeds(
      isElectricityRequired: json['isElectricityRequired'] == true,
      summary: _parseNonEmptyString(json['summary']),
      requirements: _parseStringList(json['requirements']),
      safetyNotes: _parseStringList(json['safetyNotes']),
    );
  }
}

/// Kebutuhan air, drainase, dan pompa (bila diperlukan).
class GardenWaterAndPumpNeeds {
  final bool isPumpRequired;
  final String irrigationType;
  final String summary;
  final List<String> items;

  const GardenWaterAndPumpNeeds({
    required this.isPumpRequired,
    required this.irrigationType,
    required this.summary,
    this.items = const [],
  });

  Map<String, dynamic> toJson() => {
        'isPumpRequired': isPumpRequired,
        'irrigationType': irrigationType,
        'summary': summary,
        'items': items,
      };

  factory GardenWaterAndPumpNeeds.fromJson(Map<String, dynamic> json) {
    return GardenWaterAndPumpNeeds(
      isPumpRequired: json['isPumpRequired'] == true,
      irrigationType: _parseNonEmptyString(json['irrigationType'], 'Manual'),
      summary: _parseNonEmptyString(json['summary']),
      items: _parseStringList(json['items']),
    );
  }
}

/// Hasil lengkap analisis AI Smart Garden Planner.
class GardenAnalysisResult {
  final bool isPhotoSufficient;
  final List<String> photoQualityNotes;
  final DetectedGardenLocationType detectedLocationType;
  final String detectedLocationConfidence;
  final bool isLocationUncertain;
  final String detectedLocationReason;
  final String locationSummary;
  final List<String> locationPotentials;
  final List<String> locationConstraints;
  final GardenDimensionEstimation? dimensionEstimation;
  final GardenRecommendedSystem recommendedSystem;
  final List<GardenAlternativeSystem> alternativeSystems;
  final List<GardenSuitablePlant> suitablePlants;
  final GardenRackAndContainerNeeds rackAndContainerNeeds;
  final GardenGrowLightNeeds growLightNeeds;
  final GardenElectricalNeeds electricalNeeds;
  final GardenWaterAndPumpNeeds waterAndPumpNeeds;
  final List<String> supportingEquipment;
  final List<String> safetyNotes;
  final List<String> installationSteps;
  final List<String> assumptions;
  final String dimensionDisclaimer;
  final String generalDisclaimer;

  const GardenAnalysisResult({
    required this.isPhotoSufficient,
    this.photoQualityNotes = const [],
    this.detectedLocationType = DetectedGardenLocationType.belumDapatDipastikan,
    this.detectedLocationConfidence = 'rendah',
    this.isLocationUncertain = false,
    this.detectedLocationReason = '',
    required this.locationSummary,
    this.locationPotentials = const [],
    this.locationConstraints = const [],
    this.dimensionEstimation,
    required this.recommendedSystem,
    this.alternativeSystems = const [],
    this.suitablePlants = const [],
    required this.rackAndContainerNeeds,
    required this.growLightNeeds,
    required this.electricalNeeds,
    required this.waterAndPumpNeeds,
    this.supportingEquipment = const [],
    this.safetyNotes = const [],
    this.installationSteps = const [],
    this.assumptions = const [],
    this.dimensionDisclaimer = kGardenDimensionDisclaimer,
    this.generalDisclaimer = kGardenDefaultGeneralDisclaimer,
  });

  Map<String, dynamic> toJson() => {
        'isPhotoSufficient': isPhotoSufficient,
        'photoQualityNotes': photoQualityNotes,
        'detectedLocationType': detectedLocationType.apiValue,
        'detectedLocationConfidence': detectedLocationConfidence,
        'isLocationUncertain': isLocationUncertain,
        'detectedLocationReason': detectedLocationReason,
        'locationSummary': locationSummary,
        'locationPotentials': locationPotentials,
        'locationConstraints': locationConstraints,
        'dimensionEstimation': dimensionEstimation?.toJson(),
        'recommendedSystem': recommendedSystem.toJson(),
        'alternativeSystems':
            alternativeSystems.map((item) => item.toJson()).toList(),
        'suitablePlants': suitablePlants.map((item) => item.toJson()).toList(),
        'rackAndContainerNeeds': rackAndContainerNeeds.toJson(),
        'growLightNeeds': growLightNeeds.toJson(),
        'electricalNeeds': electricalNeeds.toJson(),
        'waterAndPumpNeeds': waterAndPumpNeeds.toJson(),
        'supportingEquipment': supportingEquipment,
        'safetyNotes': safetyNotes,
        'installationSteps': installationSteps,
        'assumptions': assumptions,
        'dimensionDisclaimer': dimensionDisclaimer,
        'generalDisclaimer': generalDisclaimer,
      };

  factory GardenAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawAlternatives = json['alternativeSystems'];
    final alternatives = rawAlternatives is List
        ? rawAlternatives
            .whereType<Map>()
            .map((item) =>
                GardenAlternativeSystem.fromJson(Map<String, dynamic>.from(item)))
            .where((item) => item.name.isNotEmpty)
            .toList()
        : const <GardenAlternativeSystem>[];

    final rawPlants = json['suitablePlants'];
    final seenSolanaceae = <String>{};
    final plants = <GardenSuitablePlant>[];
    var filteredNonSolanaceaeCount = 0;
    if (rawPlants is List) {
      for (final item in rawPlants) {
        if (item is! Map) continue;
        final parsedPlant =
            GardenSuitablePlant.fromJson(Map<String, dynamic>.from(item));
        if (parsedPlant.name.isEmpty) continue;
        final canonical =
            GardenPlantPreferences.normalizeAllowedPlant(parsedPlant.name);
        if (canonical == null) {
          filteredNonSolanaceaeCount++;
          continue;
        }
        if (seenSolanaceae.add(canonical)) {
          plants.add(
            GardenSuitablePlant(
              name: canonical,
              reason: parsedPlant.reason,
              careNote: parsedPlant.careNote,
            ),
          );
        }
      }
    }

    final assumptions = _parseStringList(json['assumptions']).toList();
    if (filteredNonSolanaceaeCount > 0 &&
        !assumptions.any(
          (a) => a.toLowerCase().contains('di luar famili solanaceae'),
        )) {
      assumptions.add(
        'Validasi ruang lingkup SOLATERRA menyaring $filteredNonSolanaceaeCount '
        'usulan tanaman di luar famili Solanaceae target.',
      );
    }

    final detectedLoc = DetectedGardenLocationType.fromApiValue(
      json['detectedLocationType'] as String?,
    );
    final rawLocConf =
        _parseNonEmptyString(json['detectedLocationConfidence'], 'rendah')
            .toLowerCase();
    final isPhotoSufficient = json['isPhotoSufficient'] != false;
    final isLocUncertain = json['isLocationUncertain'] == true ||
        detectedLoc == DetectedGardenLocationType.belumDapatDipastikan ||
        !isPhotoSufficient;
    final locConf = isLocUncertain
        ? 'rendah'
        : (rawLocConf == 'tinggi' || rawLocConf == 'sedang'
            ? rawLocConf
            : 'rendah');
    final locReason = _parseNonEmptyString(json['detectedLocationReason']);

    var safetyNotes = _parseStringList(json['safetyNotes']);
    // Penjagaan kontekstual defensif: jangan tampilkan peringatan beban struktur
    // balkon/rooftop jika lokasi terdeteksi indoor/kamar/ruang kosong/halaman.
    if (detectedLoc.isIndoorOrGround) {
      safetyNotes = safetyNotes
          .where(
            (n) =>
                !(RegExp(r'balkon|rooftop', caseSensitive: false).hasMatch(n) &&
                    RegExp(r'beban|struktur', caseSensitive: false)
                        .hasMatch(n)),
          )
          .toList();
    }

    final rawDimEst = json['dimensionEstimation'];
    final dimEstimation = rawDimEst is Map
        ? GardenDimensionEstimation.fromJson(
            Map<String, dynamic>.from(rawDimEst),
          )
        : null;

    final rawDimDisclaimer = _parseNonEmptyString(json['dimensionDisclaimer']);
    final rawGenDisclaimer = _parseNonEmptyString(json['generalDisclaimer']);

    return GardenAnalysisResult(
      isPhotoSufficient: isPhotoSufficient,
      photoQualityNotes: _parseStringList(json['photoQualityNotes']),
      detectedLocationType: detectedLoc,
      detectedLocationConfidence: locConf,
      isLocationUncertain: isLocUncertain,
      detectedLocationReason: locReason,
      locationSummary: _parseNonEmptyString(
        json['locationSummary'],
        'Ringkasan lokasi tidak tersedia.',
      ),
      locationPotentials: _parseStringList(json['locationPotentials']),
      locationConstraints: _parseStringList(json['locationConstraints']),
      dimensionEstimation: dimEstimation,
      recommendedSystem:
          GardenRecommendedSystem.fromJson(_parseMap(json['recommendedSystem'])),
      alternativeSystems: alternatives,
      suitablePlants: plants,
      rackAndContainerNeeds: GardenRackAndContainerNeeds.fromJson(
        _parseMap(json['rackAndContainerNeeds']),
      ),
      growLightNeeds:
          GardenGrowLightNeeds.fromJson(_parseMap(json['growLightNeeds'])),
      electricalNeeds:
          GardenElectricalNeeds.fromJson(_parseMap(json['electricalNeeds'])),
      waterAndPumpNeeds:
          GardenWaterAndPumpNeeds.fromJson(_parseMap(json['waterAndPumpNeeds'])),
      supportingEquipment: _parseStringList(json['supportingEquipment']),
      safetyNotes: safetyNotes,
      installationSteps: _parseStringList(json['installationSteps']),
      assumptions: assumptions,
      dimensionDisclaimer: rawDimDisclaimer.isNotEmpty
          ? rawDimDisclaimer
          : kGardenDimensionDisclaimer,
      generalDisclaimer: rawGenDisclaimer.isNotEmpty
          ? rawGenDisclaimer
          : kGardenDefaultGeneralDisclaimer,
    );
  }
}
