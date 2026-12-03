// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Grafik batang proporsional hasil panen (kg) dari SOLAHARVEST.
///
/// Dikelompokkan berdasarkan `plantName` (case-insensitive) sambil
/// mempertahankan label asli pengguna tanpa membatasi ke enum tertentu.
class InsightHarvestChartCard extends StatelessWidget {
  final List<HarvestByPlantSummary> harvestByPlant;
  final double totalHarvestKg;

  const InsightHarvestChartCard({
    super.key,
    required this.harvestByPlant,
    required this.totalHarvestKg,
  });

  @override
  Widget build(BuildContext context) {
    final maxKg = harvestByPlant.isEmpty
        ? 0.0
        : harvestByPlant.fold<double>(
            0.0,
            (m, e) => e.totalWeightKg > m ? e.totalWeightKg : m,
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                size: 19,
                color: InsightUiTokens.amberWarning,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Hasil Panen per Tanaman (kg)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ),
              if (harvestByPlant.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: InsightUiTokens.potatoGold.withValues(alpha: 0.30),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Total ${InsightUiTokens.formatKg(totalHarvestKg)} kg',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: InsightUiTokens.amberWarning,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Agregasi otomatis dari seluruh catatan SOLAHARVEST sesuai nama tanaman pengguna.',
            style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35),
          ),
          const SizedBox(height: 12),
          if (harvestByPlant.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: InsightUiTokens.botanicalCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Belum ada data hasil panen di SOLAHARVEST. Catat panen Anda agar distribusi berat panen (kg) tampil di sini.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                  height: 1.4,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < harvestByPlant.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _HarvestBarRow(
                    item: harvestByPlant[i],
                    fraction: maxKg > 0
                        ? (harvestByPlant[i].totalWeightKg / maxKg).clamp(
                            0.04,
                            1.0,
                          )
                        : 0.0,
                    color:
                        InsightUiTokens.harvestBarPalette[i %
                            InsightUiTokens.harvestBarPalette.length],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _HarvestBarRow extends StatelessWidget {
  final HarvestByPlantSummary item;
  final double fraction;
  final Color color;

  const _HarvestBarRow({
    required this.item,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.plantName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${InsightUiTokens.formatKg(item.totalWeightKg)} kg (${item.harvestCount}x)',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: InsightUiTokens.forestGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 9,
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  color: InsightUiTokens.botanicalCream,
                ),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(color: color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
