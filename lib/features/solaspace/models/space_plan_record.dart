import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_site_condition.dart';

/// Orientasi penyusunan bedengan terhadap dimensi bidang lahan.
enum SpaceBedOrientation {
  /// Bedengan memanjang sejajar sisi panjang lahan dan berjajar sepanjang lebar.
  alongLength,

  /// Bedengan memanjang sejajar sisi lebar lahan dan berjajar sepanjang panjang.
  alongWidth,

  /// Membandingkan kedua orientasi dan memilih kapasitas tanaman terbesar.
  automatic;

  /// Nama tampilan orientasi bedengan dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceBedOrientation.alongLength:
        return 'Memanjang searah panjang lahan';
      case SpaceBedOrientation.alongWidth:
        return 'Memanjang searah lebar lahan';
      case SpaceBedOrientation.automatic:
        return 'Otomatis (kapasitas terbesar)';
    }
  }

  /// Memetakan nilai string JSON kembali ke [SpaceBedOrientation].
  static SpaceBedOrientation? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString();
    for (final value in SpaceBedOrientation.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Basis satuan untuk estimasi hasil panen pada [SpacePlanResult].
enum SpaceYieldBasis {
  /// Estimasi dihitung dari data bobot panen per tanaman (g/tanaman).
  perPlantGram,

  /// Sumber hanya menyediakan hasil panen berbasis luas lahan (ton/hektare).
  areaTonPerHa,

  /// Data hasil panen belum tersedia atau belum tervalidasi.
  unavailable;

  /// Nama tampilan basis satuan hasil panen dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceYieldBasis.perPlantGram:
        return 'Berbasis bobot per tanaman (g/tanaman)';
      case SpaceYieldBasis.areaTonPerHa:
        return 'Berbasis luas lahan (ton/hektare)';
      case SpaceYieldBasis.unavailable:
        return 'Tidak tersedia';
    }
  }

  /// Memetakan nilai mentah JSON secara defensif ke [SpaceYieldBasis].
  ///
  /// Mengembalikan [SpaceYieldBasis.unavailable] bila nilai `null` atau tidak dikenal.
  static SpaceYieldBasis fromKey(Object? raw) {
    if (raw == null) return SpaceYieldBasis.unavailable;
    final key = raw.toString();
    for (final value in SpaceYieldBasis.values) {
      if (value.name == key) return value;
    }
    return SpaceYieldBasis.unavailable;
  }
}

/// Asal nilai parameter agronomi/geometris yang dipakai dalam perhitungan.
enum SpaceParameterOrigin {
  /// Nilai diambil langsung dari spesifikasi penelitian di katalog.
  catalogStudy,

  /// Nilai diisi manual oleh pengguna (karena studi tidak menyediakan atau mode manual).
  manualInput,

  /// Nilai studi di katalog diubah secara manual oleh pengguna.
  manualOverride,

  /// Parameter tidak diisi dan tidak digunakan.
  notProvided;

  /// Nama tampilan asal parameter dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceParameterOrigin.catalogStudy:
        return 'Dari studi katalog';
      case SpaceParameterOrigin.manualInput:
        return 'Input manual pengguna';
      case SpaceParameterOrigin.manualOverride:
        return 'Diubah manual dari studi';
      case SpaceParameterOrigin.notProvided:
        return 'Tidak diisi';
    }
  }

  /// Memetakan nilai mentah JSON secara defensif ke [SpaceParameterOrigin].
  ///
  /// Mengembalikan [SpaceParameterOrigin.notProvided] bila `null` atau tidak dikenal.
  static SpaceParameterOrigin fromKey(Object? raw) {
    if (raw == null) return SpaceParameterOrigin.notProvided;
    final key = raw.toString();
    for (final value in SpaceParameterOrigin.values) {
      if (value.name == key) return value;
    }
    return SpaceParameterOrigin.notProvided;
  }
}

/// Snapshot serializable konteks penelitian agar riwayat perencanaan tetap
/// independen dari perubahan katalog di masa depan.
class SpaceStudyContextSnapshot {
  final String? variety;
  final String? location;
  final int? altitudeMasl;
  final SpaceGrowingEnvironment? environment;
  final String? soilOrSystemNote;

