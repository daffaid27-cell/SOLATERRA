// Model untuk fitur AI Garden Visualization — Before & After (SOLASPACE).
//
// Sepenuhnya terpisah dari SOLACARE dan SOLASPACE manual; menghubungkan gambar
// hasil edit lokal dengan ID `GardenPlanRecord` dan mewajibkan label konsep.

import 'dart:typed_data';

const String kGardenVisualizationConceptLabel =
    'VISUALISASI KONSEP — BUKAN DESAIN TEKNIK FINAL';

/// Respons terdekode dari endpoint backend `/garden-visualize`.
class GardenVisualizationResponse {
  final Uint8List imageBytes;
  final String mimeType;
  final String changeDescription;
  final String modelUsed;
  final String conceptLabel;

  const GardenVisualizationResponse({
    required this.imageBytes,
    required this.mimeType,
    required this.changeDescription,
    required this.modelUsed,
    this.conceptLabel = kGardenVisualizationConceptLabel,
  });
}

/// Metadata lokal visualisasi Before–After yang terhubung dengan [gardenRecordId].
///
/// Tidak menyimpan Base64 gambar di `SharedPreferences`; hanya menyimpan path
/// file gambar permanen di folder `solaspace_garden_visualizations`.
class GardenVisualizationRecord {
  final String id;
  final String gardenRecordId;
  final String beforeImagePath;
  final String afterImagePath;
  final String? cloudBeforePhotoPath;
  final String? cloudAfterPhotoPath;
  final DateTime createdAt;
  final String systemName;
  final String changeDescription;
  final String modelUsed;
  final String conceptLabel;

  const GardenVisualizationRecord({
    required this.id,
    required this.gardenRecordId,
    required this.beforeImagePath,
    required this.afterImagePath,
    this.cloudBeforePhotoPath,
    this.cloudAfterPhotoPath,
    required this.createdAt,
    required this.systemName,
    required this.changeDescription,
    required this.modelUsed,
    this.conceptLabel = kGardenVisualizationConceptLabel,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'gardenRecordId': gardenRecordId,
        'beforeImagePath': beforeImagePath,
        'afterImagePath': afterImagePath,
        if (cloudBeforePhotoPath != null && cloudBeforePhotoPath!.isNotEmpty)
          'cloudBeforePhotoPath': cloudBeforePhotoPath,
        if (cloudAfterPhotoPath != null && cloudAfterPhotoPath!.isNotEmpty)
          'cloudAfterPhotoPath': cloudAfterPhotoPath,
        'createdAt': createdAt.toIso8601String(),
        'systemName': systemName,
        'changeDescription': changeDescription,
        'modelUsed': modelUsed,
        'conceptLabel': conceptLabel,
      };

  factory GardenVisualizationRecord.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt'];
    final parsedDate =
        rawDate is String ? (DateTime.tryParse(rawDate) ?? DateTime.now()) : DateTime.now();
    final rawLabel =
        json['conceptLabel'] is String ? (json['conceptLabel'] as String).trim() : '';
    final rawCloudBefore = json['cloudBeforePhotoPath']?.toString().trim();
    final rawCloudAfter =
        (json['cloudAfterPhotoPath'] ?? json['photo_storage_path'])
            ?.toString()
            .trim();

    return GardenVisualizationRecord(
      id: (json['id'] ?? '').toString(),
      gardenRecordId: (json['gardenRecordId'] ?? '').toString(),
      beforeImagePath:
          json['beforeImagePath'] is String ? json['beforeImagePath'] as String : '',
      afterImagePath:
          json['afterImagePath'] is String ? json['afterImagePath'] as String : '',
      cloudBeforePhotoPath:
          (rawCloudBefore != null && rawCloudBefore.isNotEmpty)
              ? rawCloudBefore
              : null,
      cloudAfterPhotoPath:
          (rawCloudAfter != null && rawCloudAfter.isNotEmpty)
              ? rawCloudAfter
              : null,
      createdAt: parsedDate,
      systemName:
          json['systemName'] is String ? (json['systemName'] as String).trim() : '',
      changeDescription: json['changeDescription'] is String
          ? (json['changeDescription'] as String).trim()
          : '',
      modelUsed:
          json['modelUsed'] is String ? (json['modelUsed'] as String).trim() : '',
      conceptLabel:
          rawLabel.isNotEmpty ? rawLabel : kGardenVisualizationConceptLabel,
    );
  }
}
