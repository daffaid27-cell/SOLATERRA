/// Hasil analisis visual foto tanah dari backend AI SOLASOIL (`POST /soil-analyze`).
///
/// Tidak pernah mengklaim nilai terukur untuk pH, NPK, salinitas, kelembapan aktual,
/// atau skor kesuburan numerik hanya dari foto.
class SoilPhotoAnalysisResult {
  static const String mandatoryUnmeasurableNotice =
      'pH tanah, kandungan NPK, salinitas, dan kelembapan aktual: Belum dapat dipastikan melalui foto. Diperlukan alat pengukuran atau pengujian laboratorium.';

  static const String defaultDisclaimer =
      'Analisis visual foto tanah bersifat indikatif awal berdasarkan tampilan permukaan. Parameter kimia dan fisika terukur belum dapat dipastikan melalui foto dan memerlukan alat ukur atau pengujian laboratorium.';

  final bool isPhotoSufficient;
  final String visualCategory;
  final String colorDescription;
  final String estimatedTexture;
  final String structureAndAggregates;
  final String surfaceCondition;
  final String organicMatterIndication;
  final String foreignMaterials;
  final List<String> visualObservations;
  final List<String> potentialStrengths;
  final List<String> potentialWeaknesses;
  final List<String> recommendations;
  final String confidenceLevel;
  final String unmeasurableParametersNotice;
  final List<String> limitations;
  final String disclaimer;

  const SoilPhotoAnalysisResult({
    required this.isPhotoSufficient,
    required this.visualCategory,
    required this.colorDescription,
    required this.estimatedTexture,
    required this.structureAndAggregates,
    required this.surfaceCondition,
    required this.organicMatterIndication,
    required this.foreignMaterials,
    required this.visualObservations,
    required this.potentialStrengths,
    required this.potentialWeaknesses,
    required this.recommendations,
    required this.confidenceLevel,
    this.unmeasurableParametersNotice = mandatoryUnmeasurableNotice,
    required this.limitations,
    this.disclaimer = defaultDisclaimer,
  });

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
      'visualCategory': visualCategory,
      'colorDescription': colorDescription,
      'estimatedTexture': estimatedTexture,
      'structureAndAggregates': structureAndAggregates,
      'surfaceCondition': surfaceCondition,
      'organicMatterIndication': organicMatterIndication,
      'foreignMaterials': foreignMaterials,
      'visualObservations': visualObservations,
      'potentialStrengths': potentialStrengths,
      'potentialWeaknesses': potentialWeaknesses,
      'recommendations': recommendations,
      'confidenceLevel': confidenceLevel,
      'unmeasurableParametersNotice': unmeasurableParametersNotice,
      'limitations': limitations,
      'disclaimer': disclaimer,
    };
  }

  factory SoilPhotoAnalysisResult.fromJson(Map<String, dynamic> json) {
    List<String> parseList(Object? raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final sufficient = json['isPhotoSufficient'] == true;
    final rawConf = (json['confidenceLevel']?.toString() ?? 'rendah')
        .trim()
        .toLowerCase();
    final safeConf = !sufficient
        ? 'rendah'
        : (rawConf == 'tinggi' || rawConf == 'sedang' || rawConf == 'rendah')
        ? rawConf
        : 'sedang';

    final unmeasurable =
        (json['unmeasurableParametersNotice']?.toString().trim() ?? '').isNotEmpty
        ? json['unmeasurableParametersNotice'].toString().trim()
        : mandatoryUnmeasurableNotice;

    final limitations = parseList(json['limitations']);
    if (!limitations.any(
      (l) => l.toLowerCase().contains('belum dapat dipastikan melalui foto'),
    )) {
      limitations.insert(0, mandatoryUnmeasurableNotice);
    }

    return SoilPhotoAnalysisResult(
      isPhotoSufficient: sufficient,
      visualCategory:
          (json['visualCategory']?.toString().trim() ?? '').isNotEmpty
          ? json['visualCategory'].toString().trim()
          : (sufficient ? 'Karakteristik Visual Tanah' : 'Foto Tidak Memadai'),
      colorDescription:
          (json['colorDescription']?.toString().trim() ?? '').isNotEmpty
          ? json['colorDescription'].toString().trim()
          : 'Warna tanah belum dapat diamati dengan jelas.',
      estimatedTexture:
          (json['estimatedTexture']?.toString().trim() ?? '').isNotEmpty
          ? json['estimatedTexture'].toString().trim()
          : 'Tekstur visual belum dapat diperkirakan.',
      structureAndAggregates:
          (json['structureAndAggregates']?.toString().trim() ?? '').isNotEmpty
          ? json['structureAndAggregates'].toString().trim()
          : 'Struktur agregat belum terlihat jelas.',
      surfaceCondition:
          (json['surfaceCondition']?.toString().trim() ?? '').isNotEmpty
          ? json['surfaceCondition'].toString().trim()
          : 'Kondisi permukaan belum dapat dipastikan.',
      organicMatterIndication:
          (json['organicMatterIndication']?.toString().trim() ?? '').isNotEmpty
          ? json['organicMatterIndication'].toString().trim()
          : 'Belum terlihat indikasi bahan organik yang menonjol.',
      foreignMaterials:
          (json['foreignMaterials']?.toString().trim() ?? '').isNotEmpty
          ? json['foreignMaterials'].toString().trim()
          : 'Tidak terlihat material asing dominan.',
      visualObservations: parseList(json['visualObservations']),
      potentialStrengths: parseList(json['potentialStrengths']),
      potentialWeaknesses: parseList(json['potentialWeaknesses']),
      recommendations: parseList(json['recommendations']),
      confidenceLevel: safeConf,
      unmeasurableParametersNotice: unmeasurable,
      limitations: limitations,
      disclaimer: (json['disclaimer']?.toString().trim() ?? '').isNotEmpty
          ? json['disclaimer'].toString().trim()
          : defaultDisclaimer,
    );
  }
}