  const SpaceStudyContextSnapshot({
    this.variety,
    this.location,
    this.altitudeMasl,
    this.environment,
    this.soilOrSystemNote,
  });

  /// Membentuk snapshot dari [SpaceStudyContext] milik katalog agronomi.
  factory SpaceStudyContextSnapshot.fromStudyContext(
    SpaceStudyContext context,
  ) {
    return SpaceStudyContextSnapshot(
      variety: context.variety,
      location: context.location,
      altitudeMasl: context.altitudeMasl,
      environment: context.environment,
      soilOrSystemNote: context.soilOrSystemNote,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'variety': variety,
      'location': location,
      'altitudeMasl': altitudeMasl,
      'environment': environment?.name,
      'soilOrSystemNote': soilOrSystemNote,
    };
  }

  factory SpaceStudyContextSnapshot.fromJson(Map<String, dynamic> json) {
    final rawEnvironment = json['environment'];
    return SpaceStudyContextSnapshot(
      variety: json['variety'] is String ? json['variety'] as String : null,
      location: json['location'] is String ? json['location'] as String : null,
      altitudeMasl: json['altitudeMasl'] is num
          ? (json['altitudeMasl'] as num).toInt()
          : null,
      environment: rawEnvironment == null
          ? null
          : SpaceGrowingEnvironment.fromKey(rawEnvironment.toString()),
      soilOrSystemNote: json['soilOrSystemNote'] is String
          ? json['soilOrSystemNote'] as String
          : null,
    );
  }
}

/// Snapshot serializable sumber penelitian untuk jejak audit riwayat rencana.
class SpaceCitationSnapshot {
  final String authors;
  final int year;
  final String title;
  final String publication;
  final String pageOrTable;
  final String? doi;
  final String? url;
  final SpaceSourceType? sourceType;

  const SpaceCitationSnapshot({
    required this.authors,
    required this.year,
    required this.title,
    required this.publication,
    required this.pageOrTable,
    this.doi,
    this.url,
    this.sourceType,
  });

  /// Membentuk snapshot sitasi dari [SpaceSourceReference] milik katalog.
  factory SpaceCitationSnapshot.fromSourceReference(
    SpaceSourceReference reference,
  ) {
    return SpaceCitationSnapshot(
      authors: reference.authors,
      year: reference.year,
      title: reference.title,
      publication: reference.publication,
      pageOrTable: reference.pageOrTable,
      doi: reference.doi,
      url: reference.url,
      sourceType: reference.sourceType,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'authors': authors,
      'year': year,
      'title': title,
      'publication': publication,
      'pageOrTable': pageOrTable,
      'doi': doi,
      'url': url,
      'sourceType': sourceType?.name,
    };
  }

  factory SpaceCitationSnapshot.fromJson(Map<String, dynamic> json) {
    final rawYear = json['year'];
    final parsedYear = rawYear is num
        ? rawYear.toInt()
        : (int.tryParse('${rawYear ?? ''}') ?? 0);

    return SpaceCitationSnapshot(
      authors: (json['authors'] ?? '').toString(),
      year: parsedYear,
      title: (json['title'] ?? '').toString(),
      publication: (json['publication'] ?? '').toString(),
      pageOrTable: (json['pageOrTable'] ?? '').toString(),
      doi: json['doi'] is String ? json['doi'] as String : null,
      url: json['url'] is String ? json['url'] as String : null,
      sourceType: _sourceTypeFromKeyOrNull(json['sourceType']),
    );
  }

