/// Tipe sampel yang terdeteksi secara otomatis pada modul SOLASEED.
enum SeedSampleType {
  benihKering('benih_kering', 'Benih Kering'),
  bibitSemai('bibit_semai', 'Bibit Semai'),
  tidakPasti('tidak_pasti', 'Belum Dapat Dipastikan');

  final String wireName;
  final String displayName;

  const SeedSampleType(this.wireName, this.displayName);

  static SeedSampleType fromWireName(Object? raw) {
    final normalized = (raw ?? '').toString().trim().toLowerCase();
    for (final value in SeedSampleType.values) {
      if (value.wireName == normalized ||
          value.name.toLowerCase() == normalized ||
          value.displayName.toLowerCase() == normalized) {
        return value;
      }
    }
    return SeedSampleType.tidakPasti;
  }
}

/// Kategori mutu visual kualitatif tanpa klaim persentase daya kecambah
/// maupun pernyataan pasti hidup/mati.
enum SeedVisualGrade {
  baik('Kondisi Visual Baik'),
  cukup('Perlu Pemeriksaan Lebih Lanjut'),
  kurang('Kondisi Visual Kurang Baik'),
  fotoTidakMemadai('Identifikasi Belum Pasti');

  final String label;

  const SeedVisualGrade(this.label);

  static SeedVisualGrade fromLabel(Object? raw) {
    final normalized = (raw ?? '').toString().trim().toLowerCase();
    if (normalized == 'baik' || normalized == 'kondisi visual baik') {
      return SeedVisualGrade.baik;
    }
    if (normalized == 'cukup' ||
        normalized == 'perlu pemeriksaan lebih lanjut') {
      return SeedVisualGrade.cukup;
    }
    if (normalized == 'kurang' || normalized == 'kondisi visual kurang baik') {
      return SeedVisualGrade.kurang;
    }
    if (normalized == 'foto tidak memadai' ||
        normalized == 'identifikasi belum pasti') {
      return SeedVisualGrade.fotoTidakMemadai;
    }
    for (final value in SeedVisualGrade.values) {
      if (value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return SeedVisualGrade.cukup;
  }
}

/// Hasil terstruktur identifikasi tanaman & evaluasi visual otomatis SOLASEED
/// dari backend `POST /seed-analyze`.
class SeedAnalysisResult {
  static const String uncertainPlantLabel =
      'Jenis tanaman belum dapat dipastikan';

  static const String defaultDisclaimer =
      'Analisis melalui foto hanya menilai karakteristik fisik visual dan tidak dapat mengukur persentase daya kecambah maupun memastikan benih hidup atau mati secara pasti.';

  final bool isPhotoSufficient;
  final String plantType;
  final bool isPlantUncertain;
  final SeedSampleType sampleType;
  final SeedVisualGrade visualGrade;
  final String visualConditionSummary;
  final String confidenceLevel;
  final List<String> visualObservations;
  final List<String> visibleIssues;
  final List<String> recommendations;
  final List<String> limitations;
  final String disclaimer;

  const SeedAnalysisResult({
    required this.isPhotoSufficient,
    required this.plantType,
    this.isPlantUncertain = false,
    required this.sampleType,
    required this.visualGrade,
    this.visualConditionSummary = '',
    this.confidenceLevel = 'sedang',
    required this.visualObservations,
    required this.visibleIssues,
    required this.recommendations,
    required this.limitations,
    this.disclaimer = defaultDisclaimer,
  });

  String get identifiedPlant => plantType;

  String get confidenceDisplayLabel {
    switch (confidenceLevel.toLowerCase()) {
      case 'tinggi':
        return 'Keyakinan Tinggi';
      case 'sedang':
        return 'Keyakinan Sedang';
      default:
        return 'Keyakinan Rendah';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'isPhotoSufficient': isPhotoSufficient,
      'identifiedPlant': plantType,
      'plantType': plantType,
      'isPlantUncertain': isPlantUncertain,
      'detectedSampleType': sampleType.wireName,
      'sampleType': sampleType.wireName,
      'qualityCategory': visualGrade.label,
      'visualGrade': visualGrade.label,
      'visualConditionSummary': visualConditionSummary,
      'confidenceLevel': confidenceLevel,
      'visualObservations': visualObservations,
      'visibleIssues': visibleIssues,
      'recommendations': recommendations,
      'limitations': limitations,
      'disclaimer': disclaimer,
    };
  }

  factory SeedAnalysisResult.fromJson(Map<String, dynamic> json) {
    final isPhotoSufficient = json['isPhotoSufficient'] != false;
    final parsedGrade = SeedVisualGrade.fromLabel(
      json['qualityCategory'] ?? json['visualGrade'],
    );
    final effectiveGrade =
        isPhotoSufficient ? parsedGrade : SeedVisualGrade.fotoTidakMemadai;

    final rawPlant =
        (json['identifiedPlant'] ?? json['plantType'] ?? '').toString().trim();
    final isUncertain =
        !isPhotoSufficient ||
        json['isPlantUncertain'] == true ||
        rawPlant.isEmpty ||
        rawPlant.toLowerCase().contains('belum dapat dipastikan');
    final plantLabel = isUncertain ? uncertainPlantLabel : rawPlant;

    final rawSample = json['detectedSampleType'] ?? json['sampleType'];
    final sampleType = isPhotoSufficient
        ? SeedSampleType.fromWireName(rawSample)
        : SeedSampleType.tidakPasti;

    final rawConf = (json['confidenceLevel'] ?? '').toString().trim().toLowerCase();
    final confidence = !isPhotoSufficient
        ? 'rendah'
        : (rawConf == 'tinggi' || rawConf == 'sedang' || rawConf == 'rendah')
        ? rawConf
        : (isUncertain ? 'rendah' : 'sedang');

    final rawSummary = (json['visualConditionSummary'] ?? '').toString().trim();
    final rawDisclaimer = (json['disclaimer'] ?? '').toString().trim();

    return SeedAnalysisResult(
      isPhotoSufficient: isPhotoSufficient,
      plantType: plantLabel,
      isPlantUncertain: isUncertain,
      sampleType: sampleType,
      visualGrade: effectiveGrade,
      visualConditionSummary: rawSummary.isNotEmpty
          ? rawSummary
          : (isPhotoSufficient
                ? 'Evaluasi visual awal dilakukan berdasarkan tampilan benih/bibit pada foto.'
                : 'Foto kurang jelas atau objek bukan benih/bibit sehingga belum dapat diidentifikasi.'),
      confidenceLevel: confidence,
      visualObservations: _readStringList(json['visualObservations']),
      visibleIssues: _readStringList(json['visibleIssues']),
      recommendations: _readStringList(json['recommendations']),
      limitations: _readStringList(json['limitations']),
      disclaimer:
          rawDisclaimer.isNotEmpty ? rawDisclaimer : defaultDisclaimer,
    );
  }

  static List<String> _readStringList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}
