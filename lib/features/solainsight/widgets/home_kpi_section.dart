// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Bagian KPI Budidaya pada Beranda menggunakan [DashboardSnapshot] yang sama
/// dengan SOLAINSIGHT.
///
/// Memisahkan secara tegas:
/// - Tanaman Dipantau (+ jumlah catatan pertumbuhan) dari SOLAGROW
/// - Total Hasil Panen (+ jumlah catatan panen) dari SOLAHARVEST
/// - Rencana Lahan Aktif dari SOLASPACE Manual
class HomeKpiSection extends StatelessWidget {
  final DashboardSnapshot snapshot;
  final VoidCallback? onOpenInsightTab;

  const HomeKpiSection({
    super.key,
    required this.snapshot,
    this.onOpenInsightTab,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Budidaya',
                    style: TextStyle(
                      color: InsightUiTokens.forestGreen,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Data aktual dari catatan budidayamu',
                    style: TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (onOpenInsightTab != null)
              TextButton(
                key: const Key('home_open_insight_button'),
                onPressed: onOpenInsightTab,
                style: TextButton.styleFrom(
                  foregroundColor: InsightUiTokens.forestGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat Insight',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _HomeKpiCard(
                  key: const Key('home_kpi_monitored_plants'),
                  icon: Icons.grass_rounded,
                  accent: InsightUiTokens.leafGreen,
                  title: 'Tanaman Dipantau',
                  value: '${snapshot.monitoredPlantCount}',
                  subtitle:
                      '${snapshot.growthRecordCount} catatan pertumbuhan',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HomeKpiCard(
                  key: const Key('home_kpi_total_harvest'),
                  icon: Icons.inventory_2_outlined,
                  accent: InsightUiTokens.amberWarning,
                  title: 'Total Hasil Panen',
                  value: '${InsightUiTokens.formatKg(snapshot.totalHarvestKg)} kg',
                  subtitle: '${snapshot.harvestRecordCount} catatan panen',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _HomeWideKpiCard(
          key: const Key('home_kpi_active_land_plans'),
          icon: Icons.calculate_outlined,
          accent: InsightUiTokens.forestGreen,
          title: 'Rencana Lahan Aktif',
          value: '${snapshot.activeManualSpacePlanCount}',
          subtitle: _landPlanSubtitle(snapshot),
        ),
      ],
    );
  }

  static String _landPlanSubtitle(DashboardSnapshot snapshot) {
    final ok = snapshot.aiGardenPlanCount;
    final failed = snapshot.failedAiGardenPlanCount;
    if (failed > 0) {
      return 'SOLASPACE Manual • AI Garden: $ok berhasil • $failed gagal analisis';
    }
    if (ok > 0) {
      return 'SOLASPACE Manual • $ok rencana AI Garden terpisah';
    }
    return 'SOLASPACE Manual (terpisah dari jumlah tanaman)';
  }
}

class _HomeKpiCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String subtitle;

  const _HomeKpiCard({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: InsightUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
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

class _HomeWideKpiCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String subtitle;

  const _HomeWideKpiCard({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.10),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.black54,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: InsightUiTokens.forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}
