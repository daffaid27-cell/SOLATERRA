import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/models/soil_photo_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Kategori tingkat kesesuaian kondisi tanah terhadap komoditas Solanaceae.
enum SoilSuitabilityLevel {
  sangatSesuai('Sangat Sesuai'),
  cukupSesuai('Cukup Sesuai'),
  kurangSesuai('Kurang Sesuai'),
  belumDapatDinilai('Belum Dapat Dinilai');

  final String label;

  const SoilSuitabilityLevel(this.label);

  /// Memetakan nilai key enum atau label teks secara aman ke [SoilSuitabilityLevel].
  static SoilSuitabilityLevel? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final value in SoilSuitabilityLevel.values) {
      if (value.name.toLowerCase() == normalized ||
          value.label.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Rekaman hasil analisis kesesuaian tanah SOLASOIL untuk penyimpanan lokal
/// dan peninjauan ulang riwayat pengguna.
///
/// Catatan unsur hara dari [input] disimpan terpisah pada [nutrientObservationNote]
/// agar tidak otomatis dihitung atau dianggap sebagai [supportingFactors].
class SoilAnalysisRecord {
  static const String defaultNonSensorNotice =
      'Evaluasi ini hanya menggunakan data pengukuran atau pengamatan manual yang Anda masukkan, bukan pembacaan sensor tanah otomatis.';

  final String id;
  final SpaceCropId cropId;
  final SoilInput input;

  /// Skor kesesuaian `0–100`, atau `null` bila belum ada parameter terukur
  /// yang cukup untuk dinilai ([SoilSuitabilityLevel.belumDapatDinilai]).
  final int? suitabilityScore;
  final SoilSuitabilityLevel suitabilityLevel;

  final List<String> supportingFactors;
  final List<String> limitingFactors;
  final List<String> recommendations;

  /// Catatan unsur hara bebas dari pengguna, dipisahkan dari faktor pendukung.
  final String? nutrientObservationNote;
  final SoilDataCompleteness completeness;
  final bool hasIncompleteData;
  final DateTime analyzedAt;
  final String nonSensorNotice;

  /// Field khusus untuk analisis foto tanah AI (SOLASOIL AI Photo Detection).
  /// Tidak pernah menyimpan base64 foto; [imagePath] hanya menyimpan path lokal bila ada.
  final bool isPhotoAnalysis;
  final String imagePath;
  final String? cloudPhotoPath;
  final String analysisStatus;
  final SoilPhotoAnalysisResult? photoResult;
  final String? errorMessage;

  const SoilAnalysisRecord({
    required this.id,
    required this.cropId,
    required this.input,
    required this.suitabilityScore,
    required this.suitabilityLevel,
    required this.supportingFactors,
    required this.limitingFactors,
    required this.recommendations,
    this.nutrientObservationNote,
    required this.completeness,
    required this.hasIncompleteData,
    required this.analyzedAt,
    this.nonSensorNotice = defaultNonSensorNotice,
    this.isPhotoAnalysis = false,
    this.imagePath = '',
    this.cloudPhotoPath,
    this.analysisStatus = 'Selesai',
    this.photoResult,
    this.errorMessage,
  });

  factory SoilAnalysisRecord.fromPhotoAnalysis({
    required String id,
    required DateTime analyzedAt,
    required String imagePath,
    String? cloudPhotoPath,
    required SoilPhotoAnalysisResult result,
  }) {
    final status = result.isPhotoSufficient ? 'Selesai' : 'Foto Kurang Jelas';
    return SoilAnalysisRecord(
      id: id,
      cropId: SpaceCropId.cabaiMerahBesar,
      input: const SoilInput(cropId: SpaceCropId.cabaiMerahBesar),
      suitabilityScore: null,
      suitabilityLevel: result.isPhotoSufficient
          ? SoilSuitabilityLevel.cukupSesuai
          : SoilSuitabilityLevel.belumDapatDinilai,
      supportingFactors: result.potentialStrengths,
      limitingFactors: result.potentialWeaknesses,
      recommendations: result.recommendations,
      completeness: SoilDataCompleteness.kosong,
      hasIncompleteData: !result.isPhotoSufficient,
      analyzedAt: analyzedAt,
      nonSensorNotice: result.unmeasurableParametersNotice,
      isPhotoAnalysis: true,
      imagePath: imagePath,
      cloudPhotoPath: cloudPhotoPath,
      analysisStatus: status,
      photoResult: result,
    );
  }

  bool get hasScore => suitabilityScore != null;

  String get displayHeadline {
    if (isPhotoAnalysis) {
      return photoResult?.visualCategory ?? analysisStatus;
    }
    return '${cropId.displayName} • ${suitabilityLevel.label}';
  }

  SoilAnalysisRecord copyWith({
    String? id,
    SpaceCropId? cropId,
    SoilInput? input,
    int? suitabilityScore,
    bool clearSuitabilityScore = false,
    SoilSuitabilityLevel? suitabilityLevel,
    List<String>? supportingFactors,
    List<String>? limitingFactors,
    List<String>? recommendations,
    String? nutrientObservationNote,
    bool clearNutrientObservationNote = false,
    SoilDataCompleteness? completeness,
    bool? hasIncompleteData,
    DateTime? analyzedAt,
    String? nonSensorNotice,
    String? cloudPhotoPath,
    bool clearCloudPhotoPath = false,
  }) {
    return SoilAnalysisRecord(
      id: id ?? this.id,
      cropId: cropId ?? this.cropId,
      input: input ?? this.input,
      suitabilityScore: clearSuitabilityScore
          ? null
          : (suitabilityScore ?? this.suitabilityScore),
      suitabilityLevel: suitabilityLevel ?? this.suitabilityLevel,
      supportingFactors: supportingFactors ?? this.supportingFactors,
      limitingFactors: limitingFactors ?? this.limitingFactors,
      recommendations: recommendations ?? this.recommendations,
      nutrientObservationNote: clearNutrientObservationNote
          ? null
          : (nutrientObservationNote ?? this.nutrientObservationNote),
      completeness: completeness ?? this.completeness,
      hasIncompleteData: hasIncompleteData ?? this.hasIncompleteData,
      analyzedAt: analyzedAt ?? this.analyzedAt,
      nonSensorNotice: nonSensorNotice ?? this.nonSensorNotice,
      isPhotoAnalysis: isPhotoAnalysis,
      imagePath: imagePath,
      cloudPhotoPath: clearCloudPhotoPath
          ? null
          : (cloudPhotoPath ?? this.cloudPhotoPath),
      analysisStatus: analysisStatus,
      photoResult: photoResult,
      errorMessage: errorMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cropId': cropId.name,
      'input': input.toJson(),
      'suitabilityScore': suitabilityScore,
      'suitabilityLevel': suitabilityLevel.name,
      'supportingFactors': supportingFactors,
      'limitingFactors': limitingFactors,
      'recommendations': recommendations,
      if (nutrientObservationNote != null &&
          nutrientObservationNote!.trim().isNotEmpty)
        'nutrientObservationNote': nutrientObservationNote!.trim(),
      'completeness': completeness.name,
      'hasIncompleteData': hasIncompleteData,
      'analyzedAtIso': analyzedAt.toIso8601String(),
      'nonSensorNotice': nonSensorNotice,
      'isPhotoAnalysis': isPhotoAnalysis,
      if (imagePath.isNotEmpty) 'imagePath': imagePath,
      if (cloudPhotoPath != null && cloudPhotoPath!.isNotEmpty)
        'cloudPhotoPath': cloudPhotoPath,
      'analysisStatus': analysisStatus,
      if (photoResult != null) 'photoResult': photoResult!.toJson(),
      if (errorMessage != null && errorMessage!.trim().isNotEmpty)
        'errorMessage': errorMessage!.trim(),
    };
  }

  /// Membentuk [SoilAnalysisRecord] dari payload JSON secara defensif.
  ///
  /// Mengembalikan `null` apabila struktur rusak atau field wajib tidak valid
  /// sehingga pembacaan riwayat lokal tidak pernah menyebabkan crash.
  static SoilAnalysisRecord? fromJson(dynamic raw) {
    if (raw is! Map) return null;

    final id = (raw['id'] as String?)?.trim() ?? '';
    final analyzedAt = DateTime.tryParse(
      (raw['analyzedAtIso'] as String?) ?? '',
    );
    final level = SoilSuitabilityLevel.fromKeyOrNull(raw['suitabilityLevel']);
    final parsedInput = SoilInput.fromJson(raw['input']);

    if (id.isEmpty ||
        analyzedAt == null ||
        level == null ||
        parsedInput == null) {
      return null;
    }

    final rawCropKey = (raw['cropId'] as String?)?.trim();
    final cropId = (rawCropKey != null && rawCropKey.isNotEmpty)
        ? (_parseCropIdOrNull(rawCropKey) ?? parsedInput.cropId)
        : parsedInput.cropId;

    int? score;
    final rawScore = raw['suitabilityScore'];
    if (rawScore != null) {
      if (rawScore is! num || !rawScore.isFinite) {
        return null;
      }
      score = rawScore.round().clamp(0, 100);
    }

    final completeness =
        SoilDataCompleteness.fromKeyOrNull(raw['completeness']) ??
        parsedInput.completeness;
    final hasIncompleteData = raw['hasIncompleteData'] is bool
        ? raw['hasIncompleteData'] as bool
        : completeness != SoilDataCompleteness.lengkap;

    final rawNutrientObs = (raw['nutrientObservationNote'] as String?)?.trim();
    final nutrientObs =
        (rawNutrientObs != null && rawNutrientObs.isNotEmpty)
        ? rawNutrientObs
        : parsedInput.normalizedNutrientNote;

    final rawNotice = (raw['nonSensorNotice'] as String?)?.trim();
    final isPhotoAnalysis = raw['isPhotoAnalysis'] == true;
    final rawImagePath = (raw['imagePath'] as String?)?.trim() ?? '';
    final rawCloudPath = (raw['cloudPhotoPath'] ?? raw['photo_storage_path'])
        ?.toString()
        .trim();
    final rawStatus = (raw['analysisStatus'] as String?)?.trim();
    final rawPhotoResult = raw['photoResult'];
    final parsedPhotoResult = rawPhotoResult is Map
        ? SoilPhotoAnalysisResult.fromJson(
            Map<String, dynamic>.from(rawPhotoResult),
          )
        : null;
    final rawErr = (raw['errorMessage'] as String?)?.trim();

    return SoilAnalysisRecord(
      id: id,
      cropId: cropId,
      input: parsedInput.cropId == cropId
          ? parsedInput
          : parsedInput.copyWith(cropId: cropId),
      suitabilityScore: score,
      suitabilityLevel: level,
      supportingFactors: _parseStringList(raw['supportingFactors']),
      limitingFactors: _parseStringList(raw['limitingFactors']),
      recommendations: _parseStringList(raw['recommendations']),
      nutrientObservationNote: nutrientObs,
      completeness: completeness,
      hasIncompleteData: hasIncompleteData,
      analyzedAt: analyzedAt,
      nonSensorNotice: (rawNotice != null && rawNotice.isNotEmpty)
          ? rawNotice
          : defaultNonSensorNotice,
      isPhotoAnalysis: isPhotoAnalysis || parsedPhotoResult != null,
      imagePath: rawImagePath,
      cloudPhotoPath: (rawCloudPath != null && rawCloudPath.isNotEmpty)
          ? rawCloudPath
          : null,
      analysisStatus: (rawStatus != null && rawStatus.isNotEmpty)
          ? rawStatus
          : 'Selesai',
      photoResult: parsedPhotoResult,
      errorMessage: (rawErr != null && rawErr.isNotEmpty) ? rawErr : null,
    );
  }

  static List<String> _parseStringList(Object? raw) {
    if (raw is! List) return const [];
    final items = <String>[];
    for (final entry in raw) {
      final text = entry?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        items.add(text);
      }
    }
    return List<String>.unmodifiable(items);
  }

  static SpaceCropId? _parseCropIdOrNull(String key) {
    for (final crop in SpaceCropId.values) {
      if (crop.name == key) return crop;
    }
    return null;
  }
}
