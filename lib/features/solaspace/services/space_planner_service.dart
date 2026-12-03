import 'dart:math' as math;

import 'package:solaterra/features/solaspace/data/space_agronomy_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_site_condition.dart';

/// Exception validasi input pada mesin perhitungan SOLASPACE.
class SpaceValidationException implements Exception {
  final List<String> errors;

  const SpaceValidationException(this.errors);

  String get message => errors.join(' ');

  @override
  String toString() => 'SpaceValidationException: $message';
}

/// Ringkasan hasil perhitungan luas total dan area efektif lahan.
class SpaceLandAreaSummary {
  final double lengthCm;
  final double widthCm;
  final double totalAreaSqm;
  final double effectiveLengthCm;
  final double effectiveWidthCm;
  final double effectiveAreaSqm;
  final double edgeMarginCm;
  final double accessPathWidthCm;
  final List<String> formulas;
  final List<String> assumptions;
  final List<String> warnings;

  const SpaceLandAreaSummary({
    required this.lengthCm,
    required this.widthCm,
    required this.totalAreaSqm,
    required this.effectiveLengthCm,
    required this.effectiveWidthCm,
    required this.effectiveAreaSqm,
    required this.edgeMarginCm,
    required this.accessPathWidthCm,
    required this.formulas,
    required this.assumptions,
    required this.warnings,
  });
}

/// Input permintaan perhitungan kapasitas lahan SOLASPACE.
///
/// Mendukung dua mode yang dibedakan secara eksplisit:
/// - **Mode berbasis katalog** (`specId != null`): mengikat tepat satu
///   [SpaceCropSpec] dari [SpaceAgronomyCatalog] tanpa pernah mencampur studi
///   lain; parameter geometris yang belum tersedia pada studi dapat dilengkapi
///   melalui field input manual di request ini.
/// - **Mode manual murni** (`specId == null`): seluruh parameter geometris
///   diambil dari input pemanggil tanpa memilih studi katalog secara otomatis.
class SpacePlanRequest {
  final String title;
  final SpaceCropId cropId;
  final SpaceCultivationMethod method;
  final SpaceDimensions dimensions;
  final String note;

  /// Pengenal unik spesifikasi agronomi dari [SpaceAgronomyCatalog] jika
  /// perhitungan menggunakan mode berbasis katalog (`null` = mode manual murni).
  final String? specId;

  /// Konteks lingkungan tumbuh yang direncanakan pengguna (opsional).
  final SpaceGrowingEnvironment? environment;

  /// Jarak tepi simetris di keempat sisi lahan (cm).
  ///
  /// Pada metode berbasis jarak tanam (Opsi A), jika > 0, nilai ini adalah
  /// jarak dari batas lahan ke pusat batang tanaman terluar.
  final double edgeMarginCm;

  /// Lebar jalur akses utama memanjang sepanjang sisi panjang lahan (cm).
  final double accessPathWidthCm;

  /// Parameter jarak tanam untuk metode tanam berbasis grid / bedengan (cm).
  final double? rowSpacingCm;
  final double? plantSpacingCm;

  /// Dimensi alas wadah setelah terisi media (cm), bukan ukuran datar polibag
  /// saat dilipat.
  final double? containerLengthCm;
  final double? containerWidthCm;

  /// Celah antarwadah default (fallback jika [columnGapCm]/[rowGapCm] null;
  /// pada mode manual murni default efektifnya `0 cm`).
  final double? gapBetweenContainersCm;

  /// Celah antarwadah pada sumbu panjang/kolom (opsional, cm).
  final double? columnGapCm;

  /// Celah antarwadah pada sumbu lebar/baris (opsional, cm).
  final double? rowGapCm;

  /// Jumlah tanaman per wadah (opsional; pada mode manual murni default efektif `1`,
  /// pada mode katalog mengikuti spesifikasi bila tidak diisi pengguna).
  final int? plantsPerContainer;

  /// Parameter khusus metode bedengan (cm).
  final double? bedWidthCm;
  final double? furrowWidthCm;
  final int? rowsPerBed;

  /// Jarak tepi tanam di dalam bedengan (opsional; default efektif `0 cm`).
  final double? bedEdgeMarginCm;

  /// Orientasi penyusunan bedengan (default [SpaceBedOrientation.alongLength]).
  final SpaceBedOrientation bedOrientation;

  /// Menambahkan parit drainase di tepi luar blok bedengan (default `false`).
  final bool includeOuterFurrows;

  /// Catatan opsional kondisi lokasi dan utilitas (jenis lokasi, pencahayaan,
  /// listrik, sumber air) untuk mode Perencanaan Manual.
  final SpaceSiteCondition? siteCondition;

  const SpacePlanRequest({
    required this.title,
    required this.cropId,
    required this.method,
    required this.dimensions,
    this.note = '',
    this.specId,
    this.environment,
    this.edgeMarginCm = 0,
    this.accessPathWidthCm = 0,
    this.rowSpacingCm,
    this.plantSpacingCm,
    this.containerLengthCm,
    this.containerWidthCm,
    this.gapBetweenContainersCm,
    this.columnGapCm,
    this.rowGapCm,
    this.plantsPerContainer,
    this.bedWidthCm,
    this.furrowWidthCm,
    this.rowsPerBed,
    this.bedEdgeMarginCm,
    this.bedOrientation = SpaceBedOrientation.alongLength,
    this.includeOuterFurrows = false,
    this.siteCondition,
  });
}

/// Mesin perencana kapasitas lahan deterministik untuk fitur SOLASPACE.
///
/// Seluruh perhitungan bersifat matematis-geometris murni tanpa AI, tanpa
/// mengarang data agronomi, dan tanpa menghasilkan estimasi hasil panen maupun
/// keuntungan sebelum data agronomi tervalidasi diintegrasikan.
class SpacePlannerService {
  /// Toleransi numerik kecil untuk mencegah galat pembulatan IEEE-754.
  static const double _epsilon = 1e-9;

  /// Batas wajar dimensi lahan (10 cm s.d. 100.000 cm = 1.000 m).
  static const double minLandDimensionCm = 10.0;
  static const double maxLandDimensionCm = 100000.0;

  /// Batas wajar jarak tanam dan dimensi wadah/bedengan (cm).
  static const double minSpacingCm = 5.0;
  static const double maxSpacingCm = 500.0;
  static const double minContainerDimensionCm = 5.0;
  static const double maxContainerDimensionCm = 300.0;
  static const double minBedWidthCm = 20.0;
  static const double maxBedWidthCm = 500.0;
  static const double maxFurrowWidthCm = 500.0;
  static const double maxMarginOrPathCm = 5000.0;
  static const int minPlantsPerContainer = 1;
  static const int maxPlantsPerContainer = 10;
  static const int maxRowsPerBed = 20;

  const SpacePlannerService();

  /// Mengambil spesifikasi agronomi dari [SpaceAgronomyCatalog] jika tersedia.
  SpaceAgronomySpec? resolveSpec(
    SpaceCropId cropId,
    SpaceCultivationMethod method,
  ) {
    return SpaceAgronomyCatalog.findSpec(cropId, method);
  }

  /// Menghitung luas lahan total dan luas area efektif setelah dikurangi
  /// jarak tepi ([edgeMarginCm]) dan jalur akses ([accessPathWidthCm]).
  SpaceLandAreaSummary calculateLandArea({
    required SpaceDimensions dimensions,
    double edgeMarginCm = 0,
    double accessPathWidthCm = 0,
  }) {
    final errors = <String>[];
    _validateLandDimensions(dimensions, errors);
    _validateNonNegativeBound(
      edgeMarginCm,
      label: 'Jarak tepi',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      accessPathWidthCm,
      label: 'Lebar jalur akses',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );

    if (errors.isNotEmpty) {
      throw SpaceValidationException(errors);
    }

    final totalAreaSqm = (dimensions.lengthCm * dimensions.widthCm) / 10000.0;
    final rawEffectiveLengthCm = dimensions.lengthCm - (2 * edgeMarginCm);
    final rawEffectiveWidthCm =
        dimensions.widthCm - (2 * edgeMarginCm) - accessPathWidthCm;

    final effectiveLengthCm = math.max(0.0, rawEffectiveLengthCm);
    final effectiveWidthCm = math.max(0.0, rawEffectiveWidthCm);
    final effectiveAreaSqm = (effectiveLengthCm * effectiveWidthCm) / 10000.0;

    final warnings = <String>[];
    if (effectiveLengthCm <= 0 || effectiveWidthCm <= 0) {
      warnings.add(
        'Area efektif menjadi 0 m² karena jarak tepi dan/atau jalur akses '
        'melebihi atau sama dengan dimensi lahan.',
      );
    }

    final formulas = <String>[
      'Luas total = (${_fmt(dimensions.lengthCm)} cm × '
          '${_fmt(dimensions.widthCm)} cm) / 10.000 = '
          '${_fmt(totalAreaSqm, decimals: 4)} m²',
      'Panjang efektif = max(0, ${_fmt(dimensions.lengthCm)} - '
          '2 × ${_fmt(edgeMarginCm)}) = ${_fmt(effectiveLengthCm)} cm',
      'Lebar efektif = max(0, ${_fmt(dimensions.widthCm)} - '
          '2 × ${_fmt(edgeMarginCm)} - ${_fmt(accessPathWidthCm)}) = '
          '${_fmt(effectiveWidthCm)} cm',
      'Luas efektif = (${_fmt(effectiveLengthCm)} cm × '
          '${_fmt(effectiveWidthCm)} cm) / 10.000 = '
          '${_fmt(effectiveAreaSqm, decimals: 4)} m²',
    ];

    final assumptions = <String>[
      'Jarak tepi (${_fmt(edgeMarginCm)} cm) diterapkan simetris di keempat '
          'sisi bidang lahan.',
      'Jalur akses utama (${_fmt(accessPathWidthCm)} cm) dialokasikan '
          'memanjang sejajar sisi panjang lahan sehingga mengurangi lebar efektif.',
      'Dimensi efektif tidak pernah bernilai negatif (minimum 0 cm).',
    ];

    return SpaceLandAreaSummary(
      lengthCm: dimensions.lengthCm,
      widthCm: dimensions.widthCm,
      totalAreaSqm: totalAreaSqm,
      effectiveLengthCm: effectiveLengthCm,
      effectiveWidthCm: effectiveWidthCm,
      effectiveAreaSqm: effectiveAreaSqm,
      edgeMarginCm: edgeMarginCm,
      accessPathWidthCm: accessPathWidthCm,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
    );
  }

