/// Identitas komoditas Solanaceae yang didukung dalam perencanaan SOLASPACE.
enum SpaceCropId {
  cabaiMerahBesar,
  cabaiRawit,
  tomatDeterminate,
  tomatIndeterminate,
  terongUngu,
  kentangKonsumsi,
  paprika;

  /// Nama tampilan komoditas dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceCropId.cabaiMerahBesar:
        return 'Cabai Merah Besar';
      case SpaceCropId.cabaiRawit:
        return 'Cabai Rawit';
      case SpaceCropId.tomatDeterminate:
        return 'Tomat Determinate';
      case SpaceCropId.tomatIndeterminate:
        return 'Tomat Indeterminate';
      case SpaceCropId.terongUngu:
        return 'Terong Ungu';
      case SpaceCropId.kentangKonsumsi:
        return 'Kentang Konsumsi';
      case SpaceCropId.paprika:
        return 'Paprika';
    }
  }

  /// Nama ilmiah ringkas komoditas.
  String get scientificName {
    switch (this) {
      case SpaceCropId.cabaiMerahBesar:
        return 'Capsicum annuum L.';
      case SpaceCropId.cabaiRawit:
        return 'Capsicum frutescens L. / C. annuum L.';
      case SpaceCropId.tomatDeterminate:
      case SpaceCropId.tomatIndeterminate:
        return 'Solanum lycopersicum L.';
      case SpaceCropId.terongUngu:
        return 'Solanum melongena L.';
      case SpaceCropId.kentangKonsumsi:
        return 'Solanum tuberosum L.';
      case SpaceCropId.paprika:
        return 'Capsicum annuum var. grossum';
    }
  }

  /// Memetakan nilai string JSON kembali ke [SpaceCropId].
  static SpaceCropId fromKey(String key) {
    for (final value in SpaceCropId.values) {
      if (value.name == key) return value;
    }
    return SpaceCropId.cabaiMerahBesar;
  }
}

/// Metode budidaya yang tersedia pada SOLASPACE.
enum SpaceCultivationMethod {
  polybag,
  bedengan,
  rakVertical,
  greenhouseSubstrat;

  /// Nama tampilan metode budidaya dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceCultivationMethod.polybag:
        return 'Pot / Polibag';
      case SpaceCultivationMethod.bedengan:
        return 'Bedengan';
      case SpaceCultivationMethod.rakVertical:
        return 'Rak / Vertical Garden';
      case SpaceCultivationMethod.greenhouseSubstrat:
        return 'Greenhouse / Naungan (Substrat)';
    }
  }

  /// Memetakan nilai string JSON kembali ke [SpaceCultivationMethod].
  static SpaceCultivationMethod fromKey(String key) {
    for (final value in SpaceCultivationMethod.values) {
      if (value.name == key) return value;
    }
    return SpaceCultivationMethod.polybag;
  }
}

/// Status validasi ilmiah setiap parameter atau spesifikasi agronomi.
enum SpaceValidationStatus {
  tervalidasiLangsung,
  tervalidasiParsial,
  belumTervalidasi,
  tidakDirekomendasikan;

  /// Label status validasi yang ditampilkan kepada pengguna.
  String get label {
    switch (this) {
      case SpaceValidationStatus.tervalidasiLangsung:
        return 'TERVALIDASI LANGSUNG';
      case SpaceValidationStatus.tervalidasiParsial:
        return 'TERVALIDASI PARSIAL';
      case SpaceValidationStatus.belumTervalidasi:
        return 'BELUM TERVALIDASI';
      case SpaceValidationStatus.tidakDirekomendasikan:
        return 'TIDAK DIREKOMENDASIKAN';
    }
  }

  /// Memetakan nilai string JSON kembali ke [SpaceValidationStatus].
  static SpaceValidationStatus fromKey(String key) {
    for (final value in SpaceValidationStatus.values) {
      if (value.name == key) return value;
    }
    return SpaceValidationStatus.belumTervalidasi;
  }
}

