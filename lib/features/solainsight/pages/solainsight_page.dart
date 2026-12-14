// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/solainsight/services/dashboard_controller.dart';
import 'package:solaterra/features/solainsight/widgets/insight_activity_section.dart';
import 'package:solaterra/features/solainsight/widgets/insight_growth_chart_card.dart';
import 'package:solaterra/features/solainsight/widgets/insight_harvest_chart_card.dart';
import 'package:solaterra/features/solainsight/widgets/insight_header.dart';
import 'package:solaterra/features/solainsight/widgets/insight_kpi_section.dart';
import 'package:solaterra/features/solainsight/widgets/insight_module_history_cards.dart';
import 'package:solaterra/features/solainsight/widgets/insight_summary_section.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Halaman utama SOLAINSIGHT yang menampilkan ringkasan, grafik, dan riwayat
/// lintas modul secara read-only menggunakan [DashboardController].
class SolainsightPage extends StatefulWidget {
  final DashboardController? controller;
  final bool isActive;

  const SolainsightPage({
    super.key,
    this.controller,
    this.isActive = true,
  });

  @override
  State<SolainsightPage> createState() => _SolainsightPageState();
}

class _SolainsightPageState extends State<SolainsightPage> {
  late final DashboardController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? DashboardController();
    if (_ownsController ||
        (!_controller.hasLoadedOnce && !_controller.isLoading)) {
      _controller.initialize();
    }
  }

  @override
  void didUpdateWidget(covariant SolainsightPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ownsController && widget.isActive && !oldWidget.isActive) {
      _controller.refresh();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solainsight);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.primary,
        elevation: 0,
        title: Row(
          children: [
            SolaterraShapedLogo(
              assetPath: palette.assetPath,
              width: 28,
              height: 28,
              shadowColor: palette.primary,
              shadowOpacity: 0.24,
            ),
            const SizedBox(width: 8),
            Text(
              'SOLAINSIGHT',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
          child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final snapshot = _controller.snapshot;
          final errorMessage = _controller.errorMessage;

          return RefreshIndicator(
            color: InsightUiTokens.forestGreen,
            onRefresh: _controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
              children: [
                InsightHeader(
                  snapshot: snapshot,
                  hasLoadedOnce: _controller.hasLoadedOnce,
                  isLoading: _controller.isLoading,
                  onRefresh: _controller.refresh,
                ),
                if (errorMessage != null && errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: InsightUiTokens.tomatoRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: InsightUiTokens.tomatoRed.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 18,
                          color: InsightUiTokens.tomatoRed,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            errorMessage,
                            style: const TextStyle(
                              fontSize: 12,
                              color: InsightUiTokens.tomatoRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                InsightKpiSection(snapshot: snapshot),
                const SizedBox(height: 16),
                InsightSummarySection(snapshot: snapshot),
                const SizedBox(height: 16),
                InsightGrowthChartCard(
                  plants: snapshot.growHarvest.monitoredPlants,
                ),
                const SizedBox(height: 16),
                InsightHarvestChartCard(
                  harvestByPlant: snapshot.harvestByPlant,
                  totalHarvestKg: snapshot.totalHarvestKg,
                ),
                const SizedBox(height: 16),
                InsightSeedHistoryCard(records: snapshot.seedAnalyses),
                const SizedBox(height: 16),
                InsightSoilHistoryCard(records: snapshot.soilAnalyses),
                const SizedBox(height: 16),
                InsightCareHistoryCard(records: snapshot.careRecords),
                const SizedBox(height: 16),
                InsightSpaceSummaryCard(
                  manualPlans: snapshot.manualSpacePlans,
                  aiGardenPlans: snapshot.aiGardenPlans,
                ),
                const SizedBox(height: 16),
                InsightActivitySection(activities: snapshot.activityLog),
              ],
            ),
          );
        },
      ),
      ),
      ),
    );
  }
}
