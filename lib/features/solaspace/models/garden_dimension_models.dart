// Model khusus estimasi dimensi dari foto untuk AI Smart Garden Planner V2.
//
// Menjamin transparansi: tanpa referensi skala atau konfirmasi manual, estimasi
// dari foto tunggal selalu ditandai sebagai perkiraan kasar dan bukan ukuran
// final instalasi.

/// Tingkat keyakinan estimasi dimensi ruang.
enum DimensionConfidence {
  perkiraanKasar('perkiraan_kasar', 'Perkiraan Kasar'),
  rendah('rendah', 'Rendah'),
  sedang('sedang', 'Sedang'),
  tinggi('tinggi', 'Tinggi (Dikonfirmasi)');

  final String apiValue;
  final String displayName;

  const DimensionConfidence(this.apiValue, this.displayName);

  static DimensionConfidence fromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final value in values) {
      if (value.apiValue == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return DimensionConfidence.perkiraanKasar;
  }
}

/// Jenis referensi skala opsional yang dapat diberikan pengguna untuk membantu
/// kalibrasi perkiraan dimensi dari foto.
enum DimensionReferenceType {
  none('none', 'Tanpa Referensi Skala'),
  floorTile('ukuran_ubin', 'Ukuran Ubin Lantai'),
  doorWidth('lebar_pintu', 'Lebar Pintu'),
  knownObject('objek_pembanding', 'Objek Pembanding Diketahui'),
  manualOneSide('sisi_manual', 'Pengukuran Manual Salah Satu Sisi');

  final String apiValue;
  final String displayName;

  const DimensionReferenceType(this.apiValue, this.displayName);

  String get defaultHint {
    switch (this) {
      case DimensionReferenceType.none:
        return '';
      case DimensionReferenceType.floorTile:
        return 'Mis. 40 (untuk ubin 40×40 cm)';
      case DimensionReferenceType.doorWidth:
        return 'Mis. 80 (untuk lebar pintu 80 cm)';
      case DimensionReferenceType.knownObject:
        return 'Mis. 60 (lebar pot/meja pembanding dalam cm)';
      case DimensionReferenceType.manualOneSide:
        return 'Mis. 250 (panjang satu sisi yang diukur dalam cm)';
    }
  }

  static DimensionReferenceType fromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final value in values) {
      if (value.apiValue == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return DimensionReferenceType.none;
  }
}

/// Referensi skala opsional untuk membantu mengkalibrasi estimasi dimensi foto.
class DimensionReference {
  final DimensionReferenceType type;
  final String label;

  /// Nilai ukuran referensi yang diketahui dalam sentimeter (cm).
  final double? knownValueCm;
  final String note;

  const DimensionReference({
    required this.type,
    this.label = '',
    this.knownValueCm,
    this.note = '',
  });

  bool get hasValidReference =>
      type != DimensionReferenceType.none &&
      knownValueCm != null &&
      knownValueCm!.isFinite &&
      knownValueCm! > 0;

  List<String> validate() {
    if (type == DimensionReferenceType.none) return const [];
    final errors = <String>[];
    final val = knownValueCm;
    if (val == null || !val.isFinite || val < 5 || val > 5000) {
      errors.add(
        'Ukuran referensi skala (${type.displayName}) harus diisi antara 5 cm hingga 5000 cm.',
      );
    }
    if (type == DimensionReferenceType.knownObject && label.trim().isEmpty) {
      errors.add('Sebutkan nama objek pembanding yang diketahui ukurannya.');
    }
    return errors;
  }

  String get summaryText {
    if (!hasValidReference) return 'Tanpa referensi skala';
    final name = label.trim().isNotEmpty ? label.trim() : type.displayName;
    final valText = knownValueCm == knownValueCm!.roundToDouble()
        ? knownValueCm!.toInt().toString()
        : knownValueCm!.toStringAsFixed(1);
    return '$name ($valText cm)';
  }

  Map<String, dynamic> toJson() => {
        'type': type.apiValue,
        'label': label,
        'knownValueCm': knownValueCm,
        'note': note,
      };

  factory DimensionReference.fromJson(Map<String, dynamic> json) {
    double? parseNullableDouble(dynamic raw) {
      if (raw == null) return null;
      if (raw is num && raw.isFinite) return raw.toDouble();
      if (raw is String && raw.trim().isNotEmpty) {
        final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
        if (parsed != null && parsed.isFinite) return parsed;
      }
      return null;
    }

    return DimensionReference(
      type: DimensionReferenceType.fromApiValue(json['type'] as String?),
      label: json['label'] is String ? (json['label'] as String).trim() : '',
      knownValueCm: parseNullableDouble(json['knownValueCm']),
      note: json['note'] is String ? (json['note'] as String).trim() : '',
    );
  }
}

/// Rentang estimasi satu sumbu dimensi (panjang, lebar, atau tinggi) dalam meter.
class EstimatedDimensionRange {
  final double? minM;
  final double? maxM;
  final double? userConfirmedM;
  final String unit;

