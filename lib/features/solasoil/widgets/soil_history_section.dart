// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/widgets/soil_ui_tokens.dart';

/// Daftar riwayat analisis tanah SOLASOIL dengan dukungan lihat detail
/// dan konfirmasi hapus per entri maupun hapus semua.
class SoilHistorySection extends StatelessWidget {
  final List<SoilAnalysisRecord> records;
  final bool isLoading;
  final bool isDeleting;
  final String? errorMessage;
  final ValueChanged<SoilAnalysisRecord> onViewDetail;
  final ValueChanged<SoilAnalysisRecord> onRequestDelete;
  final VoidCallback onRequestClearAll;

  const SoilHistorySection({
    super.key,
    required this.records,
    required this.isLoading,
    required this.isDeleting,
    this.errorMessage,
    required this.onViewDetail,
    required this.onRequestDelete,
    required this.onRequestClearAll,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading && records.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          children: [
            CircularProgressIndicator(color: SoilUiTokens.forestGreen),
            SizedBox(height: 12),
            Text(
              'Memuat riwayat analisis tanah...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: SoilUiTokens.forestGreen,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (errorMessage != null && errorMessage!.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SoilUiTokens.tomatoRed.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SoilUiTokens.tomatoRed.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              errorMessage!,
              style: const TextStyle(
                fontSize: 12,
                color: SoilUiTokens.tomatoRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        if (records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: SoilUiTokens.forestGreen.withValues(alpha: 0.12),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history, color: SoilUiTokens.forestGreen),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Riwayat Analisis Tanah Belum Tersedia',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: SoilUiTokens.forestGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Hasil analisis yang Anda simpan pada tab Analisis Tanah akan tersimpan secara lokal di sini. SOLASOIL tidak membuat riwayat tiruan.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Riwayat Analisis SOLASOIL (${records.length})',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: SoilUiTokens.forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: const Key('soil_clear_all_history_button'),
                onPressed: isDeleting ? null : onRequestClearAll,
                icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                label: const Text('Hapus Semua'),
                style: TextButton.styleFrom(
                  foregroundColor: SoilUiTokens.tomatoRed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...records.map(
            (record) => _SoilHistoryCard(
              record: record,
              isDeleting: isDeleting,
              onViewDetail: () => onViewDetail(record),
              onDelete: () => onRequestDelete(record),
            ),
          ),
        ],
      ],
    );
  }
}

class _SoilHistoryCard extends StatelessWidget {
  final SoilAnalysisRecord record;
  final bool isDeleting;
  final VoidCallback onViewDetail;
  final VoidCallback onDelete;

  const _SoilHistoryCard({
    required this.record,
    required this.isDeleting,
    required this.onViewDetail,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SoilUiTokens.suitabilityColor(record.suitabilityLevel);
    final phPart = record.input.soilPh != null
        ? 'pH ${record.input.soilPh!.toStringAsFixed(1)}'
        : 'pH —';
    final moistPart = record.input.soilMoisturePercent != null
        ? 'Kelembapan ${record.input.soilMoisturePercent!.toStringAsFixed(0)}%'
        : 'Kelembapan —';
    final texPart = record.input.soilTexture?.label ?? 'Tekstur —';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SoilUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.cropId.displayName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: SoilUiTokens.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      SoilUiTokens.formatDateTime(record.analyzedAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    SoilUiTokens.formatSuitabilityBadge(record),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$phPart • $moistPart • $texPart',
            style: const TextStyle(
              fontSize: 11.5,
              color: Colors.black87,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Kelengkapan: ${record.completeness.label}',
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                key: Key('soil_history_detail_${record.id}'),
                onPressed: onViewDetail,
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Lihat Detail'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SoilUiTokens.forestGreen,
                  side: BorderSide(
                    color: SoilUiTokens.forestGreen.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              TextButton.icon(
                key: Key('soil_history_delete_${record.id}'),
                onPressed: isDeleting ? null : onDelete,
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Hapus'),
                style: TextButton.styleFrom(
                  foregroundColor: SoilUiTokens.tomatoRed,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
