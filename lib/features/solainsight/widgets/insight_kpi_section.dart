// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Bagian KPI Ringkasan SOLAINSIGHT dengan pemisahan tegas antara:
/// 1) Tanaman Dipantau (SOLAGROW)
/// 2) Total Hasil Panen (SOLAHARVEST)
/// 3) Rencana Lahan Aktif (SOLASPACE Manual)
/// 4) Pemeriksaan Tanah (SOLASOIL)
/// 5) Pemeriksaan Tanaman (SOLACARE)
class InsightKpiSection extends StatelessWidget {
  final DashboardSnapshot snapshot;

  const InsightKpiSection({super.key, required this.snapshot});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ringkasan KPI',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: InsightUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KpiTile(
                  key: const Key('kpi_monitored_plants'),
                  icon: Icons.eco_outlined,
                  accent: InsightUiTokens.leafGreen,
                  title: 'Tanaman Dipantau',
                  value: '${snapshot.monitoredPlantCount}',
                  subtitle: snapshot.growthRecordCount > 0
                      ? '${snapshot.growthRecordCount} catatan tumbuh • SOLAGROW'
                      : 'SOLAGROW',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  key: const Key('kpi_total_harvest'),
                  icon: Icons.agriculture_outlined,
                  accent: InsightUiTokens.amberWarning,
                  title: 'Total Hasil Panen',
                  value: '${InsightUiTokens.formatKg(snapshot.totalHarvestKg)} kg',
                  subtitle: snapshot.harvestRecordCount > 0
                      ? '${snapshot.harvestRecordCount} catatan • SOLAHARVEST'
                      : 'SOLAHARVEST',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KpiTile(
                  key: const Key('kpi_active_land_plans'),
                  icon: Icons.calculate_outlined,
                  accent: InsightUiTokens.forestGreen,
                  title: 'Rencana Lahan Aktif',
                  value: '${snapshot.activeManualSpacePlanCount}',
                  subtitle: 'SOLASPACE Manual',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  key: const Key('kpi_soil_checks'),
                  icon: Icons.terrain_rounded,
                  accent: InsightUiTokens.eggplantPurple,
                  title: 'Pemeriksaan Tanah',
                  value: '${snapshot.soilAnalyses.length}',
                  subtitle: 'Analisis SOLASOIL',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _WideKpiTile(
          key: const Key('kpi_care_checks'),
          icon: Icons.health_and_safety_outlined,
          accent: InsightUiTokens.tomatoRed,
          title: 'Pemeriksaan Tanaman',
          value: '${snapshot.careRecords.length}',
          subtitle: 'Total catatan pemeriksaan kesehatan SOLACARE',
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String subtitle;

  const _KpiTile({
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
              color: accent.withValues(alpha: 0.12),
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
              fontSize: 10,
              color: Colors.black54,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _WideKpiTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String subtitle;

  const _WideKpiTile({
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
              borderRadius: BorderRadius.circular(11),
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
                    fontWeight: FontWeight.w700,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