  static SpaceSourceType? _sourceTypeFromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    if (key.isEmpty) return null;
    for (final value in SpaceSourceType.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Snapshot serializable status validasi per kelompok parameter agronomi.
class SpaceParameterValidationSnapshot {
  final SpaceValidationStatus spacingStatus;
  final SpaceValidationStatus containerStatus;
  final SpaceValidationStatus mediaStatus;
  final SpaceValidationStatus fertilizerStatus;
  final SpaceValidationStatus harvestAgeStatus;
  final SpaceValidationStatus yieldStatus;

  const SpaceParameterValidationSnapshot({
    this.spacingStatus = SpaceValidationStatus.belumTervalidasi,
    this.containerStatus = SpaceValidationStatus.belumTervalidasi,
    this.mediaStatus = SpaceValidationStatus.belumTervalidasi,
    this.fertilizerStatus = SpaceValidationStatus.belumTervalidasi,
    this.harvestAgeStatus = SpaceValidationStatus.belumTervalidasi,
    this.yieldStatus = SpaceValidationStatus.belumTervalidasi,
  });

  /// Membentuk snapshot dari [SpaceParameterValidation] milik katalog.
  factory SpaceParameterValidationSnapshot.fromValidation(
    SpaceParameterValidation validation,
  ) {
    return SpaceParameterValidationSnapshot(
      spacingStatus: validation.spacingStatus,
      containerStatus: validation.containerStatus,
      mediaStatus: validation.mediaStatus,
      fertilizerStatus: validation.fertilizerStatus,
      harvestAgeStatus: validation.harvestAgeStatus,
      yieldStatus: validation.yieldStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'spacingStatus': spacingStatus.name,
      'containerStatus': containerStatus.name,
      'mediaStatus': mediaStatus.name,
      'fertilizerStatus': fertilizerStatus.name,
      'harvestAgeStatus': harvestAgeStatus.name,
      'yieldStatus': yieldStatus.name,
    };
  }

  factory SpaceParameterValidationSnapshot.fromJson(Map<String, dynamic> json) {
    return SpaceParameterValidationSnapshot(
      spacingStatus: SpaceValidationStatus.fromKey(
        (json['spacingStatus'] ?? '').toString(),
      ),
      containerStatus: SpaceValidationStatus.fromKey(
        (json['containerStatus'] ?? '').toString(),
      ),
      mediaStatus: SpaceValidationStatus.fromKey(
        (json['mediaStatus'] ?? '').toString(),
      ),
      fertilizerStatus: SpaceValidationStatus.fromKey(
        (json['fertilizerStatus'] ?? '').toString(),
      ),
      harvestAgeStatus: SpaceValidationStatus.fromKey(
        (json['harvestAgeStatus'] ?? '').toString(),
      ),
      yieldStatus: SpaceValidationStatus.fromKey(
        (json['yieldStatus'] ?? '').toString(),
      ),
    );
  }
}

/// Jejak asal (provenance) setiap parameter yang dipakai saat kalkulasi,
/// membedakan parameter dari studi katalog vs input/ubah manual pengguna.
class SpaceParameterProvenance {
  /// Pengenal teknis parameter (mis. `rowSpacingCm`, `bedWidthCm`, `furrowWidthCm`).
  final String parameterKey;

  /// Label tampilan parameter dalam bahasa Indonesia (opsional).
  final String? label;

  /// Sumber asal nilai parameter.
  final SpaceParameterOrigin origin;

  /// Ringkasan nilai yang digunakan (mis. `60 cm` atau `2 baris`), opsional.
  final String? valueSummary;

  /// Status validasi ilmiah parameter tersebut.
  final SpaceValidationStatus validationStatus;

  /// Catatan tambahan (mis. nilai asal studi ketika pengguna melakukan override).
  final String? note;

  const SpaceParameterProvenance({
    required this.parameterKey,
    this.label,
    required this.origin,
    this.valueSummary,
    this.validationStatus = SpaceValidationStatus.belumTervalidasi,
    this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'parameterKey': parameterKey,
      'label': label,
      'origin': origin.name,
      'valueSummary': valueSummary,
      'validationStatus': validationStatus.name,
      'note': note,
    };
  }

  factory SpaceParameterProvenance.fromJson(Map<String, dynamic> json) {
    return SpaceParameterProvenance(
      parameterKey: (json['parameterKey'] ?? '').toString(),
      label: json['label'] is String ? json['label'] as String : null,
      origin: SpaceParameterOrigin.fromKey(json['origin']),
      valueSummary:
          json['valueSummary'] is String ? json['valueSummary'] as String : null,
      validationStatus: SpaceValidationStatus.fromKey(
        (json['validationStatus'] ?? '').toString(),
      ),
      note: json['note'] is String ? json['note'] as String : null,
    );
  }
}

/// Dimensi ruang atau lahan budidaya yang dimasukkan pengguna dalam sentimeter.
class SpaceDimensions {
  final double lengthCm;
  final double widthCm;
  final double? heightCm;

  const SpaceDimensions({
    required this.lengthCm,
    required this.widthCm,
    this.heightCm,
  });

  /// Luas bidang dasar lahan dalam meter persegi (m²).
  double get areaSqm => (lengthCm * widthCm) / 10000.0;

  Map<String, dynamic> toJson() {
    return {
      'lengthCm': lengthCm,
      'widthCm': widthCm,
      'heightCm': heightCm,
    };
  }

  factory SpaceDimensions.fromJson(Map<String, dynamic> json) {
    final rawLength = json['lengthCm'];
    final rawWidth = json['widthCm'];
    final rawHeight = json['heightCm'];

    return SpaceDimensions(
      lengthCm: rawLength is num ? rawLength.toDouble() : 0,
      widthCm: rawWidth is num ? rawWidth.toDouble() : 0,
      heightCm: rawHeight is num ? rawHeight.toDouble() : null,
    );
  }
}

/// Struktur hasil perhitungan kapasitas lahan dan estimasi agronomi SOLASPACE.
///
/// Nilai estimasi panen bersifat opsional dan selalu membawa status validasi
/// serta metadata siklus panen agar data parsial atau belum tervalidasi tidak
/// ditampilkan sebagai estimasi satu siklus penuh. Field [specId],
/// [studyContextSnapshot], [sourceSnapshots], [parameterValidationSnapshot],
/// [parameterProvenances], [formulas], dan [assumptions] menyimpan jejak audit
/// ilmiah dan perhitungan deterministik secara mandiri.
class SpacePlanResult {
  final double? totalAreaSqm;
  final double? effectiveAreaSqm;
  final double? effectiveLengthCm;
  final double? effectiveWidthCm;
  final int? estimatedPlantCapacity;
  final int? containerCount;
  final int? bedCount;
  final SpaceBedOrientation? bedOrientation;
  final bool? includeOuterFurrows;
  final int? plantsPerBed;
  final int? rowsPerBed;
  final int? plantsPerRowInBed;
  final int? layoutRows;
  final int? layoutColumns;
  final double? estimatedYieldMinGram;
  final double? estimatedYieldRefGram;
  final double? estimatedYieldMaxGram;

  /// Snapshot data hasil penelitian minimum per hektare (ton/ha) sesuai sumber,
  /// bukan prediksi total hasil pada luas lahan pengguna.
  final double? studyYieldMinTonPerHa;

  /// Snapshot data hasil penelitian referensi/rata-rata per hektare (ton/ha)
  /// sesuai sumber, bukan prediksi total hasil pada luas lahan pengguna.
  final double? studyYieldRefTonPerHa;

  /// Snapshot data hasil penelitian maksimum per hektare (ton/ha) sesuai sumber,
  /// bukan prediksi total hasil pada luas lahan pengguna.
  final double? studyYieldMaxTonPerHa;
  final bool? yieldIsFullCycle;
  final int? yieldHarvestCount;
  final bool? yieldIsLowerBoundOnly;
  final SpaceYieldBasis yieldBasis;
  final String? yieldLimitationNote;
  final SpaceValidationStatus capacityStatus;
  final SpaceValidationStatus yieldStatus;
  final String? specId;
  final SpaceStudyContextSnapshot? studyContextSnapshot;
  final List<SpaceCitationSnapshot> sourceSnapshots;
  final SpaceParameterValidationSnapshot? parameterValidationSnapshot;
  final List<SpaceParameterProvenance> parameterProvenances;
  final List<String> formulas;
  final List<String> assumptions;
  final List<String> warnings;
  final List<String> agronomicNotes;

  const SpacePlanResult({
    this.totalAreaSqm,
    this.effectiveAreaSqm,
    this.effectiveLengthCm,
    this.effectiveWidthCm,
    this.estimatedPlantCapacity,
    this.containerCount,
    this.bedCount,
    this.bedOrientation,
    this.includeOuterFurrows,
    this.plantsPerBed,
    this.rowsPerBed,
    this.plantsPerRowInBed,
    this.layoutRows,
    this.layoutColumns,
    this.estimatedYieldMinGram,
    this.estimatedYieldRefGram,
    this.estimatedYieldMaxGram,
    this.studyYieldMinTonPerHa,
    this.studyYieldRefTonPerHa,
    this.studyYieldMaxTonPerHa,
    this.yieldIsFullCycle,
    this.yieldHarvestCount,
    this.yieldIsLowerBoundOnly,
    this.yieldBasis = SpaceYieldBasis.unavailable,
    this.yieldLimitationNote,
    this.capacityStatus = SpaceValidationStatus.belumTervalidasi,
    this.yieldStatus = SpaceValidationStatus.belumTervalidasi,
    this.specId,
    this.studyContextSnapshot,
    this.sourceSnapshots = const [],
    this.parameterValidationSnapshot,
    this.parameterProvenances = const [],
    this.formulas = const [],
    this.assumptions = const [],
    this.warnings = const [],
    this.agronomicNotes = const [],
  });

  /// Mengembalikan `true` jika ada parameter yang diisi atau diubah manual.
  bool get hasManualParameters => parameterProvenances.any(
        (item) =>
            item.origin == SpaceParameterOrigin.manualInput ||
            item.origin == SpaceParameterOrigin.manualOverride,
      );

  Map<String, dynamic> toJson() {
    return {
      'totalAreaSqm': totalAreaSqm,
      'effectiveAreaSqm': effectiveAreaSqm,
      'effectiveLengthCm': effectiveLengthCm,
      'effectiveWidthCm': effectiveWidthCm,
      'estimatedPlantCapacity': estimatedPlantCapacity,
      'containerCount': containerCount,
      'bedCount': bedCount,
      'bedOrientation': bedOrientation?.name,
      'includeOuterFurrows': includeOuterFurrows,
      'plantsPerBed': plantsPerBed,
      'rowsPerBed': rowsPerBed,
      'plantsPerRowInBed': plantsPerRowInBed,
      'layoutRows': layoutRows,
      'layoutColumns': layoutColumns,
      'estimatedYieldMinGram': estimatedYieldMinGram,
      'estimatedYieldRefGram': estimatedYieldRefGram,
      'estimatedYieldMaxGram': estimatedYieldMaxGram,
      'studyYieldMinTonPerHa': studyYieldMinTonPerHa,
      'studyYieldRefTonPerHa': studyYieldRefTonPerHa,
      'studyYieldMaxTonPerHa': studyYieldMaxTonPerHa,
      'yieldIsFullCycle': yieldIsFullCycle,
      'yieldHarvestCount': yieldHarvestCount,
      'yieldIsLowerBoundOnly': yieldIsLowerBoundOnly,
      'yieldBasis': yieldBasis.name,
      'yieldLimitationNote': yieldLimitationNote,
      'capacityStatus': capacityStatus.name,
      'yieldStatus': yieldStatus.name,
      'specId': specId,
      'studyContextSnapshot': studyContextSnapshot?.toJson(),
      'sourceSnapshots': sourceSnapshots.map((item) => item.toJson()).toList(),
      'parameterValidationSnapshot': parameterValidationSnapshot?.toJson(),
      'parameterProvenances':
          parameterProvenances.map((item) => item.toJson()).toList(),
      'formulas': formulas,
      'assumptions': assumptions,
      'warnings': warnings,
      'agronomicNotes': agronomicNotes,
    };
  }

  factory SpacePlanResult.fromJson(Map<String, dynamic> json) {
    final rawStudyContext = json['studyContextSnapshot'];
    final rawParameterValidation = json['parameterValidationSnapshot'];

    return SpacePlanResult(
      totalAreaSqm: json['totalAreaSqm'] is num
          ? (json['totalAreaSqm'] as num).toDouble()
          : null,
      effectiveAreaSqm: json['effectiveAreaSqm'] is num
          ? (json['effectiveAreaSqm'] as num).toDouble()
          : null,
      effectiveLengthCm: json['effectiveLengthCm'] is num
          ? (json['effectiveLengthCm'] as num).toDouble()
          : null,
      effectiveWidthCm: json['effectiveWidthCm'] is num
          ? (json['effectiveWidthCm'] as num).toDouble()
          : null,
      estimatedPlantCapacity: json['estimatedPlantCapacity'] is num
          ? (json['estimatedPlantCapacity'] as num).toInt()
          : null,
      containerCount: json['containerCount'] is num
          ? (json['containerCount'] as num).toInt()
          : null,
      bedCount: json['bedCount'] is num
          ? (json['bedCount'] as num).toInt()
          : null,
      bedOrientation: SpaceBedOrientation.fromKeyOrNull(json['bedOrientation']),
      includeOuterFurrows: json['includeOuterFurrows'] is bool
          ? json['includeOuterFurrows'] as bool
          : null,
      plantsPerBed: json['plantsPerBed'] is num
          ? (json['plantsPerBed'] as num).toInt()
          : null,
      rowsPerBed: json['rowsPerBed'] is num
          ? (json['rowsPerBed'] as num).toInt()
          : null,
      plantsPerRowInBed: json['plantsPerRowInBed'] is num
          ? (json['plantsPerRowInBed'] as num).toInt()
          : null,
      layoutRows: json['layoutRows'] is num
          ? (json['layoutRows'] as num).toInt()
          : null,
      layoutColumns: json['layoutColumns'] is num
          ? (json['layoutColumns'] as num).toInt()
          : null,
      estimatedYieldMinGram: json['estimatedYieldMinGram'] is num
          ? (json['estimatedYieldMinGram'] as num).toDouble()
          : null,
      estimatedYieldRefGram: json['estimatedYieldRefGram'] is num
          ? (json['estimatedYieldRefGram'] as num).toDouble()
          : null,
      estimatedYieldMaxGram: json['estimatedYieldMaxGram'] is num
          ? (json['estimatedYieldMaxGram'] as num).toDouble()
          : null,
      studyYieldMinTonPerHa: json['studyYieldMinTonPerHa'] is num
          ? (json['studyYieldMinTonPerHa'] as num).toDouble()
          : null,
      studyYieldRefTonPerHa: json['studyYieldRefTonPerHa'] is num
          ? (json['studyYieldRefTonPerHa'] as num).toDouble()
          : null,
      studyYieldMaxTonPerHa: json['studyYieldMaxTonPerHa'] is num
          ? (json['studyYieldMaxTonPerHa'] as num).toDouble()
          : null,
      yieldIsFullCycle: json['yieldIsFullCycle'] is bool
          ? json['yieldIsFullCycle'] as bool
          : null,
      yieldHarvestCount: json['yieldHarvestCount'] is num
          ? (json['yieldHarvestCount'] as num).toInt()
          : null,
      yieldIsLowerBoundOnly: json['yieldIsLowerBoundOnly'] is bool
          ? json['yieldIsLowerBoundOnly'] as bool
          : null,
      yieldBasis: SpaceYieldBasis.fromKey(json['yieldBasis']),
      yieldLimitationNote: json['yieldLimitationNote'] is String
          ? json['yieldLimitationNote'] as String
          : null,
      capacityStatus: SpaceValidationStatus.fromKey(
        (json['capacityStatus'] ?? '').toString(),
      ),
      yieldStatus: SpaceValidationStatus.fromKey(
        (json['yieldStatus'] ?? '').toString(),
      ),
      specId: json['specId'] is String ? json['specId'] as String : null,
      studyContextSnapshot: rawStudyContext is Map
          ? SpaceStudyContextSnapshot.fromJson(
              Map<String, dynamic>.from(rawStudyContext),
            )
          : null,
      sourceSnapshots: _readCitationSnapshots(json['sourceSnapshots']),
      parameterValidationSnapshot: rawParameterValidation is Map
          ? SpaceParameterValidationSnapshot.fromJson(
              Map<String, dynamic>.from(rawParameterValidation),
            )
          : null,
      parameterProvenances:
          _readParameterProvenances(json['parameterProvenances']),
      formulas: _readStringList(json['formulas']),
      assumptions: _readStringList(json['assumptions']),
      warnings: _readStringList(json['warnings']),
      agronomicNotes: _readStringList(json['agronomicNotes']),
    );
  }

  static List<String> _readStringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((item) => item.toString()).toList();
  }

  static List<SpaceCitationSnapshot> _readCitationSnapshots(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) => SpaceCitationSnapshot.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  static List<SpaceParameterProvenance> _readParameterProvenances(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) => SpaceParameterProvenance.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }
}

