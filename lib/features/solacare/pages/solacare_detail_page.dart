// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_ai_service.dart';
import 'package:solaterra/features/solacare/services/care_analysis_runner.dart';
import 'package:solaterra/features/solacare/widgets/care_ui_components.dart';

/// Halaman detail hasil pemeriksaan SOLACARE beserta opsi analisis ulang.
class SolacareDetailPage extends StatefulWidget {
  final CareRecord record;
  final CareAnalysisRunner runner;
  final ValueChanged<CareRecord>? onRecordUpdated;

  const SolacareDetailPage({
    super.key,
    required this.record,
    required this.runner,
    this.onRecordUpdated,
  });

  @override
  State<SolacareDetailPage> createState() => _SolacareDetailPageState();
}

class _SolacareDetailPageState extends State<SolacareDetailPage> {
  late CareRecord _record;
  bool _isReanalyzing = false;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
  }

  Future<void> _reanalyze() async {
    if (_isReanalyzing) return;

    setState(() => _isReanalyzing = true);
    try {
      final outcome = await widget.runner.runOnExistingRecord(
        _record,
        markPendingInStorage: true,
        onPendingSaved: (pending) {
          widget.onRecordUpdated?.call(pending);
          if (mounted) {
            setState(() => _record = pending);
          }
        },
        successMessage: 'Analisis ulang tanaman berhasil diperbarui.',
      );

      widget.onRecordUpdated?.call(outcome.record);
      if (!mounted) return;

      setState(() => _record = outcome.record);
      showCareSnackBar(
        context,
        outcome.message,
        isError: !outcome.isSuccess,
      );
    } finally {
      if (mounted) {
        setState(() => _isReanalyzing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _record.analysisResult;

    return Scaffold(
      backgroundColor: CareColors.botanicalCream,
      appBar: AppBar(
        backgroundColor: CareColors.botanicalCream,
        foregroundColor: CareColors.forestGreen,
        title: const Text(
          'Detail Pemeriksaan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          _buildPhotoCard(),
          const SizedBox(height: 18),
          if (result != null &&
              _record.analysisStatus == 'Gagal Analisis' &&
              (_record.errorMessage?.trim().isNotEmpty ?? false)) ...[
            _buildNoResultCard(),
            const SizedBox(height: 14),
          ],
          if (result != null) ...[
            if (result.isPlantUncertain || result.isUncertain) ...[
              _buildUncertainBanner(result),
              const SizedBox(height: 14),
            ],
            if (result.isAutoDetected || result.detectedPlantType != null) ...[
              _buildPlantIdentificationCard(result),
              const SizedBox(height: 14),
            ],
            _buildConditionCard(result),
            const SizedBox(height: 14),
            _buildListSectionCard(
              title: 'Gejala Terlihat',
              icon: Icons.visibility_outlined,
              accentColor: CareColors.tomatoRed,
              items: result.visibleSymptoms,
              emptyMessage: 'Tidak ada gejala spesifik yang terdeteksi.',
            ),
            const SizedBox(height: 14),
            _buildListSectionCard(
              title: 'Rekomendasi Penanganan',
              icon: Icons.medical_services_outlined,
              accentColor: CareColors.forestGreen,
              items: result.treatments,
              emptyMessage: 'Belum ada saran penanganan khusus.',
            ),
            const SizedBox(height: 14),
            _buildListSectionCard(
              title: 'Langkah Pencegahan',
              icon: Icons.shield_outlined,
              accentColor: CareColors.leafGreen,
              items: result.preventions,
              emptyMessage: 'Belum ada langkah pencegahan tambahan.',
            ),
            if (result.disclaimer.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              _buildDisclaimerCard(result.disclaimer),
            ],
          ] else ...[
            _buildNoResultCard(),
          ],
          const SizedBox(height: 20),
          _buildReanalyzeButton(),
        ],
      ),
    );
  }

  Widget _buildPhotoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 250,
              width: double.infinity,
              color: CareColors.botanicalCream,
              child: CareLocalImage(
                path: _record.imagePath,
                cloudPhotoPath: _record.cloudPhotoPath,
                cacheModule: 'solacare',
                cacheRecordId: _record.id,
                height: 250,
                fit: BoxFit.contain,
                fallbackIconSize: 44,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatCarePlantTitle(
                    selectedPlantType: _record.plantType,
                    autoDetectLabel: CareAiService.autoDetectLabel,
                    detectedPlantType: _record.analysisResult?.detectedPlantType,
                    isPlantUncertain:
                        _record.analysisResult?.isPlantUncertain ?? false,
                  ),
                  style: const TextStyle(
                    color: CareColors.forestGreen,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              CareStatusBadge(status: _record.analysisStatus),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Waktu dokumentasi: ${formatCareDateTime(_record.createdAt)}',
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildUncertainBanner(CareAnalysisResult result) {
    final message = result.isPlantUncertain
        ? 'Jenis tanaman pada foto belum dapat dipastikan sebagai salah satu komoditas target (Cabai, Tomat, Terong, Kentang, atau Paprika). Ambil ulang foto lebih dekat dan jelas.'
        : 'Foto belum dapat dipastikan secara akurat. Pertimbangkan mengambil ulang foto lebih dekat dan terang pada bagian tanaman yang bergejala.';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CareColors.potatoGold.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CareColors.potatoGold),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: CareColors.forestGreen,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: CareColors.forestGreen,
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlantIdentificationCard(CareAnalysisResult result) {
    final detectedName = result.detectedPlantType ?? _record.plantType;
    final plantConfidence = result.plantConfidenceLevel;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result.isAutoDetected
                ? 'Identifikasi Tanaman (Deteksi Otomatis)'
                : 'Jenis Tanaman',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detectedName,
            style: const TextStyle(
              color: CareColors.forestGreen,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (plantConfidence != null) ...[
            const SizedBox(height: 10),
            _buildConfidenceBadge(
              'Keyakinan Identifikasi Tanaman',
              plantConfidence,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConditionCard(CareAnalysisResult result) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Analisis Kondisi Tanaman',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            result.conditionName,
            style: const TextStyle(
              color: CareColors.forestGreen,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          _buildConfidenceBadge(
            'Keyakinan Analisis Kondisi',
            result.confidenceLevel,
          ),
        ],
      ),
    );
  }

  Widget _buildConfidenceBadge(String label, String confidence) {
    final Color badgeColor = switch (confidence) {
      'tinggi' => CareColors.leafGreen,
      'sedang' => CareColors.potatoGold,
      _ => CareColors.tomatoRed,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label: ${confidence[0].toUpperCase()}${confidence.substring(1)}',
        style: TextStyle(
          color: confidence == 'sedang'
              ? CareColors.forestGreen
              : badgeColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildListSectionCard({
    required String title,
    required IconData icon,
    required Color accentColor,
    required List<String> items,
    required String emptyMessage,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: CareColors.forestGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Text(
              emptyMessage,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
                height: 1.5,
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• ',
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDisclaimerCard(String disclaimer) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CareColors.disclaimerBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            color: CareColors.forestGreen,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              disclaimer,
              style: const TextStyle(
                color: CareColors.forestGreen,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultCard() {
    final errorMsg = _record.errorMessage?.trim();
    final hasError = errorMsg != null && errorMsg.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasError
            ? CareColors.tomatoRed.withValues(alpha: 0.08)
            : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: hasError
            ? Border.all(
                color: CareColors.tomatoRed.withValues(alpha: 0.35),
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasError ? Icons.error_outline : Icons.hourglass_empty_rounded,
            color: hasError ? CareColors.tomatoRed : CareColors.forestGreen,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasError
                      ? 'Analisis Gagal'
                      : 'Belum Ada Hasil Analisis AI',
                  style: TextStyle(
                    color: hasError
                        ? CareColors.tomatoRed
                        : CareColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasError
                      ? errorMsg
                      : 'Foto tanaman ini sudah tersimpan permanen. Tekan tombol di bawah untuk menjalankan analisis AI.',
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReanalyzeButton() {
    final label = _isReanalyzing
        ? 'Menganalisis ulang...'
        : (_record.analysisResult == null
            ? 'Analisis Sekarang'
            : 'Analisis Ulang');

    return ElevatedButton.icon(
      onPressed: _isReanalyzing ? null : _reanalyze,
      icon: _isReanalyzing
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.refresh),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: CareColors.forestGreen,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
