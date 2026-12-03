// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Bagian pemilihan komoditas, Crop Impact Analysis, dan Smart Farming
/// Recommendation untuk ketujuh komoditas Solanaceae SOLATERRA.
class ClimateInsightSection extends StatelessWidget {
  final SpaceCropId selectedCrop;
  final ValueChanged<SpaceCropId> onSelectCrop;
  final ClimateInsightBundle insights;
  final VoidCallback onRefreshWeather;

  const ClimateInsightSection({
    super.key,
    required this.selectedCrop,
    required this.onSelectCrop,
    required this.insights,
    required this.onRefreshWeather,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilih Komoditas Budidaya',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: ClimateUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Analisis dampak cuaca dan rekomendasi menyesuaikan tanaman yang Anda pilih.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SpaceCropId.values.map((crop) {
            final isSelected = crop == selectedCrop;
            return ChoiceChip(
              label: Text(crop.displayName),
              selected: isSelected,
              onSelected: (_) => onSelectCrop(crop),
              selectedColor: ClimateUiTokens.forestGreen,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : ClimateUiTokens.forestGreen,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: ClimateUiTokens.forestGreen.withValues(
                    alpha: isSelected ? 1.0 : 0.25,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        if (!insights.isAvailable || insights.cropImpact == null)
          _UnavailableInsightBanner(
            reason:
                insights.unavailableReason ??
                'Data cuaca belum tersedia untuk analisis tanaman.',
            onRefreshWeather: onRefreshWeather,
          )
        else ...[
          _CropImpactCard(analysis: insights.cropImpact!),
          const SizedBox(height: 18),
          const Text(
            'Smart Farming Recommendation',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Urutan berdasarkan prioritas sesuai kondisi aktual, prakiraan, lokasi, dan komoditas terpilih.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          ...insights.recommendations.map(
            (rec) => _SmartRecommendationCard(recommendation: rec),
          ),
        ],
      ],
    );
  }
}

class _UnavailableInsightBanner extends StatelessWidget {
  final String reason;
  final VoidCallback onRefreshWeather;

  const _UnavailableInsightBanner({
    required this.reason,
    required this.onRefreshWeather,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ClimateUiTokens.potatoGold.withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline,
                color: Color(0xFF7D5D0A),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reason,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRefreshWeather,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Perbarui Cuaca'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ClimateUiTokens.forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _CropImpactCard extends StatelessWidget {
  final CropImpactAnalysis analysis;

  const _CropImpactCard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(analysis.overallStatus);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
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
                    const Text(
                      'Crop Impact Analysis',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      analysis.cropName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: ClimateUiTokens.forestGreen,
                      ),
                    ),
                    Text(
                      analysis.scientificName,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(
                label: analysis.actualStatus == analysis.overallStatus
                    ? analysis.overallStatus.label
                    : 'Gabungan: ${analysis.overallStatus.label}',
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _BasisStatusBadge(
                prefix: 'Aktual',
                status: analysis.actualStatus,
              ),
              _BasisStatusBadge(
                prefix: 'Prakiraan',
                status: analysis.forecastStatus,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            analysis.summary,
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.black87,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            analysis.forecastSummary,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Faktor Cuaca Penentu',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 6),
          ...analysis.causingFactors.map(
            (factor) => _FactorTile(factor: factor),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ClimateUiTokens.botanicalCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.health_and_safety_outlined,
                  size: 16,
                  color: ClimateUiTokens.forestGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    analysis.precautionNote,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black87,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 6),
              title: const Text(
                'Dasar Ambang & Referensi Agronomi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ClimateUiTokens.forestGreen,
                ),
              ),
              children: [
                if (analysis.literatureThresholdNote.isNotEmpty) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Ambang Berbasis Literatur',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ClimateUiTokens.forestGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      analysis.literatureThresholdNote,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (analysis.meteorologyStandardNote.isNotEmpty) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Standar Meteorologi BMKG & WMO',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ClimateUiTokens.slateBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      analysis.meteorologyStandardNote,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (analysis.heuristicThresholdNote.isNotEmpty) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Ambang Heuristik Agronomi',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF9A5B00),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      analysis.heuristicThresholdNote,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    analysis.thresholdBasis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black87,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ...analysis.references.map(
                  (ref) => _ReferenceItemCard(reference: ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color _statusColor(CropImpactStatus status) {
    switch (status) {
      case CropImpactStatus.kondusif:
        return ClimateUiTokens.forestGreen;
      case CropImpactStatus.perluPerhatian:
        return const Color(0xFFC46D14);
      case CropImpactStatus.berisiko:
        return ClimateUiTokens.tomatoRed;
    }
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _BasisStatusBadge extends StatelessWidget {
  final String prefix;
  final CropImpactStatus status;

  const _BasisStatusBadge({required this.prefix, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _CropImpactCard._statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        '$prefix: ${status.label}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _FactorTile extends StatelessWidget {
  final CropWeatherFactor factor;

  const _FactorTile({required this.factor});

  @override
  Widget build(BuildContext context) {
    final color = _CropImpactCard._statusColor(factor.impactStatus);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${factor.parameterName} (${factor.observedValue})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: ClimateUiTokens.forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                factor.impactStatus.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Target ideal: ${factor.optimalRange} • ${factor.dataBasis.label}',
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          const SizedBox(height: 4),
          Text(
            factor.explanation,
            style: const TextStyle(
              fontSize: 11.5,
              color: Colors.black87,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _SmartRecommendationCard extends StatelessWidget {
  final SmartFarmingRecommendation recommendation;

  const _SmartRecommendationCard({required this.recommendation});

  @override
  Widget build(BuildContext context) {
    final Color priorityColor;
    switch (recommendation.priority) {
      case RecommendationPriority.tinggi:
        priorityColor = ClimateUiTokens.tomatoRed;
      case RecommendationPriority.sedang:
        priorityColor = const Color(0xFFC46D14);
      case RecommendationPriority.rendah:
        priorityColor = ClimateUiTokens.forestGreen;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ClimateUiTokens.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ClimateUiTokens.botanicalCream,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  recommendation.category.label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: ClimateUiTokens.forestGreen,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  recommendation.priority.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: priorityColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  recommendation.dataBasis.label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            recommendation.title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tindakan: ${recommendation.action}',
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.black87,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Alasan: ${recommendation.reason}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.schedule,
                size: 14,
                color: ClimateUiTokens.forestGreen,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Waktu disarankan: ${recommendation.suggestedTiming}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ClimateUiTokens.forestGreen,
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

class _ReferenceItemCard extends StatelessWidget {
  final AgronomyReference reference;

  const _ReferenceItemCard({required this.reference});

  @override
  Widget build(BuildContext context) {
    final (badgeColor, badgeBg) = switch (reference.verificationStatus) {
      ReferenceVerificationStatus.terverifikasi => (
        ClimateUiTokens.forestGreen,
        ClimateUiTokens.forestGreen.withValues(alpha: 0.10),
      ),
      ReferenceVerificationStatus.terverifikasiSebagian => (
        const Color(0xFF9A5B00),
        const Color(0xFFFFF4E0),
      ),
      ReferenceVerificationStatus.belumTerverifikasi => (
        ClimateUiTokens.tomatoRed,
        ClimateUiTokens.tomatoRed.withValues(alpha: 0.10),
      ),
    };

    final yearLabel = reference.year != null
        ? ' (${reference.year})'
        : ' (tahun belum terverifikasi)';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  reference.sourceTitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  reference.verificationStatus.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Penulis/Lembaga: ${reference.authors}$yearLabel',
            style: const TextStyle(fontSize: 11, color: Colors.black87),
          ),
          Text(
            'Penerbit: ${reference.publisher}',
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          if (reference.sectionOrPage != null)
            Text(
              'Bagian/Halaman: ${reference.sectionOrPage}',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          if (reference.urlOrDoi != null)
            Text(
              'URL/Tautan: ${reference.urlOrDoi}',
              style: const TextStyle(
                fontSize: 10.5,
                color: ClimateUiTokens.slateBlue,
              ),
            ),
          const SizedBox(height: 3),
          Text(
            'Cakupan: ${reference.keyBasis}',
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black87,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Status verifikasi: ${reference.verificationNote}',
            style: const TextStyle(
              fontSize: 10.5,
              color: Colors.black54,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