/// Status siklus hidup rencana budidaya SOLASPACE.
///
/// Memisahkan rencana [active] yang berjalan paralel (ikut validasi alokasi
/// aset bersama) dari rencana historis [completed] dan [archived].
enum SpacePlanLifecycleStatus {
  active,
  completed,
  archived;

  String get displayName {
    switch (this) {
      case SpacePlanLifecycleStatus.active:
        return 'Aktif';
      case SpacePlanLifecycleStatus.completed:
        return 'Selesai';
      case SpacePlanLifecycleStatus.archived:
        return 'Diarsipkan';
    }
  }

  /// Memetakan nilai mentah JSON secara defensif ke [SpacePlanLifecycleStatus].
  ///
  /// JSON lama tanpa field `lifecycleStatus` atau nilai tidak dikenal
  /// secara default dipetakan ke [SpacePlanLifecycleStatus.active].
  static SpacePlanLifecycleStatus fromKey(Object? raw) {
    if (raw == null) return SpacePlanLifecycleStatus.active;
    final key = raw.toString().trim();
    for (final value in SpacePlanLifecycleStatus.values) {
      if (value.name == key) return value;
    }
    return SpacePlanLifecycleStatus.active;
  }
}

/// Model catatan rencana kapasitas lahan SOLASPACE yang disimpan secara lokal.
class SpacePlanRecord {
  final String id;
  final String title;
  final SpaceCropId cropId;
  final SpaceCultivationMethod method;
  final SpaceDimensions dimensions;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? archivedAt;
  final SpacePlanLifecycleStatus lifecycleStatus;
  final SpacePlanResult? result;
  final String? specId;
  final SpaceEconomicsInput? economicsInput;
  final SpaceEconomicsResult? economicsResult;
  final SpaceSiteCondition? siteCondition;
  final String note;

