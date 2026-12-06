import 'dart:typed_data';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

/// Hasil eksekusi analisis atau analisis ulang pada [GardenPlanRecord].
class GardenAnalysisOutcome {
  final GardenPlanRecord record;
  final bool isSuccess;
  final String message;

  const GardenAnalysisOutcome({
    required this.record,
    required this.isSuccess,
    required this.message,
  });
}

/// Mengoordinasikan alur analisis AI Smart Garden Planner, pemulihan record
/// yang terhenti, dan penyimpanan lokal secara seragam untuk halaman form dan
/// halaman hasil.
class GardenAnalysisRunner {
  static const String interruptedMessage =
      'Proses analisis sebelumnya terhenti sebelum selesai. Silakan coba analisis ulang.';

  final GardenAiService aiService;
  final GardenStorageService storageService;

  const GardenAnalysisRunner({
    required this.aiService,
    required this.storageService,
  });

  /// Memuat riwayat dan memulihkan record yang tertinggal pada status
  /// `Sedang Dianalisis` ketika aplikasi sebelumnya ditutup paksa.
  Future<List<GardenPlanRecord>> loadRecords({
    bool recoverInterrupted = false,
  }) async {
    final loaded = await storageService.loadRecords();
    if (!recoverInterrupted) return loaded;

    var hasRecovered = false;
    final normalized = loaded.map((record) {
      if (record.analysisStatus == GardenAnalysisStatus.analyzing) {
        hasRecovered = true;
        return record.copyWith(
          analysisStatus: GardenAnalysisStatus.failed,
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
  /// [imageBytes] Web/RAM, [record.imagePath] lokal, maupun unduhan privat [record.cloudPhotoPath]),
  /// lalu mengunggah foto privat jika belum memiliki `cloudPhotoPath`.
  Future<GardenAnalysisOutcome> runOnExistingRecord(
    GardenPlanRecord record, {
    Uint8List? imageBytes,
    String fileName = 'garden.jpg',
    CloudSyncService? cloudSyncService,
    bool markPendingInStorage = true,
    void Function(GardenPlanRecord pendingRecord)? onPendingSaved,
  }) async {
    final sync = cloudSyncService ?? CloudSyncService.instance;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      await sync.cacheSessionPhotoBytes(
        moduleName: 'solaspace',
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
              cacheModule: 'solaspace',
              cacheRecordId: record.id,
            );
            return entry == null
                ? null
                : (bytes: entry.bytes, fileName: entry.fileName);
          })();

    if (resolvedPhoto == null || resolvedPhoto.bytes.isEmpty) {
      final missingRecord = record.copyWith(
        analysisStatus: GardenAnalysisStatus.failed,
        errorMessage:
            'File foto lokasi tidak ditemukan sehingga tidak dapat dianalisis.',
      );
      try {
        await storageService.updateRecord(missingRecord);
      } catch (_) {}
      return GardenAnalysisOutcome(
        record: missingRecord,
        isSuccess: false,
        message: missingRecord.errorMessage!,
      );
    }

    var uploadedCloudPath = record.cloudPhotoPath;
    String? uploadWarning;
    if ((uploadedCloudPath == null || uploadedCloudPath.isEmpty) &&
        sync.isCloudReady) {
      uploadedCloudPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace',
        recordId: record.id,
        bytes: resolvedPhoto.bytes,
        fileName: resolvedPhoto.fileName,
        existingCloudPath: record.cloudPhotoPath,
        onError: (msg) => uploadWarning = msg,
      );
    }

    var activeRecord = record.copyWith(cloudPhotoPath: uploadedCloudPath);
    if (markPendingInStorage || uploadedCloudPath != record.cloudPhotoPath) {
      activeRecord = activeRecord.copyWith(
        analysisStatus: markPendingInStorage
            ? GardenAnalysisStatus.analyzing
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
      final result = await aiService.analyzeGardenLocationBytes(
        bytes: resolvedPhoto.bytes,
        input: activeRecord.input,
        fileName: resolvedPhoto.fileName,
      );

      final nextStatus = result.isPhotoSufficient
          ? GardenAnalysisStatus.completed
          : GardenAnalysisStatus.photoInsufficient;

      final resolvedLocationName =
          result.detectedLocationType !=
                  DetectedGardenLocationType.belumDapatDipastikan
              ? result.detectedLocationType.displayName
              : (activeRecord.input.locationType?.displayName ??
                  result.detectedLocationType.displayName);

      final resolvedTitle = activeRecord.input.locationType == null
          ? 'Kebun $resolvedLocationName'
          : activeRecord.title;

      final updatedRecord = activeRecord.copyWith(
        title: resolvedTitle,
        analysisStatus: nextStatus,
        result: result,
        clearErrorMessage: true,
      );

      await storageService.updateRecord(updatedRecord);

      final baseMessage = result.isPhotoSufficient
          ? 'Rekomendasi kebun ($resolvedLocationName) selesai!'
          : 'Foto memiliki keterbatasan visual. Lihat catatan dan saran pada hasil.';
      final finalMessage = (uploadWarning != null &&
              (updatedRecord.cloudPhotoPath == null ||
                  updatedRecord.cloudPhotoPath!.isEmpty))
          ? '$baseMessage (Foto tersimpan lokal dan akan disinkronkan saat online.)'
          : baseMessage;

      return GardenAnalysisOutcome(
        record: updatedRecord,
        isSuccess: true,
        message: finalMessage,
      );
    } catch (error) {
      final message = error is GardenAiException
          ? error.message
          : 'Terjadi kesalahan saat menganalisis foto lokasi kebun.';

      final failedRecord = activeRecord.copyWith(
        analysisStatus: GardenAnalysisStatus.failed,
        errorMessage: message,
      );

      try {
        await storageService.updateRecord(failedRecord);
      } catch (_) {
        // Tetap kembalikan record berstatus gagal agar UI tetap sinkron.
      }

      return GardenAnalysisOutcome(
        record: failedRecord,
        isSuccess: false,
        message: message,
      );
    }
  }
}