  const EstimatedDimensionRange({
    this.minM,
    this.maxM,
    this.userConfirmedM,
    this.unit = 'm',
  });

  bool get isUserConfirmed =>
      userConfirmedM != null && userConfirmedM!.isFinite && userConfirmedM! > 0;

  bool get hasRange =>
      minM != null &&
      maxM != null &&
      minM!.isFinite &&
      maxM!.isFinite &&
      minM! > 0 &&
      maxM! >= minM!;

  /// Nilai representatif (prioritas: konfirmasi manual pengguna, lalu titik tengah rentang).
  double? get representativeM {
    if (isUserConfirmed) return userConfirmedM;
    if (hasRange) return (minM! + maxM!) / 2.0;
    return minM ?? maxM;
  }

  String formatDisplay() {
    String fmt(double v) =>
        v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1).replaceAll('.', ',');

    if (isUserConfirmed) {
      return '${fmt(userConfirmedM!)} $unit (dikonfirmasi pengguna)';
    }
    if (hasRange) {
      if ((maxM! - minM!).abs() < 0.05) {
        return '~${fmt(minM!)} $unit';
      }
      return '${fmt(minM!)} – ${fmt(maxM!)} $unit';
    }
    return 'Belum dapat diperkirakan';
  }

  EstimatedDimensionRange copyWith({
    double? minM,
    double? maxM,
    double? userConfirmedM,
    bool clearUserConfirmedM = false,
    String? unit,
  }) {
    return EstimatedDimensionRange(
      minM: minM ?? this.minM,
      maxM: maxM ?? this.maxM,
      userConfirmedM:
          clearUserConfirmedM ? null : (userConfirmedM ?? this.userConfirmedM),
      unit: unit ?? this.unit,
    );
  }

  Map<String, dynamic> toJson() => {
        'minM': minM,
        'maxM': maxM,
        'userConfirmedM': userConfirmedM,
        'unit': unit,
      };

  factory EstimatedDimensionRange.fromJson(Map<String, dynamic> json) {
    double? parseNum(dynamic raw) {
      if (raw is num && raw.isFinite && raw > 0) return raw.toDouble();
      if (raw is String && raw.trim().isNotEmpty) {
        final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
        if (parsed != null && parsed.isFinite && parsed > 0) return parsed;
      }
      return null;
    }

    final rawMin = parseNum(json['minM']);
    final rawMax = parseNum(json['maxM']);
    final minVal = (rawMin != null && rawMax != null && rawMin > rawMax)
        ? rawMax
        : rawMin;
    final maxVal = (rawMin != null && rawMax != null && rawMin > rawMax)
        ? rawMin
        : rawMax;

    return EstimatedDimensionRange(
      minM: minVal,
      maxM: maxVal,
      userConfirmedM: parseNum(json['userConfirmedM']),
      unit: json['unit'] is String && (json['unit'] as String).trim().isNotEmpty
          ? (json['unit'] as String).trim()
          : 'm',
    );
  }
}

/// Asumsi spesifik yang digunakan saat memperkirakan dimensi ruang dari foto.
class DimensionAssumption {
  final String statement;
  final String impactNote;

  const DimensionAssumption({
    required this.statement,
    this.impactNote = '',
  });

  Map<String, dynamic> toJson() => {
        'statement': statement,
        'impactNote': impactNote,
      };

  factory DimensionAssumption.fromJson(Map<String, dynamic> json) {
    return DimensionAssumption(
      statement:
          json['statement'] is String ? (json['statement'] as String).trim() : '',
      impactNote:
          json['impactNote'] is String ? (json['impactNote'] as String).trim() : '',
    );
  }
}

/// Hasil estimasi dimensi ruang lengkap (rentang + confidence + referensi + keterbatasan).
class GardenDimensionEstimation {
  final EstimatedDimensionRange lengthRange;
  final EstimatedDimensionRange widthRange;
  final EstimatedDimensionRange? heightRange;
  final DimensionConfidence confidence;
  final bool isRoughEstimateOnly;
  final bool isSuitableForFinalInstallation;
  final DimensionReference? referenceUsed;
  final List<String> limitationReasons;
  final List<DimensionAssumption> assumptions;

  const GardenDimensionEstimation({
    required this.lengthRange,
    required this.widthRange,
    this.heightRange,
    required this.confidence,
    required this.isRoughEstimateOnly,
    this.isSuitableForFinalInstallation = false,
    this.referenceUsed,
    this.limitationReasons = const [],
    this.assumptions = const [],
  });

  bool get isUserCorrected =>
      lengthRange.isUserConfirmed && widthRange.isUserConfirmed;

  double? get estimatedAreaMinSqm {
    final l = lengthRange.isUserConfirmed
        ? lengthRange.userConfirmedM
        : lengthRange.minM;
    final w = widthRange.isUserConfirmed
        ? widthRange.userConfirmedM
        : widthRange.minM;
    if (l == null || w == null) return null;
    return l * w;
  }