  /// Menghitung kapasitas tanaman pada bidang efektif menggunakan Opsi A
  /// (Model Pusat Batang Eksplisit):
  /// - Jika [edgeMarginCm] > 0: jarak tepi adalah jarak dari batas area ke
  ///   pusat batang tanaman terluar, sehingga jumlah titik pada satu sumbu
  ///   adalah `floor(D_eff / spacing) + 1` (selama `D_eff_mentah >= 0`).
  /// - Jika [edgeMarginCm] == 0: mempertahankan model sel `floor(D_eff / spacing)`
  ///   sehingga otomatis tersedia ruang setengah jarak tanam di kedua sisi tepi.
  SpacePlanResult calculatePlantingCapacity({
    required SpaceDimensions dimensions,
    required double rowSpacingCm,
    required double plantSpacingCm,
    double edgeMarginCm = 0,
    double accessPathWidthCm = 0,
  }) {
    final errors = <String>[];
    _validateLandDimensions(dimensions, errors);
    _validateNonNegativeBound(
      edgeMarginCm,
      label: 'Jarak tepi',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      accessPathWidthCm,
      label: 'Lebar jalur akses',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validatePositiveBound(
      rowSpacingCm,
      label: 'Jarak antarbaris',
      minValue: minSpacingCm,
      maxValue: maxSpacingCm,
      errors: errors,
    );
    _validatePositiveBound(
      plantSpacingCm,
      label: 'Jarak tanam dalam baris',
      minValue: minSpacingCm,
      maxValue: maxSpacingCm,
      errors: errors,
    );

    if (errors.isNotEmpty) {
      throw SpaceValidationException(errors);
    }

    final area = calculateLandArea(
      dimensions: dimensions,
      edgeMarginCm: edgeMarginCm,
      accessPathWidthCm: accessPathWidthCm,
    );

    final hasExplicitMargin = edgeMarginCm > 0;
    final rawEffectiveLengthCm = dimensions.lengthCm - (2 * edgeMarginCm);
    final rawEffectiveWidthCm =
        dimensions.widthCm - (2 * edgeMarginCm) - accessPathWidthCm;

    final columns = _countPlantCentersOnAxis(
      rawSpanCm: rawEffectiveLengthCm,
      spacingCm: plantSpacingCm,
      hasExplicitMargin: hasExplicitMargin,
    );
    final rows = _countPlantCentersOnAxis(
      rawSpanCm: rawEffectiveWidthCm,
      spacingCm: rowSpacingCm,
      hasExplicitMargin: hasExplicitMargin,
    );
    final totalPlants = math.max(0, rows * columns);

    final warnings = <String>[...area.warnings];
    if (totalPlants == 0 && area.effectiveAreaSqm > 0) {
      warnings.add(
        'Area efektif (${_fmt(area.effectiveLengthCm)} × '
        '${_fmt(area.effectiveWidthCm)} cm) terlalu kecil untuk jarak tanam '
        '${_fmt(plantSpacingCm)} × ${_fmt(rowSpacingCm)} cm.',
      );
    }

    final formulas = <String>[
      ...area.formulas,
      if (hasExplicitMargin) ...[
        'Jumlah kolom (pusat batang, margin eksplisit) = '
            '${rawEffectiveLengthCm + _epsilon < 0 ? '0 (panjang efektif mentah < 0)' : 'floor(${_fmt(area.effectiveLengthCm)} / ${_fmt(plantSpacingCm)}) + 1 = $columns'}',
        'Jumlah baris (pusat batang, margin eksplisit) = '
            '${rawEffectiveWidthCm + _epsilon < 0 ? '0 (lebar efektif mentah < 0)' : 'floor(${_fmt(area.effectiveWidthCm)} / ${_fmt(rowSpacingCm)}) + 1 = $rows'}',
      ] else ...[
        'Jumlah kolom (model sel, margin 0) = '
            'floor(${_fmt(area.effectiveLengthCm)} / ${_fmt(plantSpacingCm)}) = '
            '$columns',
        'Jumlah baris (model sel, margin 0) = '
            'floor(${_fmt(area.effectiveWidthCm)} / ${_fmt(rowSpacingCm)}) = '
            '$rows',
      ],
      'Kapasitas tanaman = $rows baris × $columns kolom = $totalPlants tanaman',
    ];

    final assumptions = <String>[
      ...area.assumptions,
      if (hasExplicitMargin)
        'Model Pusat Batang Eksplisit (Opsi A): karena jarak tepi > 0 cm, '
            'margin (${_fmt(edgeMarginCm)} cm) merupakan jarak dari batas '
            'lahan/jalur akses ke pusat batang tanaman terluar sehingga '
            'jumlah titik pada sumbu efektif adalah floor(D_eff / jarak) + 1 '
            'tanpa pengurangan tepi ganda.'
      else
        'Model Sel Ruang Tumbuh (margin tepi = 0 cm): setiap tanaman '
            'dialokasikan sel penuh (${_fmt(plantSpacingCm)} × '
            '${_fmt(rowSpacingCm)} cm) dengan titik tanam di pusat sel, '
            'sehingga otomatis tersedia ruang setengah jarak tanam di tepi.',
      'Pembulatan jumlah baris dan kolom selalu ke bawah (floor) agar '
          'pusat tanaman tidak melewati batas margin.',
    ];

    return SpacePlanResult(
      totalAreaSqm: area.totalAreaSqm,
      effectiveAreaSqm: area.effectiveAreaSqm,
      effectiveLengthCm: area.effectiveLengthCm,
      effectiveWidthCm: area.effectiveWidthCm,
      estimatedPlantCapacity: totalPlants,
      layoutRows: totalPlants == 0 ? 0 : rows,
      layoutColumns: totalPlants == 0 ? 0 : columns,
      capacityStatus: SpaceValidationStatus.belumTervalidasi,
      yieldStatus: SpaceValidationStatus.belumTervalidasi,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
      agronomicNotes: const [
        'Kapasitas dihitung secara geometris dari input jarak tanam; estimasi '
            'hasil panen belum dihitung pada tahap ini.',
      ],
    );
  }

  /// Menghitung kapasitas polibag / wadah berdasarkan dimensi alas wadah
  /// setelah terisi media ([containerLengthCm] × [containerWidthCm]) dan celah
  /// antarwadah dua sumbu ([columnGapCm] sepanjang panjang, [rowGapCm]
  /// sepanjang lebar; keduanya menggunakan [gapBetweenContainersCm] jika null).
  SpacePlanResult calculatePolybagCapacity({
    required SpaceDimensions dimensions,
    required double containerLengthCm,
    required double containerWidthCm,
    double gapBetweenContainersCm = 0,
    double? columnGapCm,
    double? rowGapCm,
    int plantsPerContainer = 1,
    double edgeMarginCm = 0,
    double accessPathWidthCm = 0,
  }) {
    final effectiveColumnGapCm = columnGapCm ?? gapBetweenContainersCm;
    final effectiveRowGapCm = rowGapCm ?? gapBetweenContainersCm;

    final errors = <String>[];
    _validateLandDimensions(dimensions, errors);
    _validateNonNegativeBound(
      edgeMarginCm,
      label: 'Jarak tepi',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      accessPathWidthCm,
      label: 'Lebar jalur akses',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validatePositiveBound(
      containerLengthCm,
      label: 'Panjang/diameter alas wadah terisi',
      minValue: minContainerDimensionCm,
      maxValue: maxContainerDimensionCm,
      errors: errors,
    );
    _validatePositiveBound(
      containerWidthCm,
      label: 'Lebar/diameter alas wadah terisi',
      minValue: minContainerDimensionCm,
      maxValue: maxContainerDimensionCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      effectiveColumnGapCm,
      label: 'Celah antarwadah dalam baris (kolom)',
      maxValue: maxSpacingCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      effectiveRowGapCm,
      label: 'Celah antarwadah antarbaris',
      maxValue: maxSpacingCm,
      errors: errors,
    );
    if (plantsPerContainer < minPlantsPerContainer ||
        plantsPerContainer > maxPlantsPerContainer) {
      errors.add(
        'Jumlah tanaman per wadah harus antara $minPlantsPerContainer '
        'dan $maxPlantsPerContainer.',
      );
    }

    if (errors.isNotEmpty) {
      throw SpaceValidationException(errors);
    }

    final area = calculateLandArea(
      dimensions: dimensions,
      edgeMarginCm: edgeMarginCm,
      accessPathWidthCm: accessPathWidthCm,
    );

    final columns = _countPackedUnits(
      availableCm: area.effectiveLengthCm,
      unitSizeCm: containerLengthCm,
      gapCm: effectiveColumnGapCm,
    );
    final rows = _countPackedUnits(
      availableCm: area.effectiveWidthCm,
      unitSizeCm: containerWidthCm,
      gapCm: effectiveRowGapCm,
    );

    final containerCount = math.max(0, rows * columns);
    final totalPlants = containerCount * plantsPerContainer;

    final warnings = <String>[...area.warnings];
    if (containerCount == 0 && area.effectiveAreaSqm > 0) {
      warnings.add(
        'Area efektif (${_fmt(area.effectiveLengthCm)} × '
        '${_fmt(area.effectiveWidthCm)} cm) terlalu kecil untuk menempatkan '
        '1 wadah berukuran ${_fmt(containerLengthCm)} × '
        '${_fmt(containerWidthCm)} cm.',
      );
    }

    final formulas = <String>[
      ...area.formulas,
      'Kolom wadah = floor((${_fmt(area.effectiveLengthCm)} + '
          '${_fmt(effectiveColumnGapCm)}) / (${_fmt(containerLengthCm)} + '
          '${_fmt(effectiveColumnGapCm)})) = $columns (jika panjang efektif '
          '≥ ${_fmt(containerLengthCm)} cm, else 0)',
      'Baris wadah = floor((${_fmt(area.effectiveWidthCm)} + '
          '${_fmt(effectiveRowGapCm)}) / (${_fmt(containerWidthCm)} + '
          '${_fmt(effectiveRowGapCm)})) = $rows (jika lebar efektif '
          '≥ ${_fmt(containerWidthCm)} cm, else 0)',
      'Jumlah wadah = $rows baris × $columns kolom = $containerCount wadah',
      'Kapasitas tanaman = $containerCount wadah × $plantsPerContainer '
          'tanaman/wadah = $totalPlants tanaman',
    ];

    final assumptions = <String>[
      ...area.assumptions,
      'Dimensi wadah (${_fmt(containerLengthCm)} × ${_fmt(containerWidthCm)} cm) '
          'adalah lebar atau diameter alas wadah setelah terisi media tanam, '
          'bukan ukuran datar polibag saat dilipat.',
      'Wadah disusun dalam grid sejajar sumbu lahan dengan celah antar-kolom '
          '${_fmt(effectiveColumnGapCm)} cm dan celah antar-baris '
          '${_fmt(effectiveRowGapCm)} cm (N wadah membutuhkan '
          'N×ukuran + (N-1)×celah).',
      'Wadah terluar berbatasan langsung dengan batas area efektif karena '
          'jarak tepi sudah diperhitungkan terpisah.',
      'Setiap wadah menampung $plantsPerContainer tanaman.',
    ];

    return SpacePlanResult(
      totalAreaSqm: area.totalAreaSqm,
      effectiveAreaSqm: area.effectiveAreaSqm,
      effectiveLengthCm: area.effectiveLengthCm,
      effectiveWidthCm: area.effectiveWidthCm,
      estimatedPlantCapacity: totalPlants,
      containerCount: containerCount,
      layoutRows: containerCount == 0 ? 0 : rows,
      layoutColumns: containerCount == 0 ? 0 : columns,
      capacityStatus: SpaceValidationStatus.belumTervalidasi,
      yieldStatus: SpaceValidationStatus.belumTervalidasi,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
      agronomicNotes: const [
        'Kapasitas wadah dan tanaman dihitung secara geometris; estimasi '
            'hasil panen belum dihitung pada tahap ini.',
      ],
    );
  }

  /// Menghitung jumlah bedengan dan kapasitas tanaman dengan memperhitungkan
  /// lebar bedengan ([bedWidthCm]), parit antarbedengan ([furrowWidthCm]),
  /// jarak tepi ([edgeMarginCm]), jalur akses ([accessPathWidthCm]), orientasi
  /// bedengan ([orientation]), parit tepi luar ([includeOuterFurrows]), dan
  /// jarak tanam di dalam bedengan dengan model Opsi A yang seragam.
  SpacePlanResult calculateBedPlan({
    required SpaceDimensions dimensions,
    required double bedWidthCm,
    required double furrowWidthCm,
    required double rowSpacingCm,
    required double plantSpacingCm,
    int? rowsPerBed,
    double edgeMarginCm = 0,
    double accessPathWidthCm = 0,
    double bedEdgeMarginCm = 0,
    SpaceBedOrientation orientation = SpaceBedOrientation.alongLength,
    bool includeOuterFurrows = false,
  }) {
    final errors = <String>[];
    _validateLandDimensions(dimensions, errors);
    _validateNonNegativeBound(
      edgeMarginCm,
      label: 'Jarak tepi lahan',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      accessPathWidthCm,
      label: 'Lebar jalur akses',
      maxValue: maxMarginOrPathCm,
      errors: errors,
    );
    _validatePositiveBound(
      bedWidthCm,
      label: 'Lebar bedengan',
      minValue: minBedWidthCm,
      maxValue: maxBedWidthCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      furrowWidthCm,
      label: 'Jarak antarbedengan (parit)',
      maxValue: maxFurrowWidthCm,
      errors: errors,
    );
    _validatePositiveBound(
      rowSpacingCm,
      label: 'Jarak antarbaris dalam bedengan',
      minValue: minSpacingCm,
      maxValue: maxSpacingCm,
      errors: errors,
    );
    _validatePositiveBound(
      plantSpacingCm,
      label: 'Jarak tanam dalam baris',
      minValue: minSpacingCm,
      maxValue: maxSpacingCm,
      errors: errors,
    );
    _validateNonNegativeBound(
      bedEdgeMarginCm,
      label: 'Jarak tepi dalam bedengan',
      maxValue: maxBedWidthCm,
      errors: errors,
    );
    if (rowsPerBed != null && (rowsPerBed < 1 || rowsPerBed > maxRowsPerBed)) {
      errors.add('Jumlah baris per bedengan harus antara 1 dan $maxRowsPerBed.');
    }

    if (errors.isNotEmpty) {
      throw SpaceValidationException(errors);
    }

    final area = calculateLandArea(
      dimensions: dimensions,
      edgeMarginCm: edgeMarginCm,
      accessPathWidthCm: accessPathWidthCm,
    );

    if (orientation == SpaceBedOrientation.automatic) {
      final alongLengthResult = _evaluateBedOrientation(
        area: area,
        bedWidthCm: bedWidthCm,
        furrowWidthCm: furrowWidthCm,
        rowSpacingCm: rowSpacingCm,
        plantSpacingCm: plantSpacingCm,
        explicitRowsPerBed: rowsPerBed,
        bedEdgeMarginCm: bedEdgeMarginCm,
        resolvedOrientation: SpaceBedOrientation.alongLength,
        includeOuterFurrows: includeOuterFurrows,
      );
      final alongWidthResult = _evaluateBedOrientation(
        area: area,
        bedWidthCm: bedWidthCm,
        furrowWidthCm: furrowWidthCm,
        rowSpacingCm: rowSpacingCm,
        plantSpacingCm: plantSpacingCm,
        explicitRowsPerBed: rowsPerBed,
        bedEdgeMarginCm: bedEdgeMarginCm,
        resolvedOrientation: SpaceBedOrientation.alongWidth,
        includeOuterFurrows: includeOuterFurrows,
      );

      final lengthCapacity = alongLengthResult.estimatedPlantCapacity ?? 0;
      final widthCapacity = alongWidthResult.estimatedPlantCapacity ?? 0;
      final chosen =
          widthCapacity > lengthCapacity ? alongWidthResult : alongLengthResult;

      final comparisonNote =
          'Mode orientasi otomatis membandingkan ${SpaceBedOrientation.alongLength.displayName} '
          '($lengthCapacity tanaman, ${alongLengthResult.bedCount} bedengan) '
          'vs ${SpaceBedOrientation.alongWidth.displayName} '
          '($widthCapacity tanaman, ${alongWidthResult.bedCount} bedengan) '
          '→ dipilih ${chosen.bedOrientation!.displayName}.';

      return SpacePlanResult(
        totalAreaSqm: chosen.totalAreaSqm,
        effectiveAreaSqm: chosen.effectiveAreaSqm,
        effectiveLengthCm: chosen.effectiveLengthCm,
        effectiveWidthCm: chosen.effectiveWidthCm,
        estimatedPlantCapacity: chosen.estimatedPlantCapacity,
        bedCount: chosen.bedCount,
        bedOrientation: chosen.bedOrientation,
        includeOuterFurrows: chosen.includeOuterFurrows,
        plantsPerBed: chosen.plantsPerBed,
        rowsPerBed: chosen.rowsPerBed,
        plantsPerRowInBed: chosen.plantsPerRowInBed,
        layoutRows: chosen.layoutRows,
        layoutColumns: chosen.layoutColumns,
        capacityStatus: chosen.capacityStatus,
        yieldStatus: chosen.yieldStatus,
        formulas: [...chosen.formulas, comparisonNote],
        assumptions: [...chosen.assumptions, comparisonNote],
        warnings: chosen.warnings,
        agronomicNotes: chosen.agronomicNotes,
      );
    }

    return _evaluateBedOrientation(
      area: area,
      bedWidthCm: bedWidthCm,
      furrowWidthCm: furrowWidthCm,
      rowSpacingCm: rowSpacingCm,
      plantSpacingCm: plantSpacingCm,
      explicitRowsPerBed: rowsPerBed,
      bedEdgeMarginCm: bedEdgeMarginCm,
      resolvedOrientation: orientation,
      includeOuterFurrows: includeOuterFurrows,
    );
  }

  /// Menjalankan perhitungan kapasitas lahan berdasarkan [SpacePlanRequest].
  ///
  /// Memastikan kebijakan metode katalog selalu ditegakkan, mendukung mode
  /// manual murni (`specId == null`) maupun mode berbasis satu spesifikasi
  /// eksplisit (`specId != null`), serta melampirkan jejak audit penuh pada
  /// [SpacePlanResult] tanpa mengubah rumus kalkulator geometris Tahap 2.
  SpacePlanResult calculatePlan(SpacePlanRequest request) {
    final resolved = _resolveSpecAndPolicy(request);
    final spec = resolved.spec;
    final policy = resolved.policy;

    switch (request.method) {
      case SpaceCultivationMethod.polybag:
      case SpaceCultivationMethod.greenhouseSubstrat:
        return _calculateContainerOrSubstratPlan(
          request: request,
          spec: spec,
          policy: policy,
          effectiveEnvironment: resolved.effectiveEnvironment,
        );

      case SpaceCultivationMethod.bedengan:
        return _calculateBedPlanFromRequest(
          request: request,
          spec: spec,
          policy: policy,
          effectiveEnvironment: resolved.effectiveEnvironment,
        );

      case SpaceCultivationMethod.rakVertical:
        throw const SpaceValidationException([
          'Metode Rak / Vertical Garden belum memiliki parameter agronomi '
              'tervalidasi sehingga perhitungan otomatis belum diaktifkan.',
        ]);
    }
  }

  /// Membentuk [SpacePlanRecord] lengkap dengan hasil kalkulasi geometris
  /// beserta jejak audit spesifikasi agronomi bila digunakan.
  SpacePlanRecord createPlanRecord(
    SpacePlanRequest request, {
    String? id,
    DateTime? createdAt,
  }) {
    final result = calculatePlan(request);
    final timestamp = createdAt ?? DateTime.now();

    return SpacePlanRecord(
      id: id ?? timestamp.microsecondsSinceEpoch.toString(),
      title: request.title.trim(),
      cropId: request.cropId,
      method: request.method,
      dimensions: request.dimensions,
      createdAt: timestamp,
      result: result,
      specId: result.specId,
      siteCondition:
          request.siteCondition?.isNotEmpty == true ? request.siteCondition : null,
      note: request.note.trim(),
    );
  }

  /// Menyelesaikan kebijakan metode terpusat dan spesifikasi agronomi eksplisit
  /// tanpa pernah memilih studi katalog secara otomatis ketika `specId == null`.
  _ResolvedSpecContext _resolveSpecAndPolicy(SpacePlanRequest request) {
    final initialPolicy = SpaceAgronomyCatalog.evaluateMethodPolicy(
      request.cropId,
      request.method,
      environment: request.environment,
    );

    if (initialPolicy.isNotRecommended) {
      throw SpaceValidationException([initialPolicy.reason]);
    }

    final rawSpecId = request.specId;
    if (rawSpecId == null) {
      return _ResolvedSpecContext(
        spec: null,
        policy: initialPolicy,
        effectiveEnvironment: request.environment,
      );
    }

    final trimmedSpecId = rawSpecId.trim();
    if (trimmedSpecId.isEmpty) {
      throw const SpaceValidationException([
        'ID spesifikasi agronomi (specId) tidak boleh kosong.',
      ]);
    }

    final spec = SpaceAgronomyCatalog.findById(trimmedSpecId);
    if (spec == null) {
      throw SpaceValidationException([
        'Spesifikasi agronomi dengan ID "$trimmedSpecId" tidak ditemukan di katalog.',
      ]);
    }

    if (spec.cropId != request.cropId) {
      throw SpaceValidationException([
        'Spesifikasi "$trimmedSpecId" diperuntukkan bagi '
            '${spec.cropId.displayName}, tidak cocok dengan komoditas yang '
            'diminta (${request.cropId.displayName}).',
      ]);
    }

    if (spec.method != request.method) {
      throw SpaceValidationException([
        'Spesifikasi "$trimmedSpecId" diperuntukkan bagi metode '
            '${spec.method.displayName}, tidak cocok dengan metode yang '
            'diminta (${request.method.displayName}).',
      ]);
    }

    if (!spec.isRecommended ||
        spec.overallStatus == SpaceValidationStatus.tidakDirekomendasikan) {
      throw SpaceValidationException([
        spec.agronomicNote?.trim().isNotEmpty == true
            ? spec.agronomicNote!.trim()
            : 'Spesifikasi "$trimmedSpecId" tidak direkomendasikan.',
      ]);
    }

    final specEnv = spec.studyContext?.environment;
    final hasKnownSpecEnv =
        specEnv != null && specEnv != SpaceGrowingEnvironment.unspecified;

    if (request.environment != null &&
        hasKnownSpecEnv &&
        request.environment != specEnv) {
      throw SpaceValidationException([
        'Lingkungan tumbuh yang diminta (${request.environment!.displayName}) '
            'tidak cocok dengan konteks penelitian "$trimmedSpecId" '
            '(${specEnv.displayName}).',
      ]);
    }

    final effectiveEnv = request.environment ?? (hasKnownSpecEnv ? specEnv : null);
    final effectivePolicy = SpaceAgronomyCatalog.evaluateMethodPolicy(
      request.cropId,
      request.method,
      environment: effectiveEnv,
    );

    if (effectivePolicy.isNotRecommended) {
      throw SpaceValidationException([effectivePolicy.reason]);
    }

    return _ResolvedSpecContext(
      spec: spec,
      policy: effectivePolicy,
      effectiveEnvironment: effectiveEnv,
    );
  }

  SpacePlanResult _calculateBedPlanFromRequest({
    required SpacePlanRequest request,
    required SpaceCropSpec? spec,
    required SpaceMethodPolicyResult policy,
    required SpaceGrowingEnvironment? effectiveEnvironment,
  }) {
    final spacingStudyStatus = spec?.parameterValidation.spacingStatus ??
        SpaceValidationStatus.belumTervalidasi;

    final bedWidth = _overlayDouble(
      parameterKey: 'bedWidthCm',
      label: 'Lebar bedengan',
      requestValue: request.bedWidthCm,
      specValue: spec?.bedWidthCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final furrowWidth = _overlayDouble(
      parameterKey: 'furrowWidthCm',
      label: 'Jarak antarbedengan (parit)',
      requestValue: request.furrowWidthCm,
      specValue: spec?.furrowWidthCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final rowSpacing = _overlayDouble(
      parameterKey: 'rowSpacingCm',
      label: 'Jarak antarbaris',
      requestValue: request.rowSpacingCm,
      specValue: spec?.rowSpacingCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final plantSpacing = _overlayDouble(
      parameterKey: 'plantSpacingCm',
      label: 'Jarak tanam dalam baris',
      requestValue: request.plantSpacingCm,
      specValue: spec?.plantSpacingCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final rowsPerBed = _overlayInt(
      parameterKey: 'rowsPerBed',
      label: 'Jumlah baris per bedengan',
      requestValue: request.rowsPerBed,
      specValue: spec?.rowsPerBed,
      studyStatus: spacingStudyStatus,
      unit: 'baris',
    );
    final bedEdgeMargin = _overlayDouble(
      parameterKey: 'bedEdgeMarginCm',
      label: 'Jarak tepi dalam bedengan',
      requestValue: request.bedEdgeMarginCm,
      specValue: spec?.bedEdgeMarginCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );

    final missing = <String>[];
    final specHint = spec?.id != null
        ? ' (tidak tersedia pada studi "${spec!.id}", wajib dilengkapi manual)'
        : '';
    if (bedWidth.value == null) {
      missing.add('Lebar bedengan (bedWidthCm) wajib diisi$specHint.');
    }
    if (furrowWidth.value == null) {
      missing.add('Jarak antarbedengan (furrowWidthCm) wajib diisi$specHint.');
    }
    if (rowSpacing.value == null) {
      missing.add('Jarak antarbaris (rowSpacingCm) wajib diisi$specHint.');
    }
    if (plantSpacing.value == null) {
      missing.add(
        'Jarak tanam dalam baris (plantSpacingCm) wajib diisi$specHint.',
      );
    }
    if (missing.isNotEmpty) {
      throw SpaceValidationException(missing);
    }

    final baseResult = calculateBedPlan(
      dimensions: request.dimensions,
      bedWidthCm: bedWidth.value!,
      furrowWidthCm: furrowWidth.value!,
      rowSpacingCm: rowSpacing.value!,
      plantSpacingCm: plantSpacing.value!,
      rowsPerBed: rowsPerBed.value,
      edgeMarginCm: request.edgeMarginCm,
      accessPathWidthCm: request.accessPathWidthCm,
      bedEdgeMarginCm: bedEdgeMargin.value ?? 0,
      orientation: request.bedOrientation,
      includeOuterFurrows: request.includeOuterFurrows,
    );

    final spatialProvenances = <SpaceParameterProvenance>[
      bedWidth.provenance,
      furrowWidth.provenance,
      rowSpacing.provenance,
      plantSpacing.provenance,
      if (rowsPerBed.value != null) rowsPerBed.provenance,
      if (bedEdgeMargin.value != null) bedEdgeMargin.provenance,
    ];

    final capacityStatus = _computeCapacityStatus(
      spec: spec,
      spatialProvenances: spatialProvenances,
      allCapacityProvenances: spatialProvenances,
    );

    return _attachAuditTrail(
      baseResult: baseResult,
      request: request,
      spec: spec,
      policy: policy,
      effectiveEnvironment: effectiveEnvironment,
      capacityStatus: capacityStatus,
      provenances: spatialProvenances,
    );
  }

  SpacePlanResult _calculateContainerOrSubstratPlan({
    required SpacePlanRequest request,
    required SpaceCropSpec? spec,
    required SpaceMethodPolicyResult policy,
    required SpaceGrowingEnvironment? effectiveEnvironment,
  }) {
    final containerStudyStatus = spec?.parameterValidation.containerStatus ??
        SpaceValidationStatus.belumTervalidasi;
    final spacingStudyStatus = spec?.parameterValidation.spacingStatus ??
        SpaceValidationStatus.belumTervalidasi;

    final containerLength = _overlayDouble(
      parameterKey: 'containerLengthCm',
      label: 'Panjang/diameter alas wadah terisi',
      requestValue: request.containerLengthCm,
      specValue: spec?.containerLengthCm,
      studyStatus: containerStudyStatus,
      unit: 'cm',
    );
    final containerWidth = _overlayDouble(
      parameterKey: 'containerWidthCm',
      label: 'Lebar/diameter alas wadah terisi',
      requestValue: request.containerWidthCm,
      specValue: spec?.containerWidthCm,
      studyStatus: containerStudyStatus,
      unit: 'cm',
    );
    final rowSpacing = _overlayDouble(
      parameterKey: 'rowSpacingCm',
      label: 'Jarak antarbaris',
      requestValue: request.rowSpacingCm,
      specValue: spec?.rowSpacingCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final plantSpacing = _overlayDouble(
      parameterKey: 'plantSpacingCm',
      label: 'Jarak tanam dalam baris',
      requestValue: request.plantSpacingCm,
      specValue: spec?.plantSpacingCm,
      studyStatus: spacingStudyStatus,
      unit: 'cm',
    );
    final plantsPerContainer = _overlayInt(
      parameterKey: 'plantsPerContainer',
      label: 'Jumlah tanaman per wadah',
      requestValue: request.plantsPerContainer,
      specValue: spec?.plantsPerContainer,
      studyStatus: containerStudyStatus,
      unit: 'tanaman/wadah',
    );

    final effectivePlantsPerContainer = plantsPerContainer.value ?? 1;

    // Jalur 1: Perhitungan berbasis dimensi alas wadah terisi.
    if (containerLength.value != null && containerWidth.value != null) {
      final hasStudyReferenceSpacingWithoutGaps = spec != null &&
          spec.columnGapCm == null &&
          spec.rowGapCm == null &&
          (spec.rowSpacingCm != null || spec.plantSpacingCm != null);

      final extraAssumptions = <String>[];
      final extraWarnings = <String>[];
      final extraNotes = <String>[];

      if (hasStudyReferenceSpacingWithoutGaps) {
        final refPlant = spec.plantSpacingCm != null
            ? '${_fmt(spec.plantSpacingCm!)} cm'
            : '?';
        final refRow =
            spec.rowSpacingCm != null ? '${_fmt(spec.rowSpacingCm!)} cm' : '?';

        final missingGaps = <String>[];
        if (request.columnGapCm == null) {
          missingGaps.add(
            'Celah antarwadah dalam baris (columnGapCm) wajib diisi manual '
            'untuk studi "${spec.id}" (referensi jarak studi $refPlant × '
            '$refRow tidak dikonversi otomatis menjadi celah bersih).',
          );
        }
        if (request.rowGapCm == null) {
          missingGaps.add(
            'Celah antarwadah antarbaris (rowGapCm) wajib diisi manual '
            'untuk studi "${spec.id}" (referensi jarak studi $refPlant × '
            '$refRow tidak dikonversi otomatis menjadi celah bersih).',
          );
        }
        if (missingGaps.isNotEmpty) {
          throw SpaceValidationException(missingGaps);
        }

        extraNotes.add(
          'Referensi jarak antarwadah pada studi: $refPlant × $refRow '
          '(tidak dikonversi otomatis menjadi celah bersih; celah columnGapCm '
          'dan rowGapCm dilengkapi manual oleh pengguna).',
        );
        extraAssumptions.add(
          'Celah antarwadah (columnGapCm = ${_fmt(request.columnGapCm!)} cm, '
          'rowGapCm = ${_fmt(request.rowGapCm!)} cm) diisi manual oleh pengguna '
          'dengan mengacu pada referensi jarak penelitian $refPlant × $refRow '
          'tanpa derivasi otomatis.',
        );
      }

      final columnGap = _overlayDouble(
        parameterKey: 'columnGapCm',
        label: 'Celah antarwadah dalam baris',
        requestValue: request.columnGapCm,
        specValue: spec?.columnGapCm,
        studyStatus: spacingStudyStatus,
        unit: 'cm',
      );
      final rowGap = _overlayDouble(
        parameterKey: 'rowGapCm',
        label: 'Celah antarwadah antarbaris',
        requestValue: request.rowGapCm,
        specValue: spec?.rowGapCm,
        studyStatus: spacingStudyStatus,
        unit: 'cm',
      );

      final effectiveFallbackGap =
          hasStudyReferenceSpacingWithoutGaps ? 0.0 : (request.gapBetweenContainersCm ?? 0.0);

      final baseResult = calculatePolybagCapacity(
        dimensions: request.dimensions,
        containerLengthCm: containerLength.value!,
        containerWidthCm: containerWidth.value!,
        gapBetweenContainersCm: effectiveFallbackGap,
        columnGapCm: columnGap.value,
        rowGapCm: rowGap.value,
        plantsPerContainer: effectivePlantsPerContainer,
        edgeMarginCm: request.edgeMarginCm,
        accessPathWidthCm: request.accessPathWidthCm,
      );

      if (spec != null &&
          spec.containerLengthCm == null &&
          spec.containerSizeLabel != null) {
        extraNotes.add(
          'Label wadah pada studi (${spec.containerSizeLabel}) tidak '
          'diasumsikan sebagai diameter alas terisi; dimensi alas wadah '
          '(${_fmt(containerLength.value!)} × ${_fmt(containerWidth.value!)} cm) '
          'diisi manual oleh pengguna.',
        );
      }

      final spatialProvenances = <SpaceParameterProvenance>[
        containerLength.provenance,
        containerWidth.provenance,
        if (columnGap.value != null) columnGap.provenance,
        if (rowGap.value != null) rowGap.provenance,
        if (columnGap.value == null &&
            rowGap.value == null &&
            request.gapBetweenContainersCm != null)
          SpaceParameterProvenance(
            parameterKey: 'gapBetweenContainersCm',
            label: 'Celah antarwadah seragam',
            origin: SpaceParameterOrigin.manualInput,
            valueSummary: '${_fmt(request.gapBetweenContainersCm!)} cm',
            validationStatus: SpaceValidationStatus.belumTervalidasi,
          ),
      ];

      final allCapacityProvenances = <SpaceParameterProvenance>[
        ...spatialProvenances,
        if (plantsPerContainer.value != null)
          plantsPerContainer.provenance
        else
          const SpaceParameterProvenance(
            parameterKey: 'plantsPerContainer',
            label: 'Jumlah tanaman per wadah',
            origin: SpaceParameterOrigin.manualInput,
            valueSummary: '1 tanaman/wadah',
            validationStatus: SpaceValidationStatus.belumTervalidasi,
            note: 'Menggunakan nilai default 1 tanaman/wadah.',
          ),
      ];

      final capacityStatus = _computeCapacityStatus(
        spec: spec,
        spatialProvenances: spatialProvenances,
        allCapacityProvenances: allCapacityProvenances,
      );

      return _attachAuditTrail(
        baseResult: baseResult,
        request: request,
        spec: spec,
        policy: policy,
        effectiveEnvironment: effectiveEnvironment,
        capacityStatus: capacityStatus,
        provenances: allCapacityProvenances,
        extraAssumptions: extraAssumptions,
        extraWarnings: extraWarnings,
        extraNotes: extraNotes,
      );
    }

    // Jalur 2: Perhitungan berbasis jarak tanam (rowSpacingCm & plantSpacingCm).
    if (rowSpacing.value != null && plantSpacing.value != null) {
      if (effectivePlantsPerContainer < minPlantsPerContainer ||
          effectivePlantsPerContainer > maxPlantsPerContainer) {
        throw const SpaceValidationException([
          'Jumlah tanaman per wadah harus antara $minPlantsPerContainer '
              'dan $maxPlantsPerContainer.',
        ]);
      }

      final baseResult = calculatePlantingCapacity(
        dimensions: request.dimensions,
        rowSpacingCm: rowSpacing.value!,
        plantSpacingCm: plantSpacing.value!,
        edgeMarginCm: request.edgeMarginCm,
        accessPathWidthCm: request.accessPathWidthCm,
      );

      final containerSlots = baseResult.estimatedPlantCapacity ?? 0;
      final adjustedPlantCapacity = containerSlots * effectivePlantsPerContainer;
      final extraFormulas = <String>[];
      final extraAssumptions = <String>[];

      SpacePlanResult adjustedResult = baseResult;
      if (effectivePlantsPerContainer > 1) {
        extraFormulas.add(
          'Jumlah wadah (berdasarkan titik jarak tanam) = $containerSlots wadah',
        );
        extraFormulas.add(
          'Kapasitas tanaman = $containerSlots wadah × '
          '$effectivePlantsPerContainer tanaman/wadah = '
          '$adjustedPlantCapacity tanaman',
        );
        extraAssumptions.add(
          'Setiap titik jarak tanam merepresentasikan 1 wadah yang menampung '
          '$effectivePlantsPerContainer tanaman.',
        );
        adjustedResult = SpacePlanResult(
          totalAreaSqm: baseResult.totalAreaSqm,
          effectiveAreaSqm: baseResult.effectiveAreaSqm,
          effectiveLengthCm: baseResult.effectiveLengthCm,
          effectiveWidthCm: baseResult.effectiveWidthCm,
          estimatedPlantCapacity: adjustedPlantCapacity,
          containerCount: containerSlots,
          layoutRows: baseResult.layoutRows,
          layoutColumns: baseResult.layoutColumns,
          capacityStatus: baseResult.capacityStatus,
          yieldStatus: baseResult.yieldStatus,
          formulas: [...baseResult.formulas, ...extraFormulas],
          assumptions: [...baseResult.assumptions, ...extraAssumptions],
          warnings: baseResult.warnings,
          agronomicNotes: baseResult.agronomicNotes,
        );
      }

      final spatialProvenances = <SpaceParameterProvenance>[
        rowSpacing.provenance,
        plantSpacing.provenance,
      ];
      final allCapacityProvenances = <SpaceParameterProvenance>[
        ...spatialProvenances,
        if (plantsPerContainer.value != null) plantsPerContainer.provenance,
      ];

      final capacityStatus = _computeCapacityStatus(
        spec: spec,
        spatialProvenances: spatialProvenances,
        allCapacityProvenances: allCapacityProvenances,
      );

      return _attachAuditTrail(
        baseResult: adjustedResult,
        request: request,
        spec: spec,
        policy: policy,
        effectiveEnvironment: effectiveEnvironment,
        capacityStatus: capacityStatus,
        provenances: allCapacityProvenances,
      );
    }

    final missingErrors = <String>[];
    if (spec != null) {
      final containerHint = spec.containerSizeLabel != null
          ? ' Catatan: label studi "${spec.containerSizeLabel}" bukan dimensi '
              'alas wadah terisi sehingga tidak dapat dipakai otomatis.'
          : '';
      missingErrors.add(
        'Studi "${spec.id}" tidak menyediakan dimensi alas wadah terisi '
        '(containerLengthCm & containerWidthCm) maupun jarak tanam '
        '(rowSpacingCm & plantSpacingCm). Lengkapi parameter geometris secara '
        'manual.$containerHint',
      );
    } else {
      missingErrors.add(
        'Untuk metode wadah/substrat, isi dimensi wadah '
        '(containerLengthCm & containerWidthCm) atau jarak tanam '
        '(rowSpacingCm & plantSpacingCm).',
      );
    }
    throw SpaceValidationException(missingErrors);
  }

  SpaceValidationStatus _computeCapacityStatus({
    required SpaceCropSpec? spec,
    required List<SpaceParameterProvenance> spatialProvenances,
    required List<SpaceParameterProvenance> allCapacityProvenances,
  }) {
    if (spec == null || spatialProvenances.isEmpty) {
      return SpaceValidationStatus.belumTervalidasi;
    }

    final catalogSpatial = spatialProvenances
        .where((item) => item.origin == SpaceParameterOrigin.catalogStudy)
        .toList();

    final hasValidatedCatalogSpatial = catalogSpatial.any(
      (item) =>
          item.validationStatus == SpaceValidationStatus.tervalidasiLangsung ||
          item.validationStatus == SpaceValidationStatus.tervalidasiParsial,
    );

    if (catalogSpatial.isEmpty || !hasValidatedCatalogSpatial) {
      return SpaceValidationStatus.belumTervalidasi;
    }

    final hasManualOrOverride = allCapacityProvenances.any(
      (item) =>
          item.origin == SpaceParameterOrigin.manualInput ||
          item.origin == SpaceParameterOrigin.manualOverride,
    );

    final allDirectlyValidated = allCapacityProvenances.every(
      (item) =>
          item.origin == SpaceParameterOrigin.catalogStudy &&
          item.validationStatus == SpaceValidationStatus.tervalidasiLangsung,
    );

    if (!hasManualOrOverride && allDirectlyValidated) {
      return SpaceValidationStatus.tervalidasiLangsung;
    }

    return SpaceValidationStatus.tervalidasiParsial;
  }

  SpacePlanResult _attachAuditTrail({
    required SpacePlanResult baseResult,
    required SpacePlanRequest request,
    required SpaceCropSpec? spec,
    required SpaceMethodPolicyResult policy,
    required SpaceGrowingEnvironment? effectiveEnvironment,
    required SpaceValidationStatus capacityStatus,
    required List<SpaceParameterProvenance> provenances,
    List<String> extraAssumptions = const [],
    List<String> extraWarnings = const [],
    List<String> extraNotes = const [],
  }) {
    final yieldEval = _evaluateYieldEstimate(
      spec: spec,
      estimatedPlantCapacity: baseResult.estimatedPlantCapacity,
    );

    final formulas = <String>[
      ...baseResult.formulas,
      ...yieldEval.formulas,
    ];
    final assumptions = <String>[
      ...baseResult.assumptions,
      ...extraAssumptions,
    ];
    final warnings = <String>[
      ...baseResult.warnings,
      ...extraWarnings,
      ...yieldEval.warnings,
    ];
    final baseNotes = yieldEval.yieldBasis == SpaceYieldBasis.unavailable
        ? baseResult.agronomicNotes
        : baseResult.agronomicNotes
            .where((n) => !n.contains('estimasi hasil panen belum dihitung'))
            .toList();
    final agronomicNotes = <String>[
      ...baseNotes,
      ...extraNotes,
      ...yieldEval.notes,
    ];

    if (spec == null) {
      assumptions.add(
        'Mode manual murni (tanpa specId): seluruh parameter geometris '
        'berasal dari input pengguna tanpa memilih studi katalog secara otomatis.',
      );
      if (policy.requiresSpecificEnvironment) {
        warnings.add(
          '${policy.reason} Perhitungan ini hanya merupakan simulasi geometris '
          'manual dan bukan rekomendasi agronomi.',
        );
      } else if (policy.hasInsufficientData) {
        warnings.add(
          '${policy.reason} Kapasitas berstatus BELUM TERVALIDASI.',
        );
      }
    } else {
      final specEnv = spec.studyContext?.environment;
      if (request.environment == null &&
          specEnv != null &&
          specEnv != SpaceGrowingEnvironment.unspecified) {
        assumptions.add(
          'Lingkungan tumbuh tidak ditentukan secara eksplisit oleh pengguna; '
          'menggunakan konteks studi terpilih (${specEnv.displayName}).',
        );
      }

      if (spec.agronomicNote?.trim().isNotEmpty == true) {
        agronomicNotes.add(spec.agronomicNote!.trim());
      }
      if (spec.studyContext?.soilOrSystemNote?.trim().isNotEmpty == true) {
        agronomicNotes.add(
          'Konteks studi: ${spec.studyContext!.soilOrSystemNote!.trim()}',
        );
      }

      final manualKeys = provenances
          .where(
            (item) =>
                item.origin == SpaceParameterOrigin.manualInput ||
                item.origin == SpaceParameterOrigin.manualOverride,
          )
          .map((item) => item.parameterKey)
          .toList();

      if (manualKeys.isNotEmpty) {
        warnings.add(
          'Sebagian parameter geometri dilengkapi atau diubah secara manual '
          '(${manualKeys.join(', ')}), sehingga kapasitas tidak berstatus '
          'TERVALIDASI LANGSUNG.',
        );
      }

      if (effectiveEnvironment != null &&
          effectiveEnvironment != SpaceGrowingEnvironment.openField &&
          request.environment == null) {
        warnings.add(
          'Spesifikasi "${spec.id}" berlaku untuk konteks lingkungan '
          '${effectiveEnvironment.displayName}, bukan lahan terbuka.',
        );
      }
    }

    return SpacePlanResult(
      totalAreaSqm: baseResult.totalAreaSqm,
      effectiveAreaSqm: baseResult.effectiveAreaSqm,
      effectiveLengthCm: baseResult.effectiveLengthCm,
      effectiveWidthCm: baseResult.effectiveWidthCm,
      estimatedPlantCapacity: baseResult.estimatedPlantCapacity,
      containerCount: baseResult.containerCount,
      bedCount: baseResult.bedCount,
      bedOrientation: baseResult.bedOrientation,
      includeOuterFurrows: baseResult.includeOuterFurrows,
      plantsPerBed: baseResult.plantsPerBed,
      rowsPerBed: baseResult.rowsPerBed,
      plantsPerRowInBed: baseResult.plantsPerRowInBed,
      layoutRows: baseResult.layoutRows,
      layoutColumns: baseResult.layoutColumns,
      estimatedYieldMinGram: yieldEval.estimatedYieldMinGram,
      estimatedYieldRefGram: yieldEval.estimatedYieldRefGram,
      estimatedYieldMaxGram: yieldEval.estimatedYieldMaxGram,
      studyYieldMinTonPerHa: yieldEval.studyYieldMinTonPerHa,
      studyYieldRefTonPerHa: yieldEval.studyYieldRefTonPerHa,
      studyYieldMaxTonPerHa: yieldEval.studyYieldMaxTonPerHa,
      yieldIsFullCycle: yieldEval.yieldIsFullCycle,
      yieldHarvestCount: yieldEval.yieldHarvestCount,
      yieldIsLowerBoundOnly: yieldEval.yieldIsLowerBoundOnly,
      yieldBasis: yieldEval.yieldBasis,
      yieldLimitationNote: yieldEval.yieldLimitationNote,
      capacityStatus: capacityStatus,
      yieldStatus: yieldEval.yieldStatus,
      specId: spec?.id,
      studyContextSnapshot: spec?.studyContext != null
          ? SpaceStudyContextSnapshot.fromStudyContext(spec!.studyContext!)
          : null,
      sourceSnapshots: spec != null
          ? spec.sources
              .map(SpaceCitationSnapshot.fromSourceReference)
              .toList(growable: false)
          : const [],
      parameterValidationSnapshot: spec != null
          ? SpaceParameterValidationSnapshot.fromValidation(
              spec.parameterValidation,
            )
          : null,
      parameterProvenances: provenances,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
      agronomicNotes: agronomicNotes,
    );
  }

  /// Mengevaluasi estimasi hasil panen deterministik beserta yield guard
  /// berdasarkan tepat satu spesifikasi terikat dan [estimatedPlantCapacity].
  ///
  /// Tidak pernah mengambil data dari penelitian lain, tidak memakai
  /// `containerCount` sebagai jumlah tanaman, tidak mengonversi `ton/ha` ke
  /// `g/tanaman`, dan tidak mengalikan `ton/ha` dengan luas lahan pengguna.
  _YieldEvaluation _evaluateYieldEstimate({
    required SpaceCropSpec? spec,
    required int? estimatedPlantCapacity,
  }) {
    if (spec == null) {
      return const _YieldEvaluation(
        yieldBasis: SpaceYieldBasis.unavailable,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
        yieldLimitationNote:
            'Mode manual murni tanpa spesifikasi katalog: estimasi hasil panen '
            'tidak dihitung.',
      );
    }

    if (estimatedPlantCapacity == null || estimatedPlantCapacity <= 0) {
      return const _YieldEvaluation(
        yieldBasis: SpaceYieldBasis.unavailable,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
        yieldLimitationNote:
            'Kapasitas tanaman tidak tersedia atau bernilai 0 sehingga estimasi '
            'hasil panen tidak dihitung.',
      );
    }

    final yieldRange = spec.yieldRange;
    if (yieldRange == null || !yieldRange.hasMeasuredYield) {
      return _YieldEvaluation(
        yieldBasis: SpaceYieldBasis.unavailable,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
        yieldLimitationNote:
            'Spesifikasi "${spec.id}" tidak memiliki data hasil panen terukur '
            'sehingga estimasi hasil panen tidak tersedia.',
      );
    }

    final hasPerPlantGram = yieldRange.minPerPlantGram != null ||
        yieldRange.referencePerPlantGram != null ||
        yieldRange.maxPerPlantGram != null;
    final hasTonPerHa = yieldRange.minTonPerHa != null ||
        yieldRange.referenceTonPerHa != null ||
        yieldRange.maxTonPerHa != null;

    // 1. Basis gram/tanaman: hitung total estimasi berbasis estimatedPlantCapacity.
    if (hasPerPlantGram) {
      final formulas = <String>[];
      final warnings = <String>[];
      final notes = <String>[];
      final limitations = <String>[];

      double? estMin;
      double? estRef;
      double? estMax;

      if (yieldRange.isLowerBoundOnly) {
        if (yieldRange.minPerPlantGram != null) {
          estMin = estimatedPlantCapacity * yieldRange.minPerPlantGram!;
          formulas.add(
            'Estimasi batas bawah hasil panen = $estimatedPlantCapacity '
            'tanaman × ${_fmt(yieldRange.minPerPlantGram!, decimals: 2)} '
            'g/tanaman = ${_fmt(estMin, decimals: 2)} g',
          );
        }
        const lowerBoundWarning =
            'Nilai estimasi hasil panen hanya merupakan batas bawah hasil '
            'observasi, bukan rentang hasil panen lengkap (nilai referensi dan '
            'maksimum tidak tersedia).';
        warnings.add(lowerBoundWarning);
        limitations.add(lowerBoundWarning);
      } else {
        if (yieldRange.minPerPlantGram != null) {
          estMin = estimatedPlantCapacity * yieldRange.minPerPlantGram!;
          formulas.add(
            'Estimasi hasil panen minimum = $estimatedPlantCapacity tanaman × '
            '${_fmt(yieldRange.minPerPlantGram!, decimals: 2)} g/tanaman = '
            '${_fmt(estMin, decimals: 2)} g',
          );
        }
        if (yieldRange.referencePerPlantGram != null) {
          estRef = estimatedPlantCapacity * yieldRange.referencePerPlantGram!;
          formulas.add(
            'Estimasi hasil panen referensi = $estimatedPlantCapacity tanaman × '
            '${_fmt(yieldRange.referencePerPlantGram!, decimals: 2)} g/tanaman = '
            '${_fmt(estRef, decimals: 2)} g',
          );
        }
        if (yieldRange.maxPerPlantGram != null) {
          estMax = estimatedPlantCapacity * yieldRange.maxPerPlantGram!;
          formulas.add(
            'Estimasi hasil panen maksimum = $estimatedPlantCapacity tanaman × '
            '${_fmt(yieldRange.maxPerPlantGram!, decimals: 2)} g/tanaman = '
            '${_fmt(estMax, decimals: 2)} g',
          );
        }
      }

      if (estMin == null && estRef == null && estMax == null) {
        return _YieldEvaluation(
          yieldBasis: SpaceYieldBasis.unavailable,
          yieldStatus: SpaceValidationStatus.belumTervalidasi,
          yieldLimitationNote:
              'Nilai batas bawah atau hasil per tanaman yang dapat dihitung '
              'tidak tersedia pada spesifikasi "${spec.id}".',
        );
      }

      if (yieldRange.isFullCycle == true) {
        final cycleNote =
            'Estimasi hasil panen didasarkan pada data penelitian satu siklus '
            'penuh${yieldRange.harvestCount != null ? ' (${yieldRange.harvestCount} kali panen)' : ''} '
            'dan bersifat estimasi, bukan hasil pasti.';
        notes.add(cycleNote);
        limitations.add(cycleNote);
      } else if (yieldRange.isFullCycle == false) {
        final partialWarning =
            'PERINGATAN PANEN PARSIAL: hasil pada studi "${spec.id}" '
            'merupakan panen parsial'
            '${yieldRange.harvestCount != null ? ' (${yieldRange.harvestCount} kali panen)' : ''}, '
            'bukan satu siklus penuh.';
        warnings.add(partialWarning);
        limitations.add(partialWarning);
      } else {
        final unknownCycleWarning =
            'Sumber penelitian "${spec.id}" tidak menjelaskan secara lengkap '
            'apakah hasil tersebut mencakup satu siklus penuh; hasil ini tidak '
            'boleh diperlakukan sebagai estimasi satu siklus penuh.';
        warnings.add(unknownCycleWarning);
        limitations.add(unknownCycleWarning);
      }

      if (yieldRange.note?.trim().isNotEmpty == true) {
        limitations.add(yieldRange.note!.trim());
      }

      final yieldStatus = _computeYieldStatus(
        spec: spec,
        yieldRange: yieldRange,
        isPerPlantGramBasis: true,
      );

      return _YieldEvaluation(
        estimatedYieldMinGram: estMin,
        estimatedYieldRefGram: estRef,
        estimatedYieldMaxGram: estMax,
        yieldIsFullCycle: yieldRange.isFullCycle,
        yieldHarvestCount: yieldRange.harvestCount,
        yieldIsLowerBoundOnly: yieldRange.isLowerBoundOnly,
        yieldBasis: SpaceYieldBasis.perPlantGram,
        yieldLimitationNote: limitations.join(' '),
        yieldStatus: yieldStatus,
        formulas: formulas,
        warnings: warnings,
        notes: notes,
      );
    }

    // 2. Basis hanya ton/ha: simpan snapshot penelitian per hektare tanpa konversi maupun ekstrapolasi.
    if (hasTonPerHa) {
      final warnings = <String>[];
      final notes = <String>[];
      final limitations = <String>[];

      const areaLimitation =
          'Data hasil penelitian hanya tersedia dalam satuan ton/hektare '
          '(bukan gram/tanaman). Nilai disimpan sebagai referensi hasil '
          'penelitian per hektare, tidak dikonversi menjadi gram/tanaman, dan '
          'tidak dikalikan dengan luas lahan pengguna karena keterbatasan '
          'ekstrapolasi skala plot, populasi, dan kondisi agroklimat.';
      limitations.add(areaLimitation);
      notes.add(areaLimitation);

      if (yieldRange.isFullCycle == false) {
        final partialWarning =
            'PERINGATAN PANEN PARSIAL: data hasil per hektare pada studi '
            '"${spec.id}" merupakan panen parsial'
            '${yieldRange.harvestCount != null ? ' (${yieldRange.harvestCount} kali panen)' : ''}, '
            'bukan satu siklus penuh.';
        warnings.add(partialWarning);
        limitations.add(partialWarning);
      } else if (yieldRange.isFullCycle == null) {
        final unknownCycleWarning =
            'Sumber penelitian "${spec.id}" tidak menjelaskan secara lengkap '
            'apakah hasil per hektare tersebut mencakup satu siklus penuh.';
        warnings.add(unknownCycleWarning);
        limitations.add(unknownCycleWarning);
      }

      if (yieldRange.isLowerBoundOnly) {
        const lowerBoundWarning =
            'Data hasil per hektare pada sumber hanya merupakan batas bawah '
            'hasil observasi, bukan rentang hasil panen lengkap.';
        warnings.add(lowerBoundWarning);
        limitations.add(lowerBoundWarning);
      }

      if (yieldRange.note?.trim().isNotEmpty == true) {
        limitations.add(yieldRange.note!.trim());
      }

      final yieldStatus = _computeYieldStatus(
        spec: spec,
        yieldRange: yieldRange,
        isPerPlantGramBasis: false,
      );

      return _YieldEvaluation(
        studyYieldMinTonPerHa: yieldRange.minTonPerHa,
        studyYieldRefTonPerHa: yieldRange.referenceTonPerHa,
        studyYieldMaxTonPerHa: yieldRange.maxTonPerHa,
        yieldIsFullCycle: yieldRange.isFullCycle,
        yieldHarvestCount: yieldRange.harvestCount,
        yieldIsLowerBoundOnly: yieldRange.isLowerBoundOnly,
        yieldBasis: SpaceYieldBasis.areaTonPerHa,
        yieldLimitationNote: limitations.join(' '),
        yieldStatus: yieldStatus,
        warnings: warnings,
        notes: notes,
      );
    }

    return const _YieldEvaluation(
      yieldBasis: SpaceYieldBasis.unavailable,
      yieldStatus: SpaceValidationStatus.belumTervalidasi,
    );
  }

  /// Menentukan status validasi hasil panen secara konservatif dan independen
  /// dari [capacityStatus].
  SpaceValidationStatus _computeYieldStatus({
    required SpaceCropSpec spec,
    required SpaceYieldRange yieldRange,
    required bool isPerPlantGramBasis,
  }) {
    final rangeStatus = yieldRange.validationStatus;
    final paramStatus = spec.parameterValidation.yieldStatus;

    if (rangeStatus == SpaceValidationStatus.belumTervalidasi ||
        rangeStatus == SpaceValidationStatus.tidakDirekomendasikan ||
        paramStatus == SpaceValidationStatus.belumTervalidasi ||
        paramStatus == SpaceValidationStatus.tidakDirekomendasikan) {
      return SpaceValidationStatus.belumTervalidasi;
    }

    final isDirectStudyYield =
        rangeStatus == SpaceValidationStatus.tervalidasiLangsung &&
            paramStatus == SpaceValidationStatus.tervalidasiLangsung;

    if (isPerPlantGramBasis &&
        isDirectStudyYield &&
        yieldRange.isFullCycle == true &&
        !yieldRange.isLowerBoundOnly) {
      return SpaceValidationStatus.tervalidasiLangsung;
    }

    return SpaceValidationStatus.tervalidasiParsial;
  }

  _OverlayParam<double> _overlayDouble({
    required String parameterKey,
    required String label,
    required double? requestValue,
    required double? specValue,
    required SpaceValidationStatus studyStatus,
    required String unit,
  }) {
    if (requestValue == null && specValue == null) {
      return _OverlayParam<double>(
        value: null,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.notProvided,
          validationStatus: SpaceValidationStatus.belumTervalidasi,
        ),
      );
    }

    if (requestValue == null && specValue != null) {
      return _OverlayParam<double>(
        value: specValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.catalogStudy,
          valueSummary: '${_fmt(specValue)} $unit',
          validationStatus: studyStatus,
        ),
      );
    }

    if (requestValue != null && specValue == null) {
      return _OverlayParam<double>(
        value: requestValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.manualInput,
          valueSummary: '${_fmt(requestValue)} $unit',
          validationStatus: SpaceValidationStatus.belumTervalidasi,
        ),
      );
    }

    final sameAsStudy = (requestValue! - specValue!).abs() < _epsilon;
    if (sameAsStudy) {
      return _OverlayParam<double>(
        value: specValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.catalogStudy,
          valueSummary: '${_fmt(specValue)} $unit',
          validationStatus: studyStatus,
        ),
      );
    }

    return _OverlayParam<double>(
      value: requestValue,
      provenance: SpaceParameterProvenance(
        parameterKey: parameterKey,
        label: label,
        origin: SpaceParameterOrigin.manualOverride,
        valueSummary: '${_fmt(requestValue)} $unit',
        validationStatus: SpaceValidationStatus.belumTervalidasi,
        note: 'Mengubah nilai studi (${_fmt(specValue)} $unit) menjadi '
            '${_fmt(requestValue)} $unit.',
      ),
    );
  }

  _OverlayParam<int> _overlayInt({
    required String parameterKey,
    required String label,
    required int? requestValue,
    required int? specValue,
    required SpaceValidationStatus studyStatus,
    required String unit,
  }) {
    if (requestValue == null && specValue == null) {
      return _OverlayParam<int>(
        value: null,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.notProvided,
          validationStatus: SpaceValidationStatus.belumTervalidasi,
        ),
      );
    }

    if (requestValue == null && specValue != null) {
      return _OverlayParam<int>(
        value: specValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.catalogStudy,
          valueSummary: '$specValue $unit',
          validationStatus: studyStatus,
        ),
      );
    }

    if (requestValue != null && specValue == null) {
      return _OverlayParam<int>(
        value: requestValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.manualInput,
          valueSummary: '$requestValue $unit',
          validationStatus: SpaceValidationStatus.belumTervalidasi,
        ),
      );
    }

    if (requestValue == specValue) {
      return _OverlayParam<int>(
        value: specValue,
        provenance: SpaceParameterProvenance(
          parameterKey: parameterKey,
          label: label,
          origin: SpaceParameterOrigin.catalogStudy,
          valueSummary: '$specValue $unit',
          validationStatus: studyStatus,
        ),
      );
    }

    return _OverlayParam<int>(
      value: requestValue,
      provenance: SpaceParameterProvenance(
        parameterKey: parameterKey,
        label: label,
        origin: SpaceParameterOrigin.manualOverride,
        valueSummary: '$requestValue $unit',
        validationStatus: SpaceValidationStatus.belumTervalidasi,
        note: 'Mengubah nilai studi ($specValue $unit) menjadi '
            '$requestValue $unit.',
      ),
    );
  }

