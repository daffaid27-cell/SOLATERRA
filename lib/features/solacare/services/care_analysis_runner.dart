import 'dart:typed_data';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_ai_service.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';

/// Hasil eksekusi analisis atau analisis ulang pada sebuah [CareRecord].
class CareAnalysisOutcome {
  final CareRecord record;
  final bool isSuccess;
  final String message;

  const CareAnalysisOutcome({
    required this.record,
    required this.isSuccess,
    required this.message,
  });
}

/// Mengoordinasikan alur analisis AI dan pembaruan [CareRecord] di penyimpanan
/// lokal secara seragam untuk halaman utama dan halaman detail SOLACARE.
class CareAnalysisRunner {
  static const String interruptedMessage =
      'Proses analisis sebelumnya terhenti sebelum selesai. Silakan analisis ulang.';

  final CareAiService aiService;
  final CareStorageService storageService;

  const CareAnalysisRunner({
    required this.aiService,
    required this.storageService,
  });

  /// Memuat riwayat dan memulihkan record yang masih `'Sedang Dianalisis'` jika
  /// [recoverInterrupted] bernilai `true`.
  Future<List<CareRecord>> loadRecords({
    bool recoverInterrupted = false,
  }) async {
    final loaded = await storageService.loadRecords();
    if (!recoverInterrupted) return loaded;

    var hasRecovered = false;
    final normalized = loaded.map((record) {
      if (record.analysisStatus == 'Sedang Dianalisis') {
        hasRecovered = true;
        return record.copyWith(
          analysisStatus: 'Gagal Analisis',
          errorMessage: interruptedMessage,
        );
      }
      return record;
    }).toList();

    if (hasRecovered) {
      await storageService.saveRecords(normalized);
    }

    return normalized;
  }

  /// Menjalankan analisis AI untuk [record] secara lintas platform (baik dari
  /// [imageBytes] di Web/RAM, [record.imagePath] lokal, maupun unduhan privat [record.cloudPhotoPath]),
  /// serta mengunggah foto privat jika belum memiliki `cloudPhotoPath`.
  Future<CareAnalysisOutcome> runOnExistingRecord(
    CareRecord record, {
    Uint8List? imageBytes,
    String fileName = 'plant.jpg',
    CloudSyncService? cloudSyncService,
    bool markPendingInStorage = true,
    void Function(CareRecord pendingRecord)? onPendingSaved,
    String? successMessage,
  }) async {
    final sync = cloudSyncService ?? CloudSyncService.instance;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      await sync.cacheSessionPhotoBytes(
        moduleName: 'solacare',
        recordId: record.id,
        bytes: imageBytes,
        fileName: fileName,
      );
    }

    final resolvedPhoto = (imageBytes != null && imageBytes.isNotEmpty)
        ? (bytes: imageBytes, fileName: fileName)
        : await (() async {
            final entry = await sync.resolvePhotoBytes(
              localPath: record.imagePath,
              cloudPhotoPath: record.cloudPhotoPath,
              cacheModule: 'solacare',
              cacheRecordId: record.id,
            );
            return entry == null
                ? null
                : (bytes: entry.bytes, fileName: entry.fileName);
          })();

    if (resolvedPhoto == null || resolvedPhoto.bytes.isEmpty) {
      return CareAnalysisOutcome(
        record: record,
        isSuccess: false,
        message:
            'File foto permanen tidak ditemukan sehingga tidak dapat dianalisis.',
      );
    }

    var uploadedCloudPath = record.cloudPhotoPath;
    String? uploadWarning;
    if ((uploadedCloudPath == null || uploadedCloudPath.isEmpty) &&
        sync.isCloudReady) {
      uploadedCloudPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: record.id,
        bytes: resolvedPhoto.bytes,
        fileName: resolvedPhoto.fileName,
        existingCloudPath: record.cloudPhotoPath,
        onError: (msg) => uploadWarning = msg,
      );
    }

    var activeRecord = record.copyWith(cloudPhotoPath: uploadedCloudPath);
    if (markPendingInStorage ||
        uploadedCloudPath != record.cloudPhotoPath) {
      activeRecord = activeRecord.copyWith(
        analysisStatus: markPendingInStorage
            ? 'Sedang Dianalisis'
            : activeRecord.analysisStatus,
        clearErrorMessage: markPendingInStorage,
      );
      try {
        await storageService.updateRecord(activeRecord);
      } catch (_) {
        if (uploadedCloudPath != record.cloudPhotoPath) {
          await sync.rollbackFailedPhotoSave(
            uploadedCloudPath: uploadedCloudPath,
            preservedOldCloudPath: record.cloudPhotoPath,
          );
        }
        rethrow;
      }
      if (uploadedCloudPath != null &&
          uploadedCloudPath.isNotEmpty &&
          record.cloudPhotoPath != null &&
          record.cloudPhotoPath!.isNotEmpty &&
          uploadedCloudPath != record.cloudPhotoPath) {
        await sync.commitPhotoReplacement(
          oldCloudPath: record.cloudPhotoPath,
          newCloudPath: uploadedCloudPath,
        );
      }
      onPendingSaved?.call(activeRecord);
    }

    try {
      final analysisMode =
          activeRecord.plantType == CareAiService.autoDetectLabel
              ? 'auto'
              : 'manual';

      final result = await aiService.analyzePlantBytes(
        bytes: resolvedPhoto.bytes,
        plantType: activeRecord.plantType,
        fileName: resolvedPhoto.fileName,
        analysisMode: analysisMode,
      );

      final isUncertainOutcome = result.isUncertain || result.isPlantUncertain;
      final updatedRecord = activeRecord.copyWith(
        analysisStatus: isUncertainOutcome ? 'Tidak Yakin' : 'Selesai',
        analysisResult: result,
        clearErrorMessage: true,
      );

      await storageService.updateRecord(updatedRecord);

      final String message;
      if (result.isPlantUncertain) {
        message =
            'Jenis tanaman pada foto belum dapat dipastikan. Lihat saran pada detail pemeriksaan.';
      } else if (result.isUncertain) {
        message = 'Foto belum cukup jelas untuk diagnosis pasti.';
      } else {
        final displayPlant = result.detectedPlantType ?? activeRecord.plantType;
        message = successMessage ?? 'Analisis $displayPlant selesai!';
      }

      final finalMessage = (uploadWarning != null &&
              (updatedRecord.cloudPhotoPath == null ||
                  updatedRecord.cloudPhotoPath!.isEmpty))
          ? '$message (Foto tersimpan lokal dan akan disinkronkan saat online.)'
          : message;

      return CareAnalysisOutcome(
        record: updatedRecord,
        isSuccess: true,
        message: finalMessage,
      );
    } catch (error) {
      final message = error is CareAiException
          ? error.message
          : 'Terjadi kesalahan saat menganalisis foto tanaman.';

      final failedRecord = activeRecord.copyWith(
        analysisStatus: 'Gagal Analisis',
        errorMessage: message,
      );

      try {
        await storageService.updateRecord(failedRecord);
      } catch (_) {
        // Tetap kembalikan record berstatus gagal agar UI tetap sinkron.
      }

      return CareAnalysisOutcome(
        record: failedRecord,
        isSuccess: false,
        message: message,
      );
    }
  }
}
