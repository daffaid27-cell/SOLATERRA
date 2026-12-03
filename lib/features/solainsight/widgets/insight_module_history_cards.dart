// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';

/// Kartu Riwayat Analisis SOLASOIL (maksimal 5 terbaru).
///
/// Menampilkan nama tanaman, tanggal, pH jika tersedia, dan status kesesuaian.
/// Bila `suitabilityScore == null`, menampilkan `Belum Dapat Dinilai` tanpa
/// angka `/100` palsu.
class InsightSoilHistoryCard extends StatelessWidget {
  final List<SoilAnalysisRecord> records;

  const InsightSoilHistoryCard({super.key, required this.records});

  @override
  Widget build(BuildContext context) {
    final visible = records.take(5).toList(growable: false);

    return _ModuleCardShell(
      icon: Icons.terrain_rounded,
      iconColor: InsightUiTokens.eggplantPurple,
      title: 'Riwayat SOLASOIL (${records.length})',
      child: visible.isEmpty
          ? const _ModuleEmptyText(
              'Belum ada riwayat analisis tanah di SOLASOIL.',
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _SoilHistoryRow(record: visible[i]),
                ],
              ],
            ),
    );
  }
}

class _SoilHistoryRow extends StatelessWidget {
  final SoilAnalysisRecord record;

  const _SoilHistoryRow({required this.record});

  @override
  Widget build(BuildContext context) {
    final statusColor = InsightUiTokens.soilLevelColor(record.suitabilityLevel);
    final phText = record.input.soilPh != null
        ? 'pH ${record.input.soilPh!.toStringAsFixed(1)}'
        : 'pH belum diisi';

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.cropId.displayName,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${InsightUiTokens.formatDateSlash(record.analyzedAt)} • $phText',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                DashboardSnapshot.formatSoilStatus(record),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu Riwayat Pemeriksaan SOLACARE (maksimal 5 terbaru).
///
/// Menampilkan jenis tanaman, nama kondisi bila tersedia, confidence level
/// kualitatif, dan status analisis tanpa pernah mengubahnya menjadi persentase.
class InsightCareHistoryCard extends StatelessWidget {
  final List<CareRecord> records;

  const InsightCareHistoryCard({super.key, required this.records});

  @override
  Widget build(BuildContext context) {
    final visible = records.take(5).toList(growable: false);

    return _ModuleCardShell(
      icon: Icons.health_and_safety_outlined,
      iconColor: InsightUiTokens.tomatoRed,
      title: 'Riwayat SOLACARE (${records.length})',
      child: visible.isEmpty
          ? const _ModuleEmptyText(
              'Belum ada riwayat pemeriksaan kesehatan tanaman di SOLACARE.',
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _CareHistoryRow(record: visible[i]),
                ],
              ],
            ),
    );
  }
}

class _CareHistoryRow extends StatelessWidget {
  final CareRecord record;

  const _CareHistoryRow({required this.record});