  SpacePlanResult _evaluateBedOrientation({
    required SpaceLandAreaSummary area,
    required double bedWidthCm,
    required double furrowWidthCm,
    required double rowSpacingCm,
    required double plantSpacingCm,
    required int? explicitRowsPerBed,
    required double bedEdgeMarginCm,
    required SpaceBedOrientation resolvedOrientation,
    required bool includeOuterFurrows,
  }) {
    final isAlongLength =
        resolvedOrientation == SpaceBedOrientation.alongLength;
    final bedLengthCm =
        isAlongLength ? area.effectiveLengthCm : area.effectiveWidthCm;
    final bedSpanCm =
        isAlongLength ? area.effectiveWidthCm : area.effectiveLengthCm;

    // Jika includeOuterFurrows aktif:
    // - Pada orientasi alongLength, sisi lebar lahan sudah dipotong
    //   accessPathWidthCm di salah satu sisi luar. Agar parit tepi tidak
    //   dihitung ganda bersama jalur akses, sisi bersebelahan jalur akses
    //   hanya membutuhkan tambahan max(0, furrowWidth - accessPathWidth),
    //   sedangkan sisi seberangnya membutuhkan 1 parit penuh (furrowWidth).
    // - Pada orientasi alongWidth, jalur akses berjalan tegak lurus di ujung
    //   bedengan sehingga kedua sisi samping blok bedengan membutuhkan
    //   2 × furrowWidth.
    double outerFurrowAllowanceCm = 0.0;
    if (includeOuterFurrows) {
      if (isAlongLength) {
        final accessSideExtraCm =
            math.max(0.0, furrowWidthCm - area.accessPathWidthCm);
        outerFurrowAllowanceCm = accessSideExtraCm + furrowWidthCm;
      } else {
        outerFurrowAllowanceCm = 2 * furrowWidthCm;
      }
    }

    final usableSpanForBedsCm = math.max(0.0, bedSpanCm - outerFurrowAllowanceCm);
    final bedCount = bedLengthCm <= 0
        ? 0
        : _countPackedUnits(
            availableCm: usableSpanForBedsCm,
            unitSizeCm: bedWidthCm,
            gapCm: furrowWidthCm,
          );

    final hasExplicitBedMargin = bedEdgeMarginCm > 0;
    final rawUsableBedWidthCm = bedWidthCm - (2 * bedEdgeMarginCm);
    final rawUsableBedLengthCm = bedLengthCm - (2 * bedEdgeMarginCm);
    final usableBedWidthCm = math.max(0.0, rawUsableBedWidthCm);
    final usableBedLengthCm = math.max(0.0, rawUsableBedLengthCm);

    final warnings = <String>[...area.warnings];

    int resolvedRowsPerBed = 0;
    int plantsPerRowInBed = 0;
    int plantsPerBed = 0;
    int totalPlants = 0;
    int totalLayoutRows = 0;
    int totalLayoutColumns = 0;

    if (bedCount == 0) {
      if (area.effectiveAreaSqm > 0) {
        final requiredSpanForOneBed = bedWidthCm + outerFurrowAllowanceCm;
        warnings.add(
          'Bentang efektif untuk jajaran bedengan (${_fmt(bedSpanCm)} cm) '
          'terlalu kecil untuk membentuk 1 bedengan selebar '
          '${_fmt(bedWidthCm)} cm'
          '${includeOuterFurrows ? ' beserta alokasi parit tepi luar (${_fmt(outerFurrowAllowanceCm)} cm, minimal ${_fmt(requiredSpanForOneBed)} cm).' : '.'}',
        );
      }
    } else {
      final maxValidRowsPerBed = _countPlantCentersOnAxis(
        rawSpanCm: rawUsableBedWidthCm,
        spacingCm: rowSpacingCm,
        hasExplicitMargin: hasExplicitBedMargin,
      );

      if (explicitRowsPerBed != null) {
        if (explicitRowsPerBed > maxValidRowsPerBed) {
          resolvedRowsPerBed = 0;
          warnings.add(
            'Lebar tanam bersih bedengan (${_fmt(usableBedWidthCm)} cm) tidak '
            'mencukupi untuk $explicitRowsPerBed baris dengan jarak antarbaris '
            '${_fmt(rowSpacingCm)} cm (maksimum $maxValidRowsPerBed baris).',
          );
        } else {
          resolvedRowsPerBed = explicitRowsPerBed;
        }
      } else {
        resolvedRowsPerBed = maxValidRowsPerBed;
      }

      plantsPerRowInBed = _countPlantCentersOnAxis(
        rawSpanCm: rawUsableBedLengthCm,
        spacingCm: plantSpacingCm,
        hasExplicitMargin: hasExplicitBedMargin,
      );

      plantsPerBed = math.max(0, resolvedRowsPerBed * plantsPerRowInBed);
      totalPlants = math.max(0, bedCount * plantsPerBed);
      if (plantsPerBed > 0) {
        totalLayoutRows = bedCount * resolvedRowsPerBed;
        totalLayoutColumns = plantsPerRowInBed;
      } else if (warnings.length == area.warnings.length) {
        warnings.add(
          'Dimensi efektif bedengan (${_fmt(usableBedLengthCm)} × '
          '${_fmt(usableBedWidthCm)} cm) terlalu kecil untuk jarak tanam '
          '${_fmt(plantSpacingCm)} × ${_fmt(rowSpacingCm)} cm.',
        );
      }
    }

    final formulas = <String>[
      ...area.formulas,
      'Orientasi bedengan = ${resolvedOrientation.displayName} '
          '(panjang bedengan ${_fmt(bedLengthCm)} cm, bentang jajaran '
          '${_fmt(bedSpanCm)} cm)',
      if (includeOuterFurrows)
        'Alokasi parit tepi luar = ${_fmt(outerFurrowAllowanceCm)} cm '
            '→ bentang tersedia untuk blok bedengan = '
            '${_fmt(usableSpanForBedsCm)} cm',
      'Jumlah bedengan = floor((${_fmt(usableSpanForBedsCm)} + '
          '${_fmt(furrowWidthCm)}) / (${_fmt(bedWidthCm)} + '
          '${_fmt(furrowWidthCm)})) = $bedCount (jika bentang tersedia ≥ '
          '${_fmt(bedWidthCm)} cm dan panjang bedengan > 0, else 0)',
      'Lebar tanam bersih bedengan = max(0, ${_fmt(bedWidthCm)} - '
          '2 × ${_fmt(bedEdgeMarginCm)}) = ${_fmt(usableBedWidthCm)} cm',
      'Panjang tanam bersih bedengan = max(0, ${_fmt(bedLengthCm)} - '
          '2 × ${_fmt(bedEdgeMarginCm)}) = ${_fmt(usableBedLengthCm)} cm',
      if (bedCount == 0) ...[
        'Karena jumlah bedengan = 0, seluruh nilai turunan '
            '(baris/bedeng, tanaman/baris, tanaman/bedeng, tata letak) = 0',
      ] else ...[
        if (hasExplicitBedMargin) ...[
          'Baris per bedengan (Opsi A, margin bedengan eksplisit) = '
              '$resolvedRowsPerBed'
              '${explicitRowsPerBed != null ? ' (input eksplisit $explicitRowsPerBed)' : ''}',
          'Tanaman per baris bedengan (Opsi A, margin bedengan eksplisit) = '
              '${rawUsableBedLengthCm + _epsilon < 0 ? '0 (panjang bersih mentah < 0)' : 'floor(${_fmt(usableBedLengthCm)} / ${_fmt(plantSpacingCm)}) + 1 = $plantsPerRowInBed'}',
        ] else ...[
          'Baris per bedengan (model sel, margin bedengan 0) = '
              '$resolvedRowsPerBed'
              '${explicitRowsPerBed != null ? ' (input eksplisit $explicitRowsPerBed)' : ''}',
          'Tanaman per baris bedengan (model sel, margin bedengan 0) = '
              'floor(${_fmt(usableBedLengthCm)} / ${_fmt(plantSpacingCm)}) = '
              '$plantsPerRowInBed',
        ],
        'Tanaman per bedengan = $resolvedRowsPerBed × $plantsPerRowInBed = '
            '$plantsPerBed tanaman',
        'Kapasitas total = $bedCount bedengan × $plantsPerBed tanaman/bedengan '
            '= $totalPlants tanaman',
      ],
    ];

    final assumptions = <String>[
      ...area.assumptions,
      'Orientasi terpilih: ${resolvedOrientation.displayName} '
          '(panjang tiap bedengan ${_fmt(bedLengthCm)} cm, jajaran bedengan '
          'pada bentang ${_fmt(bedSpanCm)} cm).',
      if (includeOuterFurrows)
        isAlongLength
            ? 'Parit tepi luar aktif (includeOuterFurrows = true): sisi '
                'bersebelahan jalur akses utama (${_fmt(area.accessPathWidthCm)} cm) '
                'tidak dihitung ganda—hanya ditambah kekurangan parit '
                'max(0, parit - jalur akses) = '
                '${_fmt(math.max(0.0, furrowWidthCm - area.accessPathWidthCm))} cm, '
                'ditambah 1 parit luar penuh (${_fmt(furrowWidthCm)} cm) di sisi seberang.'
            : 'Parit tepi luar aktif (includeOuterFurrows = true): pada '
                'orientasi searah lebar lahan, jalur akses berada di ujung '
                'bedengan sehingga kedua sisi samping blok bedengan mendapat '
                'parit tepi penuh (2 × ${_fmt(furrowWidthCm)} cm).'
      else
        'Parit tepi luar nonaktif (includeOuterFurrows = false): jarak '
            'antarbedengan (${_fmt(furrowWidthCm)} cm) hanya ditempatkan di '
            'antara dua bedengan bersebelahan (B bedengan membutuhkan '
            'B×lebar + (B-1)×parit).',
      if (hasExplicitBedMargin)
        'Model Pusat Batang Eksplisit (Opsi A) dalam bedengan: margin tepi '
            'bedengan (${_fmt(bedEdgeMarginCm)} cm) adalah jarak dari tepi '
            'bedengan ke pusat batang terluar (jumlah titik = '
            'floor(D_bersih / jarak) + 1) dan digunakan seragam untuk baris '
            'otomatis, baris eksplisit, maupun tanaman per baris.'
      else
        'Model Sel dalam bedengan (margin tepi bedengan = 0 cm): jumlah baris '
            'dan tanaman per baris memakai floor(D_bersih / jarak) sehingga '
            'tersedia setengah jarak tanam di tepi bedengan, seragam untuk '
            'baris otomatis dan eksplisit.',
    ];

    return SpacePlanResult(
      totalAreaSqm: area.totalAreaSqm,
      effectiveAreaSqm: area.effectiveAreaSqm,
      effectiveLengthCm: area.effectiveLengthCm,
      effectiveWidthCm: area.effectiveWidthCm,
      estimatedPlantCapacity: totalPlants,
      bedCount: bedCount,
      bedOrientation: resolvedOrientation,
      includeOuterFurrows: includeOuterFurrows,
      plantsPerBed: plantsPerBed,
      rowsPerBed: resolvedRowsPerBed,
      plantsPerRowInBed: plantsPerRowInBed,
      layoutRows: totalLayoutRows,
      layoutColumns: totalLayoutColumns,
      capacityStatus: SpaceValidationStatus.belumTervalidasi,
      yieldStatus: SpaceValidationStatus.belumTervalidasi,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
      agronomicNotes: const [
        'Perencanaan bedengan dihitung secara geometris dari dimensi bedengan, '
            'parit, jalur akses, orientasi, dan jarak tanam; estimasi hasil '
            'panen belum dihitung pada tahap ini.',
      ],
    );
  }