/// Lingkungan tumbuh tempat penelitian atau praktik budidaya berlangsung.
enum SpaceGrowingEnvironment {
  openField,
  screenhouse,
  plasticHouse,
  greenhouse,
  unspecified;

  /// Nama tampilan lingkungan tumbuh dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceGrowingEnvironment.openField:
        return 'Lahan Terbuka';
      case SpaceGrowingEnvironment.screenhouse:
        return 'Rumah Kasa (Screenhouse)';
      case SpaceGrowingEnvironment.plasticHouse:
        return 'Rumah Plastik (Plastic House)';
      case SpaceGrowingEnvironment.greenhouse:
        return 'Greenhouse';
      case SpaceGrowingEnvironment.unspecified:
        return 'Tidak Disebutkan';
    }
  }

  /// Memetakan nilai string kembali ke [SpaceGrowingEnvironment].
  static SpaceGrowingEnvironment fromKey(String key) {
    for (final value in SpaceGrowingEnvironment.values) {
      if (value.name == key) return value;
    }
    return SpaceGrowingEnvironment.unspecified;
  }
}

/// Klasifikasi jenis sumber rujukan ilmiah atau dokumen teknis agronomi.
enum SpaceSourceType {
  primaryExperiment,
  officialGuideline,
  fieldObservation,
  secondaryCitation;

  /// Nama tampilan jenis sumber rujukan dalam bahasa Indonesia.
  String get displayName {
    switch (this) {
      case SpaceSourceType.primaryExperiment:
        return 'Eksperimen Primer';
      case SpaceSourceType.officialGuideline:
        return 'Pedoman Resmi';
      case SpaceSourceType.fieldObservation:
        return 'Observasi Lapang / Survei';
      case SpaceSourceType.secondaryCitation:
        return 'Kutipan Sekunder';
    }
  }

  /// Memetakan nilai string kembali ke [SpaceSourceType].
  static SpaceSourceType fromKey(String key) {
    for (final value in SpaceSourceType.values) {
      if (value.name == key) return value;
    }
    return SpaceSourceType.primaryExperiment;
  }
}

/// Konteks kondisi penelitian untuk mencegah pencampuran data lintas varietas,
/// lokasi, ketinggian tempat, maupun lingkungan tumbuh.
class SpaceStudyContext {
  /// Nama varietas atau kultivar yang diteliti (null jika tidak disebutkan).
  final String? variety;

  /// Lokasi penelitian atau observasi (kota/kabupaten/provinsi).
  final String? location;

  /// Ketinggian lokasi penelitian dalam meter di atas permukaan laut (mdpl).
  final int? altitudeMasl;

  /// Lingkungan tumbuh tempat budidaya dilakukan.
  final SpaceGrowingEnvironment environment;

  /// Catatan jenis tanah, sistem irigasi/fertigasi, atau kondisi agroklimat.
  final String? soilOrSystemNote;

  const SpaceStudyContext({
    this.variety,
    this.location,
    this.altitudeMasl,
    this.environment = SpaceGrowingEnvironment.unspecified,
    this.soilOrSystemNote,
  });
}

/// Status validasi ilmiah per kelompok parameter agronomi.
///
/// Seluruh parameter secara default berstatus [SpaceValidationStatus.belumTervalidasi]
/// sehingga setiap celah data tetap eksplisit dan terpisah.
class SpaceParameterValidation {
  final SpaceValidationStatus spacingStatus;
  final SpaceValidationStatus containerStatus;
  final SpaceValidationStatus mediaStatus;
  final SpaceValidationStatus fertilizerStatus;
  final SpaceValidationStatus harvestAgeStatus;
  final SpaceValidationStatus yieldStatus;

  const SpaceParameterValidation({
    this.spacingStatus = SpaceValidationStatus.belumTervalidasi,
    this.containerStatus = SpaceValidationStatus.belumTervalidasi,
    this.mediaStatus = SpaceValidationStatus.belumTervalidasi,
    this.fertilizerStatus = SpaceValidationStatus.belumTervalidasi,
    this.harvestAgeStatus = SpaceValidationStatus.belumTervalidasi,
    this.yieldStatus = SpaceValidationStatus.belumTervalidasi,
  });
}