  @override
  Widget build(BuildContext context) {
    final detected = record.analysisResult?.detectedPlantType?.trim();
    final plantLabel = (detected != null && detected.isNotEmpty)
        ? detected
        : record.plantType;
    final conditionName = record.analysisResult?.conditionName;
    final confidenceLabel = record.analysisResult != null
        ? DashboardSnapshot.formatCareStatus(record)
        : null;

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  plantLabel,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: InsightUiTokens.tomatoRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    confidenceLabel ?? record.analysisStatus,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: InsightUiTokens.tomatoRed,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          if (conditionName != null && conditionName.isNotEmpty)
            Text(
              'Kondisi: $conditionName',
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.black87,
                height: 1.3,
              ),
            ),
          const SizedBox(height: 2),
          Text(
            'Status: ${record.analysisStatus} • ${InsightUiTokens.formatDateSlash(record.createdAt)}',
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

/// Kartu Ringkasan SOLASPACE yang memisahkan secara tegas:
/// - Rencana lahan manual aktif
/// - Rencana lahan manual diarsipkan/selesai
/// - Rencana AI Garden
class InsightSpaceSummaryCard extends StatelessWidget {
  final List<SpacePlanRecord> manualPlans;
  final List<GardenPlanRecord> aiGardenPlans;

  const InsightSpaceSummaryCard({
    super.key,
    required this.manualPlans,
    required this.aiGardenPlans,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = manualPlans.where((p) => p.isActivePlan).length;
    final archivedCount = manualPlans.where((p) => !p.isActivePlan).length;
    final aiCount = DashboardSnapshot.countSuccessfulGardenPlans(aiGardenPlans);
    final aiFailureSummary = DashboardSnapshot.gardenFailureSummary(
      aiGardenPlans,
    );
    final isEmpty = manualPlans.isEmpty && aiGardenPlans.isEmpty;

    return _ModuleCardShell(
      icon: Icons.calculate_outlined,
      iconColor: InsightUiTokens.forestGreen,
      title: 'Ringkasan SOLASPACE',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SpaceCountBox(
                    key: const Key('space_summary_manual_active'),
                    label: 'Manual Aktif',
                    count: activeCount,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SpaceCountBox(
                    key: const Key('space_summary_manual_archived'),
                    label: 'Manual Diarsipkan',
                    count: archivedCount,
                    color: InsightUiTokens.amberWarning,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SpaceCountBox(
                    key: const Key('space_summary_ai_garden'),
                    label: 'AI Garden',
                    count: aiCount,
                    color: InsightUiTokens.slateBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (isEmpty)
            const _ModuleEmptyText(
              'Belum ada rencana lahan manual maupun AI Garden di SOLASPACE.',
            )
          else ...[
            if (manualPlans.isNotEmpty)
              Text(
                'Manual terbaru: ${manualPlans.first.title} (${manualPlans.first.cropId.displayName} • ${manualPlans.first.lifecycleStatus.displayName})',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.black87,
                  height: 1.35,
                ),
              ),
            if (aiGardenPlans.isNotEmpty) ...[
              if (manualPlans.isNotEmpty) const SizedBox(height: 4),
              if (aiFailureSummary != null)
                Text(
                  'AI Garden: $aiFailureSummary',
                  key: const Key('space_summary_ai_garden_failed'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
              Text(
                'AI Garden terbaru: ${aiGardenPlans.first.title} (${aiGardenPlans.first.analysisStatus})',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.black87,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SpaceCountBox extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SpaceCountBox({
    super.key,
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu Riwayat Evaluasi Visual SOLASEED (maksimal 5 terbaru).
class InsightSeedHistoryCard extends StatelessWidget {
  final List<SeedAnalysisRecord> records;

  const InsightSeedHistoryCard({super.key, required this.records});

  @override
  Widget build(BuildContext context) {
    final visible = records.take(5).toList(growable: false);

    return _ModuleCardShell(
      icon: Icons.grass_rounded,
      iconColor: InsightUiTokens.leafGreen,
      title: 'Riwayat SOLASEED (${records.length})',
      child: visible.isEmpty
          ? const _ModuleEmptyText(
              'Belum ada riwayat evaluasi benih atau bibit di SOLASEED.',
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: InsightUiTokens.botanicalCream.withValues(
                        alpha: 0.72,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${visible[i].plantType} • ${visible[i].sampleType.displayName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: InsightUiTokens.forestGreen,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                InsightUiTokens.formatDateSlash(
                                  visible[i].createdAt,
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: InsightUiTokens.leafGreen.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            DashboardSnapshot.formatSeedStatus(visible[i]),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: InsightUiTokens.forestGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _ModuleCardShell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget child;

  const _ModuleCardShell({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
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
              Icon(icon, size: 19, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ModuleEmptyText extends StatelessWidget {
  final String text;

  const _ModuleEmptyText(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.black54,
          height: 1.4,
        ),
      ),
    );
  }
}