  /// Menghitung jumlah pusat titik tanam pada satu sumbu sesuai Opsi A:
  /// - [hasExplicitMargin] == true: `floor(rawSpan / spacing) + 1` bila
  ///   `rawSpan >= 0`, else `0`.
  /// - [hasExplicitMargin] == false: `floor(rawSpan / spacing)` bila
  ///   `rawSpan > 0`, else `0`.
  int _countPlantCentersOnAxis({
    required double rawSpanCm,
    required double spacingCm,
    required bool hasExplicitMargin,
  }) {
    if (spacingCm <= 0) return 0;
    if (hasExplicitMargin) {
      if (rawSpanCm + _epsilon < 0) return 0;
      final nonNegativeSpan = math.max(0.0, rawSpanCm);
      return ((nonNegativeSpan + _epsilon) / spacingCm).floor() + 1;
    }
    return _floorDiv(rawSpanCm, spacingCm);
  }

  void _validateLandDimensions(
    SpaceDimensions dimensions,
    List<String> errors,
  ) {
    _validatePositiveBound(
      dimensions.lengthCm,
      label: 'Panjang lahan',
      minValue: minLandDimensionCm,
      maxValue: maxLandDimensionCm,
      errors: errors,
    );
    _validatePositiveBound(
      dimensions.widthCm,
      label: 'Lebar lahan',
      minValue: minLandDimensionCm,
      maxValue: maxLandDimensionCm,
      errors: errors,
    );
    if (dimensions.heightCm != null) {
      _validatePositiveBound(
        dimensions.heightCm!,
        label: 'Tinggi ruang',
        minValue: minLandDimensionCm,
        maxValue: maxMarginOrPathCm,
        errors: errors,
      );
    }
  }