/// Metadata rujukan ilmiah primer atau dokumen teknis untuk parameter agronomi.
class SpaceSourceReference {
  final String authors;

  /// Tahun terbit publikasi (tahun kalender, mis. 2024).
  final int year;
  final String title;
  final String publication;

  /// Field lama gabungan DOI atau URL (dipertahankan demi kompatibilitas).
  final String? doiOrUrl;

  /// Pengenal DOI publikasi jika tersedia (mis. `10.29244/jhi.15.1.8-15`).
  final String? doi;

  /// Tautan langsung laman atau berkas PDF publikasi jika tersedia.
  final String? url;
  final String pageOrTable;
  final String studyCondition;
  final bool isPrimaryExperiment;
  final SpaceSourceType sourceType;

  const SpaceSourceReference({
    required this.authors,
    required this.year,
    required this.title,
    required this.publication,
    this.doiOrUrl,
    this.doi,
    this.url,
    required this.pageOrTable,
    required this.studyCondition,
    required this.isPrimaryExperiment,
    this.sourceType = SpaceSourceType.primaryExperiment,
  });
}

/// Rentang estimasi hasil panen berbasis sumber ilmiah terverifikasi.
///
/// Seluruh angka bersifat nullable agar nilai `null` berarti data tidak
/// tersedia, bukan nol, dan aplikasi tidak pernah mengisi nilai asumsi.
class SpaceYieldRange {
  /// Hasil panen minimum per tanaman (gram/tanaman).
  final double? minPerPlantGram;

  /// Hasil panen referensi/rata-rata per tanaman (gram/tanaman).
  final double? referencePerPlantGram;

  /// Hasil panen maksimum per tanaman (gram/tanaman).
  final double? maxPerPlantGram;

  /// Hasil panen minimum per luas lahan (ton/hektare).
  final double? minTonPerHa;

  /// Hasil panen referensi/rata-rata per luas lahan (ton/hektare).
  final double? referenceTonPerHa;

  /// Hasil panen maksimum per luas lahan (ton/hektare).
  final double? maxTonPerHa;

  /// `true` untuk satu siklus penuh, `false` untuk panen parsial, `null` jika tidak disebut.
  final bool? isFullCycle;

  /// Jumlah kali panen yang diamati dalam sumber (kali panen).
  final int? harvestCount;

  /// `true` jika angka sumber hanya menyatakan batas bawah observasi (mis. ≥ 2,5 kg/pohon).
  final bool isLowerBoundOnly;
  final SpaceValidationStatus validationStatus;
  final String? note;
  final List<SpaceSourceReference> sources;

  const SpaceYieldRange({
    this.minPerPlantGram,
    this.referencePerPlantGram,
    this.maxPerPlantGram,
    this.minTonPerHa,
    this.referenceTonPerHa,
    this.maxTonPerHa,
    this.isFullCycle,
    this.harvestCount,
    this.isLowerBoundOnly = false,
    this.validationStatus = SpaceValidationStatus.belumTervalidasi,
    this.note,
    this.sources = const [],
  });

  /// Mengembalikan `true` jika tersedia minimal satu nilai hasil panen terukur.
  bool get hasMeasuredYield =>
      minPerPlantGram != null ||
      referencePerPlantGram != null ||
      maxPerPlantGram != null ||
      minTonPerHa != null ||
      referenceTonPerHa != null ||
      maxTonPerHa != null;
}

/// Spesifikasi agronomi terstruktur untuk kombinasi satu komoditas dan satu metode.
///
/// Nilai geometris, media, pemupukan, umur panen, dan hasil panen bersifat
/// nullable (`null` berarti data belum tersedia/belum tervalidasi, bukan nol)
/// sehingga hanya data terverifikasi yang disimpan di katalog.
class SpaceCropSpec {
  /// Pengenal unik entri spesifikasi untuk mendukung multi-kondisi per komoditas/metode.
  final String? id;
  final SpaceCropId cropId;
  final SpaceCultivationMethod method;
  final bool isRecommended;
  final SpaceValidationStatus overallStatus;

