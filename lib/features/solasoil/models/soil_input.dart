import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Kategori tekstur tanah standar yang didukung pada modul SOLASOIL.
enum SoilTexture {
  lempungGembur(
    'Lempung Gembur',
    'Tekstur seimbang dengan aerasi akar dan daya simpan air yang baik.',
  ),
  lempungBerpasir(
    'Lempung Berpasir',
    'Gembur, mudah ditembus perakaran, dan cepat mengalirkan kelebihan air.',
  ),
  lempungBerliat(
    'Lempung Berliat',
    'Daya simpan air dan hara cukup tinggi, tetapi perlu dijaga agar tidak memadat.',
  ),
  tanahLiatBerat(
    'Tanah Liat Berat',
    'Struktur padat dengan drainase lambat dan risiko genangan akar tinggi.',
  ),
  berpasir(
    'Berpasir',
    'Sangat porous sehingga air dan unsur hara cepat lolos atau tercuci.',
  ),
  andosolHumus(
    'Andosol / Humus',
    'Gembur dan kaya bahan organik, umum dijumpai pada lahan dataran tinggi.',
  );

  final String label;
  final String shortDescription;

  const SoilTexture(this.label, this.shortDescription);

  /// Memetakan nilai key enum atau label teks secara aman ke [SoilTexture].
  static SoilTexture? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final value in SoilTexture.values) {
      if (value.name.toLowerCase() == normalized ||
          value.label.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Status kelengkapan parameter terukur pada input analisis tanah SOLASOIL.
///
/// Catatan unsur hara bebas tidak dihitung sebagai parameter terukur dan tidak
/// pernah menggantikan pH, kelembapan tanah, atau tekstur tanah.
enum SoilDataCompleteness {
  lengkap('Data Lengkap'),
  parsial('Data Parsial'),
  catatanSaja('Catatan Saja'),
  kosong('Belum Diisi');

  final String label;

  const SoilDataCompleteness(this.label);

  /// Memetakan nilai string JSON atau label ke [SoilDataCompleteness].
  static SoilDataCompleteness? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final value in SoilDataCompleteness.values) {
      if (value.name.toLowerCase() == normalized ||
          value.label.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Hasil validasi input [SoilInput] sebelum analisis dijalankan.
class SoilInputValidationResult {
  final bool isValid;
  final List<String> errors;

  const SoilInputValidationResult._({
    required this.isValid,
    required this.errors,
  });

  const SoilInputValidationResult.valid()
    : isValid = true,
      errors = const [];

  factory SoilInputValidationResult.invalid(List<String> errors) {
    return SoilInputValidationResult._(
      isValid: false,
      errors: List<String>.unmodifiable(errors),
    );
  }

  String? get firstError => errors.isEmpty ? null : errors.first;
}

/// Data masukan kondisi tanah dari pengguna untuk analisis kesesuaian SOLASOIL.
///
/// Seluruh parameter mencerminkan hasil pengukuran atau pengamatan manual
/// pengguna (bukan angka sensor simulasi). Catatan [nutrientNote] bersifat
/// informatif dan tidak otomatis diperlakukan sebagai faktor pendukung positif.
class SoilInput {
  static const double minPh = 0.0;
  static const double maxPh = 14.0;
  static const double minMoisturePercent = 0.0;
  static const double maxMoisturePercent = 100.0;

  final SpaceCropId cropId;
  final double? soilPh;
  final double? soilMoisturePercent;
  final SoilTexture? soilTexture;
  final String? nutrientNote;

  const SoilInput({
    required this.cropId,
    this.soilPh,
    this.soilMoisturePercent,
    this.soilTexture,
    this.nutrientNote,
  });

  /// Mengembalikan catatan unsur hara yang telah dirapikan, atau `null` bila kosong.
  String? get normalizedNutrientNote {
    final trimmed = nutrientNote?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  bool get hasPh => soilPh != null;
  bool get hasMoisture => soilMoisturePercent != null;
  bool get hasTexture => soilTexture != null;
  bool get hasNutrientNote => normalizedNutrientNote != null;

  /// Jumlah parameter kondisi tanah terukur yang diisi (0 hingga 3):
  /// pH tanah, kelembapan tanah, dan tekstur tanah.
  int get measuredParameterCount =>
      (hasPh ? 1 : 0) + (hasMoisture ? 1 : 0) + (hasTexture ? 1 : 0);

  /// Total seluruh kolom input yang diisi termasuk catatan unsur hara (0 hingga 4).
  int get totalFilledFieldCount =>
      measuredParameterCount + (hasNutrientNote ? 1 : 0);

  /// Bernilai `true` bila minimal satu parameter terukur (pH, kelembapan, atau tekstur) diisi.
  bool get hasMeasuredInput => measuredParameterCount > 0;

  /// Bernilai `true` bila minimal satu kolom input (termasuk catatan hara) diisi.
  bool get hasAnyInput => hasMeasuredInput || hasNutrientNote;

  /// Klasifikasi kelengkapan data berdasarkan parameter terukur.
  SoilDataCompleteness get completeness {
    if (measuredParameterCount == 3) {
      return SoilDataCompleteness.lengkap;
    }
    if (measuredParameterCount > 0) {
      return SoilDataCompleteness.parsial;
    }
    if (hasNutrientNote) {
      return SoilDataCompleteness.catatanSaja;
    }
    return SoilDataCompleteness.kosong;
  }

  /// Bernilai `true` bila belum seluruh 3 parameter terukur (pH, kelembapan, tekstur) diisi.
  bool get hasIncompleteData => completeness != SoilDataCompleteness.lengkap;

  /// Daftar parameter terukur yang belum diisi untuk memberi peringatan transparan.
  List<String> get missingMeasuredParameters => [
    if (!hasPh) 'pH Tanah',
    if (!hasMoisture) 'Kelembapan Tanah',
    if (!hasTexture) 'Tekstur Tanah',
  ];

  /// Memvalidasi rentang numerik serta ketersediaan minimal satu input kondisi tanah.
  SoilInputValidationResult validate() {
    final errors = <String>[];

    if (!hasAnyInput) {
      errors.add(
        'Masukkan minimal satu parameter kondisi tanah (misalnya pH, kelembapan tanah, atau tekstur tanah).',
      );
    }

    if (soilPh != null) {
      final ph = soilPh!;
      if (!ph.isFinite || ph < minPh || ph > maxPh) {
        errors.add('Nilai pH tanah harus berada di antara 0 hingga 14.');
      }
    }

    if (soilMoisturePercent != null) {
      final moisture = soilMoisturePercent!;
      if (!moisture.isFinite ||
          moisture < minMoisturePercent ||
          moisture > maxMoisturePercent) {
        errors.add(
          'Nilai kelembapan tanah harus berada di antara 0% hingga 100%.',
        );
      }
    }

    if (errors.isEmpty) {
      return const SoilInputValidationResult.valid();
    }
    return SoilInputValidationResult.invalid(errors);
  }

  SoilInput copyWith({
    SpaceCropId? cropId,
    double? soilPh,
    bool clearSoilPh = false,
    double? soilMoisturePercent,
    bool clearSoilMoisturePercent = false,
    SoilTexture? soilTexture,
    bool clearSoilTexture = false,
    String? nutrientNote,
    bool clearNutrientNote = false,
  }) {
    return SoilInput(
      cropId: cropId ?? this.cropId,
      soilPh: clearSoilPh ? null : (soilPh ?? this.soilPh),
      soilMoisturePercent: clearSoilMoisturePercent
          ? null
          : (soilMoisturePercent ?? this.soilMoisturePercent),
      soilTexture: clearSoilTexture ? null : (soilTexture ?? this.soilTexture),
      nutrientNote: clearNutrientNote
          ? null
          : (nutrientNote ?? this.nutrientNote),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cropId': cropId.name,
      if (soilPh != null) 'soilPh': soilPh,
      if (soilMoisturePercent != null)
        'soilMoisturePercent': soilMoisturePercent,
      if (soilTexture != null) 'soilTexture': soilTexture!.name,
      if (normalizedNutrientNote != null)
        'nutrientNote': normalizedNutrientNote,
    };
  }

  /// Membentuk [SoilInput] secara aman dari payload JSON.
  ///
  /// Mengembalikan `null` bila struktur bukan Map atau terdapat nilai numerik
  /// yang tidak valid (`NaN`/tak hingga/di luar rentang).
  static SoilInput? fromJson(dynamic raw) {
    if (raw is! Map) return null;

    final rawCropKey = (raw['cropId'] ?? '').toString().trim();
    final cropId = _parseCropIdOrNull(rawCropKey);
    if (cropId == null) return null;

    double? ph;
    if (raw['soilPh'] != null) {
      final parsed = (raw['soilPh'] as num?)?.toDouble();
      if (parsed == null ||
          !parsed.isFinite ||
          parsed < minPh ||
          parsed > maxPh) {
        return null;
      }
      ph = parsed;
    }

    double? moisture;
    if (raw['soilMoisturePercent'] != null) {
      final parsed = (raw['soilMoisturePercent'] as num?)?.toDouble();
      if (parsed == null ||
          !parsed.isFinite ||
          parsed < minMoisturePercent ||
          parsed > maxMoisturePercent) {
        return null;
      }
      moisture = parsed;
    }

    final texture = SoilTexture.fromKeyOrNull(raw['soilTexture']);
    final rawNote = raw['nutrientNote']?.toString().trim();
    final note = (rawNote == null || rawNote.isEmpty) ? null : rawNote;

    return SoilInput(
      cropId: cropId,
      soilPh: ph,
      soilMoisturePercent: moisture,
      soilTexture: texture,
      nutrientNote: note,
    );
  }

  static SpaceCropId? _parseCropIdOrNull(String key) {
    if (key.isEmpty) return null;
    for (final crop in SpaceCropId.values) {
      if (crop.name == key) return crop;
    }
    return null;
  }
}
