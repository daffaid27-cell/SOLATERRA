// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

/// Bagian tampilan estimasi hasil panen yang mematuhi seluruh aturan Yield Guard
/// berdasarkan data aktual [SpacePlanResult] tanpa pernah membuat estimasi baru
/// atau mengonversi satuan lintas basis di lapisan UI.
class SpaceYieldSection extends StatelessWidget {
  final SpacePlanResult result;

  const SpaceYieldSection({
    super.key,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
              const Icon(
                Icons.agriculture_outlined,
                color: SpaceColors.forestGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Estimasi Hasil Panen',
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SpaceValidationStatusBadge.yieldEstimate(
                status: result.yieldStatus,
              ),
              _buildBasisPill(),
            ],
          ),
          const SizedBox(height: 14),
          _buildYieldBody(),
          if (result.yieldLimitationNote != null &&
              result.yieldLimitationNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            SpaceWarningBanner.yieldAssumptions(
              messages: [result.yieldLimitationNote!.trim()],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBasisPill() {
    final String label;
    final Color foreground;
    final Color background;
    final IconData icon;

    switch (result.yieldBasis) {
      case SpaceYieldBasis.perPlantGram:
        if (result.yieldIsLowerBoundOnly == true) {
          label = 'Batas Bawah Observasi';
          foreground = SpaceColors.forestGreen;
          background = SpaceColors.potatoGold.withValues(alpha: 0.32);
          icon = Icons.vertical_align_bottom_rounded;
        } else if (result.yieldIsFullCycle == true) {
          label = 'Satu Siklus Penuh';
          foreground = SpaceColors.forestGreen;
          background = SpaceColors.leafGreen.withValues(alpha: 0.20);
          icon = Icons.check_circle_outline;
        } else if (result.yieldIsFullCycle == false) {
          label = result.yieldHarvestCount != null
              ? 'Panen Parsial (${result.yieldHarvestCount}× panen)'
              : 'Panen Parsial';
          foreground = SpaceColors.forestGreen;
          background = SpaceColors.potatoGold.withValues(alpha: 0.32);
          icon = Icons.timelapse_outlined;
        } else {
          label = 'Siklus Panen Belum Diketahui';
          foreground = SpaceColors.eggplantPurple;
          background = SpaceColors.eggplantPurple.withValues(alpha: 0.14);
          icon = Icons.help_outline_rounded;
        }
        break;
      case SpaceYieldBasis.areaTonPerHa:
        label = 'Data Sumber per Hektare (ton/ha)';
        foreground = SpaceColors.eggplantPurple;
        background = SpaceColors.eggplantPurple.withValues(alpha: 0.14);
        icon = Icons.landscape_outlined;
        break;
      case SpaceYieldBasis.unavailable:
        label = 'Data Panen Tidak Tersedia';
        foreground = SpaceColors.eggplantPurple;
        background = SpaceColors.botanicalCream;
        icon = Icons.info_outline;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: foreground.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYieldBody() {
    switch (result.yieldBasis) {
      case SpaceYieldBasis.perPlantGram:
        if (result.yieldIsLowerBoundOnly == true) {
          return _buildLowerBoundOnlyView();
        }
        if (result.yieldIsFullCycle == true) {
          return _buildRangeCards(
            subtitle:
                'Estimasi berbasis bobot panen per tanaman dari studi satu siklus penuh '
                'dikalikan kapasitas tanaman terhitung.',
          );
        }
        if (result.yieldIsFullCycle == false) {
          final harvestDetail = result.yieldHarvestCount != null
              ? ' (mencakup ${result.yieldHarvestCount} kali panen dalam pengamatan studi)'
              : '';
          return _buildRangeCards(
            subtitle:
                'Data sumber merupakan panen parsial$harvestDetail dan bukan total '
                'hasil satu musim budidaya penuh.',
          );
        }
        return _buildRangeCards(
          subtitle:
              'Durasi atau kelengkapan siklus panen pada sumber belum diketahui; '
              'angka di bawah tidak dapat dianggap sebagai hasil satu musim penuh.',
        );

      case SpaceYieldBasis.areaTonPerHa:
        return _buildAreaTonPerHaView();

      case SpaceYieldBasis.unavailable:
        return _buildUnavailableView();
    }
  }

  Widget _buildLowerBoundOnlyView() {
    final lowerBoundGram =
        result.estimatedYieldMinGram ?? result.estimatedYieldRefGram;
    final formattedValue = lowerBoundGram != null
        ? '≥ ${SpaceUiFormatters.formatWeightFromGrams(lowerBoundGram)}'
        : SpaceUiFormatters.defaultPlaceholder;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SpaceColors.potatoGold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Batas Bawah Estimasi Hasil Panen',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formattedValue,
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Sumber penelitian hanya melaporkan batas bawah observasi. '
            'Nilai referensi dan batas maksimum tidak ditampilkan agar tidak '
            'mengarang angka di luar publikasi.',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRangeCards({required String subtitle}) {
    final tiles = <_YieldMetricTile>[
      if (result.estimatedYieldMinGram != null)
        _YieldMetricTile(
          label: 'Minimum',
          value: SpaceUiFormatters.formatWeightFromGrams(
            result.estimatedYieldMinGram,
          ),
          accent: SpaceColors.forestGreen,
        ),
      if (result.estimatedYieldRefGram != null)
        _YieldMetricTile(
          label: 'Referensi',
          value: SpaceUiFormatters.formatWeightFromGrams(
            result.estimatedYieldRefGram,
          ),
          accent: SpaceColors.leafGreen,
          highlight: true,
        ),
      if (result.estimatedYieldMaxGram != null)
        _YieldMetricTile(
          label: 'Maksimum',
          value: SpaceUiFormatters.formatWeightFromGrams(
            result.estimatedYieldMaxGram,
          ),
          accent: SpaceColors.forestGreenLight,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          subtitle,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        if (tiles.isEmpty)
          const Text(
            'Angka estimasi panen belum tersedia untuk kapasitas saat ini.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          )
        else
          Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildAreaTonPerHaView() {
    final tiles = <_YieldMetricTile>[
      if (result.studyYieldMinTonPerHa != null)
        _YieldMetricTile(
          label: 'Minimum (Studi)',
          value:
              '${SpaceUiFormatters.formatDecimal(result.studyYieldMinTonPerHa)} ton/ha',
          accent: SpaceColors.eggplantPurple,
        ),
      if (result.studyYieldRefTonPerHa != null)
        _YieldMetricTile(
          label: 'Referensi (Studi)',
          value:
              '${SpaceUiFormatters.formatDecimal(result.studyYieldRefTonPerHa)} ton/ha',
          accent: SpaceColors.eggplantPurple,
          highlight: true,
        ),
      if (result.studyYieldMaxTonPerHa != null)
        _YieldMetricTile(
          label: 'Maksimum (Studi)',
          value:
              '${SpaceUiFormatters.formatDecimal(result.studyYieldMaxTonPerHa)} ton/ha',
          accent: SpaceColors.eggplantPurple,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sumber hanya melaporkan produktivitas berbasis luas lahan (ton/hektare). '
          'Angka berikut ditampilkan sesuai satuan asli sumber dan tidak dikonversi '
          'atau diekstrapolasi ke luas lahan Anda.',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        if (tiles.isNotEmpty)
          Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        const SizedBox(height: 10),
        const Text(
          'Simulasi hasil panen manual untuk perhitungan keuntungan akan tersedia '
          'pada tab Analisis Ekonomi pada tahap berikutnya.',
          style: TextStyle(
            color: Colors.black54,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildUnavailableView() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Data hasil panen tidak tersedia',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Spesifikasi yang dipilih atau mode input manual belum memiliki data '
            'hasil panen tervalidasi per tanaman. Simulasi panen manual akan '
            'tersedia di tab Analisis Ekonomi pada tahap berikutnya.',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _YieldMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;
  final bool highlight;

  const _YieldMetricTile({
    required this.label,
    required this.value,
    required this.accent,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: highlight
            ? SpaceColors.infoBackground
            : SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ? accent : accent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