  /// Konteks kondisi penelitian (varietas, lokasi, ketinggian, lingkungan tumbuh).
  final SpaceStudyContext? studyContext;

  /// Status validasi ilmiah per kelompok parameter agronomi.
  final SpaceParameterValidation parameterValidation;

  /// Jarak antarbaris tanaman (sentimeter / cm).
  final double? rowSpacingCm;

  /// Jarak tanam dalam baris (sentimeter / cm).
  final double? plantSpacingCm;

  /// Lebar bedengan (sentimeter / cm).
  final double? bedWidthCm;

  /// Lebar parit antarbedengan (sentimeter / cm).
  final double? furrowWidthCm;

  /// Tinggi bedengan (sentimeter / cm).
  final double? bedHeightCm;

  /// Jarak tepi tanam di dalam bedengan (sentimeter / cm).
  final double? bedEdgeMarginCm;

  /// Jumlah baris tanaman dalam satu bedengan (baris/bedengan).
  final int? rowsPerBed;

  /// Label ukuran wadah sesuai tertulis di sumber (mis. `40 × 50 cm` atau `Ø 30 cm`).
  final String? containerSizeLabel;

  /// Panjang atau diameter alas wadah setelah terisi media (sentimeter / cm).
  final double? containerLengthCm;

  /// Lebar atau diameter alas wadah setelah terisi media (sentimeter / cm).
  final double? containerWidthCm;

  /// Celah antarwadah dalam baris / sumbu panjang (sentimeter / cm).
  final double? columnGapCm;

  /// Celah antarwadah antarbaris / sumbu lebar (sentimeter / cm).
  final double? rowGapCm;

  /// Bobot media tanam per wadah (kilogram / kg).
  final double? containerMediaWeightKg;

  /// Jumlah tanaman per wadah (tanaman/wadah).
  final int? plantsPerContainer;

  /// Komposisi media tanam sesuai publikasi sumber.
  final String? mediaComposition;

  /// Jenis mulsa yang digunakan dalam penelitian (mis. MPHP, jerami, tanpa mulsa).
  final String? mulchType;

  /// Keterangan jenis dan dosis pupuk sesuai satuan asli sumber (tanpa konversi tanpa dasar).
  final String? fertilizerNote;

  /// Umur bibit saat pindah tanam (hari setelah semai / HSS).
  final int? transplantingAgeDays;

  /// Umur panen pertama atau awal panen (hari setelah tanam / HST).
  final int? harvestStartHst;

  /// Umur akhir panen (hari setelah tanam / HST).
  final int? harvestEndHst;

  /// Jumlah kali panen dalam periode pengamatan (kali panen).
  final int? harvestCount;

  /// Interval waktu antar panen (hari).
  final int? harvestIntervalDays;

  /// Estimasi hasil panen tervalidasi (boleh `null` jika belum tervalidasi).
  final SpaceYieldRange? yieldRange;

  /// Catatan pembatasan kondisi penelitian atau alasan tidak direkomendasikan.
  final String? agronomicNote;
  final List<SpaceSourceReference> sources;

  const SpaceCropSpec({
    this.id,
    required this.cropId,
    required this.method,
    required this.isRecommended,
    required this.overallStatus,
    this.studyContext,
    this.parameterValidation = const SpaceParameterValidation(),
    this.rowSpacingCm,
    this.plantSpacingCm,
    this.bedWidthCm,
    this.furrowWidthCm,
    this.bedHeightCm,
    this.bedEdgeMarginCm,
    this.rowsPerBed,
    this.containerSizeLabel,
    this.containerLengthCm,
    this.containerWidthCm,
    this.columnGapCm,
    this.rowGapCm,
    this.containerMediaWeightKg,
    this.plantsPerContainer,
    this.mediaComposition,
    this.mulchType,
    this.fertilizerNote,
    this.transplantingAgeDays,
    this.harvestStartHst,
    this.harvestEndHst,
    this.harvestCount,
    this.harvestIntervalDays,
    this.yieldRange,
    this.agronomicNote,
    this.sources = const [],
  });
}
