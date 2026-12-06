import 'package:solaterra/features/solacare/models/care_analysis_result.dart';

/// Model catatan pemeriksaan tanaman pada fitur SOLACARE.
class CareRecord {
  final String id;
  final String plantType;
  final String imagePath;
  final String? cloudPhotoPath;
  final DateTime createdAt;
  final String analysisStatus;
  final CareAnalysisResult? analysisResult;
  final String? errorMessage;

  const CareRecord({
    required this.id,
    required this.plantType,
    required this.imagePath,
    this.cloudPhotoPath,
    required this.createdAt,
    required this.analysisStatus,
    this.analysisResult,
    this.errorMessage,
  });

  /// Membuat salinan [CareRecord] dengan nilai tertentu yang diperbarui.
  CareRecord copyWith({
    String? id,
    String? plantType,
    String? imagePath,
    String? cloudPhotoPath,
    bool clearCloudPhotoPath = false,
    DateTime? createdAt,
    String? analysisStatus,
    CareAnalysisResult? analysisResult,
    String? errorMessage,
    bool clearAnalysisResult = false,
    bool clearErrorMessage = false,
  }) {
    return CareRecord(
      id: id ?? this.id,
      plantType: plantType ?? this.plantType,
      imagePath: imagePath ?? this.imagePath,
      cloudPhotoPath: clearCloudPhotoPath
          ? null
          : (cloudPhotoPath ?? this.cloudPhotoPath),
      createdAt: createdAt ?? this.createdAt,
      analysisStatus: analysisStatus ?? this.analysisStatus,
      analysisResult: clearAnalysisResult
          ? null
          : (analysisResult ?? this.analysisResult),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }

  /// Mengubah [CareRecord] menjadi Map JSON untuk disimpan ke penyimpanan lokal.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'plantType': plantType,
      'imagePath': imagePath,
      if (cloudPhotoPath != null && cloudPhotoPath!.isNotEmpty)
        'cloudPhotoPath': cloudPhotoPath,
      'createdAt': createdAt.toIso8601String(),
      'analysisStatus': analysisStatus,
      'analysisResult': analysisResult?.toJson(),
      'errorMessage': errorMessage,
    };
  }

  /// Membentuk [CareRecord] dari data Map JSON.
  ///
  /// Tetap kompatibel dengan data lama yang belum memiliki field
  /// [analysisResult] maupun [errorMessage].
  factory CareRecord.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt'] as String?;
    final rawAnalysis = json['analysisResult'];
    final rawError = json['errorMessage'];
    final rawCloudPath = (json['cloudPhotoPath'] ?? json['photo_storage_path'])
        ?.toString()
        .trim();

    return CareRecord(
      id: (json['id'] ?? '').toString(),
      plantType: (json['plantType'] ?? 'Cabai').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      cloudPhotoPath: (rawCloudPath != null && rawCloudPath.isNotEmpty)
          ? rawCloudPath
          : null,
      createdAt: rawDate != null
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
      analysisStatus: (json['analysisStatus'] ?? 'Menunggu Analisis').toString(),
      analysisResult: rawAnalysis is Map
          ? CareAnalysisResult.fromJson(Map<String, dynamic>.from(rawAnalysis))
          : null,
      errorMessage: rawError?.toString(),
    );
  }
}