  void _validatePositiveBound(
    double value, {
    required String label,
    required double minValue,
    required double maxValue,
    required List<String> errors,
  }) {
    if (!value.isFinite) {
      errors.add('$label harus berupa angka yang valid.');
      return;
    }
    if (value <= 0) {
      errors.add('$label harus lebih besar dari 0 cm.');
      return;
    }
    if (value < minValue || value > maxValue) {
      errors.add(
        '$label harus berada dalam rentang ${_fmt(minValue)}–'
        '${_fmt(maxValue)} cm.',
      );
    }
  }

  void _validateNonNegativeBound(
    double value, {
    required String label,
    required double maxValue,
    required List<String> errors,
  }) {
    if (!value.isFinite) {
      errors.add('$label harus berupa angka yang valid.');
      return;
    }
    if (value < 0) {
      errors.add('$label tidak boleh bernilai negatif.');
      return;
    }
    if (value > maxValue) {
      errors.add('$label melebihi batas wajar (${_fmt(maxValue)} cm).');
    }
  }

  int _floorDiv(double availableCm, double stepCm) {
    if (availableCm <= 0 || stepCm <= 0) return 0;
    return math.max(0, ((availableCm + _epsilon) / stepCm).floor());
  }

  int _countPackedUnits({
    required double availableCm,
    required double unitSizeCm,
    required double gapCm,
  }) {
    if (availableCm + _epsilon < unitSizeCm) return 0;
    return math.max(
      0,
      ((availableCm + gapCm + _epsilon) / (unitSizeCm + gapCm)).floor(),
    );
  }

