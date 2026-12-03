/// Model hasil analisis AI Vision untuk pemeriksaan tanaman pada fitur SOLACARE.
class CareAnalysisResult {
  final String conditionName;

  /// Tingkat keyakinan analisis kondisi: `'rendah'`, `'sedang'`, atau `'tinggi'`.
  final String confidenceLevel;
  final bool isUncertain;
  final List<String> visibleSymptoms;
  final List<String> treatments;
  final List<String> preventions;
  final String disclaimer;

  /// Jenis tanaman yang terdeteksi AI (terutama pada mode Deteksi Otomatis).
  final String? detectedPlantType;

  /// Tingkat keyakinan identifikasi jenis tanaman: `'rendah'`, `'sedang'`, `'tinggi'`.
  final String? plantConfidenceLevel;
  final bool isAutoDetected;
  final bool isPlantUncertain;

  const CareAnalysisResult({
    required this.conditionName,
    required this.confidenceLevel,
    required this.isUncertain,
    required this.visibleSymptoms,
    required this.treatments,
    required this.preventions,
    required this.disclaimer,
    this.detectedPlantType,
    this.plantConfidenceLevel,
    this.isAutoDetected = false,
    this.isPlantUncertain = false,
  });

  /// Mengubah [CareAnalysisResult] menjadi Map JSON.
  Map<String, dynamic> toJson() {
    return {
      'conditionName': conditionName,
      'confidenceLevel': confidenceLevel,
      'isUncertain': isUncertain,
      'visibleSymptoms': visibleSymptoms,
      'treatments': treatments,
      'preventions': preventions,
      'disclaimer': disclaimer,
      'detectedPlantType': detectedPlantType,
      'plantConfidenceLevel': plantConfidenceLevel,
      'isAutoDetected': isAutoDetected,
      'isPlantUncertain': isPlantUncertain,
    };
  }

  /// Membentuk [CareAnalysisResult] dari data Map JSON.
  ///
  /// Tetap kompatibel dengan data lama yang belum memiliki field deteksi tanaman.
  factory CareAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawDetectedPlant = json['detectedPlantType']?.toString().trim();
    final rawPlantConfidence = json['plantConfidenceLevel']?.toString().trim();

    return CareAnalysisResult(
      conditionName: (json['conditionName'] ?? 'Tidak diketahui').toString(),
      confidenceLevel: _normalizeConfidence(json['confidenceLevel']),
      isUncertain: json['isUncertain'] == true,
      visibleSymptoms: _parseStringList(json['visibleSymptoms']),
      treatments: _parseStringList(json['treatments']),
      preventions: _parseStringList(json['preventions']),
      disclaimer: (json['disclaimer'] ?? '').toString(),
      detectedPlantType:
          (rawDetectedPlant != null && rawDetectedPlant.isNotEmpty)
              ? rawDetectedPlant
              : null,
      plantConfidenceLevel:
          (rawPlantConfidence != null && rawPlantConfidence.isNotEmpty)
              ? _normalizeConfidence(rawPlantConfidence)
              : null,
      isAutoDetected: json['isAutoDetected'] == true,
      isPlantUncertain: json['isPlantUncertain'] == true,
    );
  }

  static String _normalizeConfidence(dynamic raw) {
    final normalized = (raw ?? 'rendah').toString().trim().toLowerCase();
    if (normalized == 'tinggi' || normalized == 'sedang') {
      return normalized;
    }
    return 'rendah';
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((item) => item?.toString().trim() ?? '')
        .where((text) => text.isNotEmpty)
        .toList();
  }
}
