import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';
import 'package:solaterra/features/solaspace/models/garden_economics_models.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_equipment_models.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_water_models.dart';

/// Konstanta status siklus hidup analisis AI Smart Garden Planner.
class GardenAnalysisStatus {
  GardenAnalysisStatus._();

  static const String analyzing = 'Sedang Dianalisis';
  static const String completed = 'Selesai';
  static const String photoInsufficient = 'Foto Kurang Jelas';
  static const String failed = 'Gagal Analisis';
}

/// Entitas riwayat analisis AI Smart Garden Planner yang disimpan secara lokal
/// dan terpisah dari `SpacePlanRecord` (SOLASPACE manual) maupun `CareRecord`.
class GardenPlanRecord {
  final String id;
  final String title;
  final String imagePath;
  final String? cloudPhotoPath;
  final DateTime createdAt;
  final GardenPlannerInput input;
  final String analysisStatus;
  final GardenAnalysisResult? result;
  final String? errorMessage;

  // Field V2 opsional (sepenuhnya kompatibel dengan data riwayat MVP lama).
  final GardenDimensionEstimation? dimensionOverride;
  final GardenEconomicsConfig? economicsConfig;
  final GardenElectricalCalculationInput? electricalInput;
  final GardenWaterCalculationInput? waterInput;
  final Map<String, GardenEquipmentPriceEntry> equipmentPriceOverrides;

  const GardenPlanRecord({
    required this.id,
    required this.title,
    required this.imagePath,
    this.cloudPhotoPath,
    required this.createdAt,
    required this.input,
    required this.analysisStatus,
    this.result,
    this.errorMessage,
    this.dimensionOverride,
    this.economicsConfig,
    this.electricalInput,
    this.waterInput,
    this.equipmentPriceOverrides = const {},
  });

  bool get isAnalyzing => analysisStatus == GardenAnalysisStatus.analyzing;
  bool get isFailed => analysisStatus == GardenAnalysisStatus.failed;
  bool get hasResult => result != null;

  /// Estimasi dimensi efektif (prioritas: koreksi manual pengguna -> hasil AI).
  GardenDimensionEstimation? get effectiveDimensionEstimation =>
      dimensionOverride ?? result?.dimensionEstimation;

  /// Label jenis lokasi efektif (prioritas: hasil deteksi AI -> pilihan opsional pengguna).
  String get effectiveLocationDisplayName {
    final detected = result?.detectedLocationType;
    if (detected != null &&
        detected != DetectedGardenLocationType.belumDapatDipastikan) {
      return detected.displayName;
    }
    if (input.locationType != null) {
      return input.locationType!.displayName;
    }
    if (detected != null) {
      return detected.displayName;
    }
    return 'Deteksi AI';
  }