  String _fmt(double value, {int decimals = 1}) {
    if ((value - value.roundToDouble()).abs() < _epsilon) {
      return value.round().toString();
    }
    return value.toStringAsFixed(decimals);
  }
}

/// Alias nama kelas untuk kesiapan ekstensi spesifikasi di lapisan service.
typedef SpaceAgronomySpec = SpaceCropSpec;

class _ResolvedSpecContext {
  final SpaceCropSpec? spec;
  final SpaceMethodPolicyResult policy;
  final SpaceGrowingEnvironment? effectiveEnvironment;

  const _ResolvedSpecContext({
    required this.spec,
    required this.policy,
    required this.effectiveEnvironment,
  });
}

class _OverlayParam<T> {
  final T? value;
  final SpaceParameterProvenance provenance;

  const _OverlayParam({
    required this.value,
    required this.provenance,
  });
}

class _YieldEvaluation {
  final double? estimatedYieldMinGram;
  final double? estimatedYieldRefGram;
  final double? estimatedYieldMaxGram;
  final double? studyYieldMinTonPerHa;
  final double? studyYieldRefTonPerHa;
  final double? studyYieldMaxTonPerHa;
  final bool? yieldIsFullCycle;
  final int? yieldHarvestCount;
  final bool? yieldIsLowerBoundOnly;
  final SpaceYieldBasis yieldBasis;
  final String? yieldLimitationNote;
  final SpaceValidationStatus yieldStatus;
  final List<String> formulas;
  final List<String> warnings;
  final List<String> notes;

  const _YieldEvaluation({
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
    this.yieldStatus = SpaceValidationStatus.belumTervalidasi,
    this.formulas = const [],
    this.warnings = const [],
    this.notes = const [],
  });
}
