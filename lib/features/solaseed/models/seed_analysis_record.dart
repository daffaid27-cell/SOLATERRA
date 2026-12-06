import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';

/// Konstanta status siklus hidup analisis foto benih/bibit SOLASEED.
class SeedAnalysisStatus {
  SeedAnalysisStatus._();

  static const String analyzing = 'Sedang Dianalisis';
  static const String completed = 'Selesai';
  static const String photoInsufficient = 'Foto Kurang Jelas';
  static const String failed = 'Gagal Analisis';
}

/// Rekaman riwayat analisis benih/bibit SOLASEED yang disimpan lokal.
class SeedAnalysisRecord {
  final String id;
  final String plantType;
  final SeedSampleType sampleType;
  final String imagePath;
  final String? cloudPhotoPath;
  final DateTime createdAt;
  final String analysisStatus;
  final SeedAnalysisResult? result;
  final String? errorMessage;

  const SeedAnalysisRecord({
    required this.id,
    required this.plantType,
    required this.sampleType,
    required this.imagePath,
    this.cloudPhotoPath,
    required this.createdAt,
    required this.analysisStatus,
    this.result,
    this.errorMessage,
  });

  bool get hasResult => result != null;
  bool get isCompleted => analysisStatus == SeedAnalysisStatus.completed;
  bool get isFailed => analysisStatus == SeedAnalysisStatus.failed;

  SeedAnalysisRecord copyWith({
    String? id,
    String? plantType,
    SeedSampleType? sampleType,
    String? imagePath,
    String? cloudPhotoPath,
    bool clearCloudPhotoPath = false,
    DateTime? createdAt,
    String? analysisStatus,
    SeedAnalysisResult? result,
    bool clearResult = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return SeedAnalysisRecord(
      id: id ?? this.id,
      plantType: plantType ?? this.plantType,
      sampleType: sampleType ?? this.sampleType,
      imagePath: imagePath ?? this.imagePath,
      cloudPhotoPath: clearCloudPhotoPath
          ? null
          : (cloudPhotoPath ?? this.cloudPhotoPath),
      createdAt: createdAt ?? this.createdAt,
      analysisStatus: analysisStatus ?? this.analysisStatus,
      result: clearResult ? null : (result ?? this.result),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'plantType': plantType,
      'sampleType': sampleType.wireName,
      'imagePath': imagePath,
      if (cloudPhotoPath != null && cloudPhotoPath!.isNotEmpty)
        'cloudPhotoPath': cloudPhotoPath,
      'createdAt': createdAt.toIso8601String(),
      'analysisStatus': analysisStatus,
      'result': result?.toJson(),
      'errorMessage': errorMessage,
    };
  }

  /// Parser defensif agar entri rusak tidak merusak riwayat valid lainnya.
  static SeedAnalysisRecord? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] ?? '').toString().trim();
      final createdAt = DateTime.tryParse(
        (map['createdAt'] ?? '').toString().trim(),
      );
      if (id.isEmpty || createdAt == null) return null;

      final rawPlant = (map['plantType'] ?? 'Cabai Merah Besar').toString().trim();
      final rawStatus = (map['analysisStatus'] ?? SeedAnalysisStatus.failed)
          .toString()
          .trim();
      final rawResult = map['result'];
      final rawCloudPath = (map['cloudPhotoPath'] ?? map['photo_storage_path'])
          ?.toString()
          .trim();

      return SeedAnalysisRecord(
        id: id,
        plantType: rawPlant.isEmpty ? 'Cabai Merah Besar' : rawPlant,
        sampleType: SeedSampleType.fromWireName(map['sampleType']),
        imagePath: (map['imagePath'] ?? '').toString(),
        cloudPhotoPath: (rawCloudPath != null && rawCloudPath.isNotEmpty)
            ? rawCloudPath
            : null,
        createdAt: createdAt,
        analysisStatus:
            rawStatus.isEmpty ? SeedAnalysisStatus.failed : rawStatus,
        result: rawResult is Map
            ? SeedAnalysisResult.fromJson(Map<String, dynamic>.from(rawResult))
            : null,
        errorMessage: map['errorMessage']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }
}