  GardenPlanRecord copyWith({
    String? id,
    String? title,
    String? imagePath,
    String? cloudPhotoPath,
    bool clearCloudPhotoPath = false,
    DateTime? createdAt,
    GardenPlannerInput? input,
    String? analysisStatus,
    GardenAnalysisResult? result,
    bool clearResult = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    GardenDimensionEstimation? dimensionOverride,
    bool clearDimensionOverride = false,
    GardenEconomicsConfig? economicsConfig,
    GardenElectricalCalculationInput? electricalInput,
    GardenWaterCalculationInput? waterInput,
    Map<String, GardenEquipmentPriceEntry>? equipmentPriceOverrides,
  }) {
    return GardenPlanRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      imagePath: imagePath ?? this.imagePath,
      cloudPhotoPath: clearCloudPhotoPath
          ? null
          : (cloudPhotoPath ?? this.cloudPhotoPath),
      createdAt: createdAt ?? this.createdAt,
      input: input ?? this.input,
      analysisStatus: analysisStatus ?? this.analysisStatus,
      result: clearResult ? null : (result ?? this.result),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      dimensionOverride: clearDimensionOverride
          ? null
          : (dimensionOverride ?? this.dimensionOverride),
      economicsConfig: economicsConfig ?? this.economicsConfig,
      electricalInput: electricalInput ?? this.electricalInput,
      waterInput: waterInput ?? this.waterInput,
      equipmentPriceOverrides:
          equipmentPriceOverrides ?? this.equipmentPriceOverrides,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'imagePath': imagePath,
      if (cloudPhotoPath != null && cloudPhotoPath!.isNotEmpty)
        'cloudPhotoPath': cloudPhotoPath,
      'createdAt': createdAt.toIso8601String(),
      'input': input.toJson(),
      'analysisStatus': analysisStatus,
      'result': result?.toJson(),
      'errorMessage': errorMessage,
      if (dimensionOverride != null)
        'dimensionOverride': dimensionOverride!.toJson(),
      if (economicsConfig != null) 'economicsConfig': economicsConfig!.toJson(),
      if (electricalInput != null) 'electricalInput': electricalInput!.toJson(),
      if (waterInput != null) 'waterInput': waterInput!.toJson(),
      if (equipmentPriceOverrides.isNotEmpty)
        'equipmentPriceOverrides': equipmentPriceOverrides.map(
          (k, v) => MapEntry(k, v.toJson()),
        ),
    };
  }

  factory GardenPlanRecord.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['createdAt'];
    final parsedDate = rawCreatedAt is String
        ? (DateTime.tryParse(rawCreatedAt) ?? DateTime.now())
        : DateTime.now();

    final rawInput = json['input'];
    final input = rawInput is Map
        ? GardenPlannerInput.fromJson(Map<String, dynamic>.from(rawInput))
        : const GardenPlannerInput();

    final rawResult = json['result'];
    final parsedResult = rawResult is Map
        ? GardenAnalysisResult.fromJson(Map<String, dynamic>.from(rawResult))
        : null;

    final rawDimOverride = json['dimensionOverride'];
    final parsedDimOverride = rawDimOverride is Map
        ? GardenDimensionEstimation.fromJson(
            Map<String, dynamic>.from(rawDimOverride),
          )
        : null;

    final rawEcon = json['economicsConfig'];
    final parsedEcon = rawEcon is Map
        ? GardenEconomicsConfig.fromJson(Map<String, dynamic>.from(rawEcon))
        : null;

    final rawElec = json['electricalInput'];
    final parsedElec = rawElec is Map
        ? GardenElectricalCalculationInput.fromJson(
            Map<String, dynamic>.from(rawElec),
          )
        : null;

    final rawWater = json['waterInput'];
    final parsedWater = rawWater is Map
        ? GardenWaterCalculationInput.fromJson(
            Map<String, dynamic>.from(rawWater),
          )
        : null;

    final rawEqPrices = json['equipmentPriceOverrides'];
    final parsedEqPrices = <String, GardenEquipmentPriceEntry>{};
    if (rawEqPrices is Map) {
      rawEqPrices.forEach((key, value) {
        if (key is String && value is Map) {
          parsedEqPrices[key] = GardenEquipmentPriceEntry.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final rawTitle =
        json['title'] is String ? (json['title'] as String).trim() : '';
    final fallbackTitle = input.locationType != null
        ? 'Kebun ${input.locationType!.displayName}'
        : 'Analisis Kebun (Deteksi Foto)';

    final rawCloudPath = (json['cloudPhotoPath'] ?? json['photo_storage_path'])
        ?.toString()
        .trim();

    return GardenPlanRecord(
      id: json['id']?.toString() ?? '',
      title: rawTitle.isNotEmpty ? rawTitle : fallbackTitle,
      imagePath: json['imagePath'] is String ? json['imagePath'] as String : '',
      cloudPhotoPath: (rawCloudPath != null && rawCloudPath.isNotEmpty)
          ? rawCloudPath
          : null,
      createdAt: parsedDate,
      input: input,
      analysisStatus: json['analysisStatus'] is String &&
              (json['analysisStatus'] as String).trim().isNotEmpty
          ? (json['analysisStatus'] as String).trim()
          : GardenAnalysisStatus.failed,
      result: parsedResult,
      errorMessage:
          json['errorMessage'] is String ? json['errorMessage'] as String : null,
      dimensionOverride: parsedDimOverride,
      economicsConfig: parsedEcon,
      electricalInput: parsedElec,
      waterInput: parsedWater,
      equipmentPriceOverrides: parsedEqPrices,
    );
  }
}