  const SpacePlanRecord({
    required this.id,
    required this.title,
    required this.cropId,
    required this.method,
    required this.dimensions,
    required this.createdAt,
    this.updatedAt,
    this.archivedAt,
    this.lifecycleStatus = SpacePlanLifecycleStatus.active,
    this.result,
    this.specId,
    this.economicsInput,
    this.economicsResult,
    this.siteCondition,
    this.note = '',
  });

  /// Mengembalikan `true` jika rencana berstatus [SpacePlanLifecycleStatus.active]
  /// sehingga ikut diperhitungkan pada validasi aset bersama paralel.
  bool get isActivePlan => lifecycleStatus == SpacePlanLifecycleStatus.active;

  /// Membuat salinan [SpacePlanRecord] dengan perlindungan anti-stale pada
  /// [economicsResult]:
  /// - Jika [result] atau [economicsInput] menjadi `null`, [economicsResult]
  ///   wajib `null` (tidak boleh ada hasil ekonomi yatim).
  /// - Jika [economicsInput], [result], [method], [cropId], [dimensions], atau
  ///   [specId] berubah/dihapus dan [economicsResult] baru tidak diberikan
  ///   bersamaan, [economicsResult] lama otomatis dihapus (`null`).
  /// - `clearSpecId: true` hanya dianggap perubahan jika `this.specId != null`.
  /// - Perubahan metadata non-kalkulasi ([title], [note], [lifecycleStatus],
  ///   [updatedAt], [archivedAt]) tetap mempertahankan [economicsResult].
  SpacePlanRecord copyWith({
    String? id,
    String? title,
    SpaceCropId? cropId,
    SpaceCultivationMethod? method,
    SpaceDimensions? dimensions,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
    SpacePlanLifecycleStatus? lifecycleStatus,
    SpacePlanResult? result,
    bool clearResult = false,
    String? specId,
    bool clearSpecId = false,
    SpaceEconomicsInput? economicsInput,
    bool clearEconomicsInput = false,
    SpaceEconomicsResult? economicsResult,
    bool clearEconomicsResult = false,
    SpaceSiteCondition? siteCondition,
    bool clearSiteCondition = false,
    String? note,
  }) {
    final nextCropId = cropId ?? this.cropId;
    final nextMethod = method ?? this.method;
    final nextDimensions = dimensions ?? this.dimensions;
    final nextResult = clearResult ? null : (result ?? this.result);
    final nextSpecId = clearSpecId ? null : (specId ?? this.specId);
    final nextEconomicsInput = clearEconomicsInput
        ? null
        : (economicsInput ?? this.economicsInput);

    final didCropChange = cropId != null && cropId != this.cropId;
    final didMethodChange = method != null && method != this.method;
    final didDimensionsChange = dimensions != null &&
        (dimensions.lengthCm != this.dimensions.lengthCm ||
            dimensions.widthCm != this.dimensions.widthCm ||
            dimensions.heightCm != this.dimensions.heightCm);
    final didSpecChange = (clearSpecId && this.specId != null) ||
        (!clearSpecId && specId != null && specId != this.specId);
    final didResultChange = clearResult || result != null;
    final didEconomicsInputChange =
        clearEconomicsInput || economicsInput != null;

    final shouldInvalidateEconomicsResult = didCropChange ||
        didMethodChange ||
        didDimensionsChange ||
        didSpecChange ||
        didResultChange ||
        didEconomicsInputChange;

    final SpaceEconomicsResult? nextEconomicsResult;
    if (nextResult == null ||
        nextEconomicsInput == null ||
        clearEconomicsResult) {
      nextEconomicsResult = null;
    } else if (economicsResult != null) {
      nextEconomicsResult = economicsResult;
    } else if (shouldInvalidateEconomicsResult) {
      nextEconomicsResult = null;
    } else {
      nextEconomicsResult = this.economicsResult;
    }

    return SpacePlanRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      cropId: nextCropId,
      method: nextMethod,
      dimensions: nextDimensions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
      archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
      lifecycleStatus: lifecycleStatus ?? this.lifecycleStatus,
      result: nextResult,
      specId: nextSpecId,
      economicsInput: nextEconomicsInput,
      economicsResult: nextEconomicsResult,
      siteCondition:
          clearSiteCondition ? null : (siteCondition ?? this.siteCondition),
      note: note ?? this.note,
    );
  }

  /// Mengubah [SpacePlanRecord] menjadi Map JSON untuk disimpan di penyimpanan lokal.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'cropId': cropId.name,
      'method': method.name,
      'dimensions': dimensions.toJson(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'archivedAt': archivedAt?.toIso8601String(),
      'lifecycleStatus': lifecycleStatus.name,
      'result': result?.toJson(),
      'specId': specId,
      'economicsInput': economicsInput?.toJson(),
      'economicsResult': economicsResult?.toJson(),
      if (siteCondition != null && siteCondition!.isNotEmpty)
        'siteCondition': siteCondition!.toJson(),
      'note': note,
    };
  }

  /// Membentuk [SpacePlanRecord] dari data Map JSON secara defensif.
  factory SpacePlanRecord.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt'] as String?;
    final rawUpdatedAt = json['updatedAt'];
    final rawArchivedAt = json['archivedAt'];
    final rawDimensions = json['dimensions'];
    final rawResult = json['result'];
    final rawEconomicsInput = json['economicsInput'];
    final rawEconomicsResult = json['economicsResult'];

    final parsedResult = rawResult is Map
        ? SpacePlanResult.fromJson(Map<String, dynamic>.from(rawResult))
        : null;
    final parsedEconomicsInput = rawEconomicsInput is Map
        ? SpaceEconomicsInput.fromJson(
            Map<String, dynamic>.from(rawEconomicsInput),
          )
        : null;
    final parsedEconomicsResult = parsedResult != null &&
            parsedEconomicsInput != null &&
            rawEconomicsResult is Map
        ? SpaceEconomicsResult.fromJson(
            Map<String, dynamic>.from(rawEconomicsResult),
          )
        : null;

    return SpacePlanRecord(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      cropId: SpaceCropId.fromKey((json['cropId'] ?? '').toString()),
      method: SpaceCultivationMethod.fromKey((json['method'] ?? '').toString()),
      dimensions: rawDimensions is Map
          ? SpaceDimensions.fromJson(Map<String, dynamic>.from(rawDimensions))
          : const SpaceDimensions(lengthCm: 0, widthCm: 0),
      createdAt: rawDate != null
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
      updatedAt:
          rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null,
      archivedAt:
          rawArchivedAt is String ? DateTime.tryParse(rawArchivedAt) : null,
      lifecycleStatus:
          SpacePlanLifecycleStatus.fromKey(json['lifecycleStatus']),
      result: parsedResult,
      specId: json['specId'] is String ? json['specId'] as String : null,
      economicsInput: parsedEconomicsInput,
      economicsResult: parsedEconomicsResult,
      siteCondition: SpaceSiteCondition.fromJsonOrNull(json['siteCondition']),
      note: (json['note'] ?? '').toString(),
    );
  }
}
