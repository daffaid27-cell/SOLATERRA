import 'dart:io';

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

  /// Menjalankan analisis AI untuk [record] yang fotonya sudah tersimpan
  /// permanen, lalu memperbarui status dan hasilnya melalui [storageService].
  Future<CareAnalysisOutcome> runOnExistingRecord(
    CareRecord record, {
    bool markPendingInStorage = true,
    void Function(CareRecord pendingRecord)? onPendingSaved,
    String? successMessage,
  }) async {
    if (!await File(record.imagePath).exists()) {
      return CareAnalysisOutcome(
        record: record,
        isSuccess: false,
        message:
            'File foto permanen tidak ditemukan sehingga tidak dapat dianalisis.',
      );
    }

    var activeRecord = record;
    if (markPendingInStorage) {
      activeRecord = record.copyWith(
        analysisStatus: 'Sedang Dianalisis',
        clearErrorMessage: true,
      );
      await storageService.updateRecord(activeRecord);
      onPendingSaved?.call(activeRecord);
    }

    try {
      final analysisMode =
          activeRecord.plantType == CareAiService.autoDetectLabel
              ? 'auto'
              : 'manual';

      final result = await aiService.analyzePlantImage(
        imagePath: activeRecord.imagePath,
        plantType: activeRecord.plantType,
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

      return CareAnalysisOutcome(
        record: updatedRecord,
        isSuccess: true,
        message: message,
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