  double? get estimatedAreaMaxSqm {
    final l = lengthRange.isUserConfirmed
        ? lengthRange.userConfirmedM
        : lengthRange.maxM;
    final w = widthRange.isUserConfirmed
        ? widthRange.userConfirmedM
        : widthRange.maxM;
    if (l == null || w == null) return null;
    return l * w;
  }

  double? get representativeAreaSqm {
    final l = lengthRange.representativeM;
    final w = widthRange.representativeM;
    if (l == null || w == null) return null;
    return l * w;
  }

  /// Menerapkan koreksi ukuran manual dari pengguna secara deterministik.
  GardenDimensionEstimation applyUserCorrection({
    required double lengthM,
    required double widthM,
    double? heightM,
  }) {
    return GardenDimensionEstimation(
      lengthRange: lengthRange.copyWith(userConfirmedM: lengthM),
      widthRange: widthRange.copyWith(userConfirmedM: widthM),
      heightRange: heightM != null
          ? (heightRange ?? const EstimatedDimensionRange())
              .copyWith(userConfirmedM: heightM)
          : heightRange,
      confidence: DimensionConfidence.tinggi,
      isRoughEstimateOnly: false,
      isSuitableForFinalInstallation: true,
      referenceUsed: referenceUsed,
      limitationReasons: const [
        'Ukuran telah dikoreksi langsung oleh pengguna. Tetap verifikasi ulang titik sudut dan ruang gerak sebelum memotong atau membeli rak.',
      ],
      assumptions: assumptions,
    );
  }

  Map<String, dynamic> toJson() => {
        'lengthRange': lengthRange.toJson(),
        'widthRange': widthRange.toJson(),
        'heightRange': heightRange?.toJson(),
        'confidence': confidence.apiValue,
        'isRoughEstimateOnly': isRoughEstimateOnly,
        'isSuitableForFinalInstallation': isSuitableForFinalInstallation,
        'referenceUsed': referenceUsed?.toJson(),
        'limitationReasons': limitationReasons,
        'assumptions': assumptions.map((a) => a.toJson()).toList(),
      };

  factory GardenDimensionEstimation.fromJson(Map<String, dynamic> json) {
    final rawLength = json['lengthRange'];
    final rawWidth = json['widthRange'];
    final rawHeight = json['heightRange'];
    final rawRef = json['referenceUsed'];
    final rawLimitations = json['limitationReasons'];
    final rawAssumptions = json['assumptions'];

    final lengthRange = rawLength is Map
        ? EstimatedDimensionRange.fromJson(Map<String, dynamic>.from(rawLength))
        : const EstimatedDimensionRange();
    final widthRange = rawWidth is Map
        ? EstimatedDimensionRange.fromJson(Map<String, dynamic>.from(rawWidth))
        : const EstimatedDimensionRange();
    final heightRange = rawHeight is Map
        ? EstimatedDimensionRange.fromJson(Map<String, dynamic>.from(rawHeight))
        : null;
    final ref = rawRef is Map
        ? DimensionReference.fromJson(Map<String, dynamic>.from(rawRef))
        : null;

    final userConfirmedBoth =
        lengthRange.isUserConfirmed && widthRange.isUserConfirmed;
    final hasValidRef = ref != null && ref.hasValidReference;
    final parsedConfidence =
        DimensionConfidence.fromApiValue(json['confidence'] as String?);

    // Aturan kejujuran: tanpa referensi skala & tanpa konfirmasi manual,
    // estimasi foto tunggal WAJIB berstatus perkiraan kasar & bukan ukuran final.
    final isRough = userConfirmedBoth
        ? false
        : (!hasValidRef ? true : json['isRoughEstimateOnly'] != false);
    final effectiveConfidence = userConfirmedBoth
        ? DimensionConfidence.tinggi
        : (!hasValidRef ? DimensionConfidence.perkiraanKasar : parsedConfidence);
    final suitableForFinal = userConfirmedBoth
        ? (json['isSuitableForFinalInstallation'] != false)
        : false;

    final limitations = rawLimitations is List
        ? rawLimitations
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    if (isRough &&
        !limitations.any((l) => l.toLowerCase().contains('referensi skala'))) {
      limitations.insert(
        0,
        'Estimasi ini merupakan perkiraan kasar dari foto tunggal tanpa referensi skala terkalibrasi dan tidak boleh digunakan sebagai ukuran final instalasi.',
      );
    }

    final assumptions = rawAssumptions is List
        ? rawAssumptions
            .whereType<Map>()
            .map((e) =>
                DimensionAssumption.fromJson(Map<String, dynamic>.from(e)))
            .where((a) => a.statement.isNotEmpty)
            .toList()
        : const <DimensionAssumption>[];

    return GardenDimensionEstimation(
      lengthRange: lengthRange,
      widthRange: widthRange,
      heightRange: heightRange,
      confidence: effectiveConfidence,
      isRoughEstimateOnly: isRough,
      isSuitableForFinalInstallation: suitableForFinal,
      referenceUsed: ref,
      limitationReasons: limitations,
      assumptions: assumptions,
    );
  }
}
