import 'dart:io';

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

  /// Menjalankan analisis AI untuk [record] yang fotonya sudah tersimpan
  /// permanen, lalu memperbarui status dan hasilnya melalui [storageService].
  Future<GardenAnalysisOutcome> runOnExistingRecord(
    GardenPlanRecord record, {
    bool markPendingInStorage = true,
    void Function(GardenPlanRecord pendingRecord)? onPendingSaved,
  }) async {
    if (!await File(record.imagePath).exists()) {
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

    var activeRecord = record;
    if (markPendingInStorage) {
      activeRecord = record.copyWith(
        analysisStatus: GardenAnalysisStatus.analyzing,
        clearErrorMessage: true,
      );
      await storageService.updateRecord(activeRecord);
      onPendingSaved?.call(activeRecord);
    }

    try {
      final result = await aiService.analyzeGardenLocation(
        imagePath: activeRecord.imagePath,
        input: activeRecord.input,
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

      final message = result.isPhotoSufficient
          ? 'Rekomendasi kebun ($resolvedLocationName) selesai!'
          : 'Foto memiliki keterbatasan visual. Lihat catatan dan saran pada hasil.';

      return GardenAnalysisOutcome(
        record: updatedRecord,
        isSuccess: true,
        message: message,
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
