// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_flow_evaluator.dart';
import 'package:solaterra/features/cultivation_flow/widgets/crop_photo_widget.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Halaman utama tab **Budidaya** yang menyusun seluruh 7 modul SOLATERRA
/// menjadi satu alur terintegrasi dari persiapan lahan hingga panen.
///
/// Tidak ada modul yang dikunci: pengguna tetap dapat membuka tahap mana saja
/// secara manual kapan pun dibutuhkan.
class CultivationFlowPage extends StatefulWidget {
  final Widget Function(CultivationStageId stage) pageBuilder;
  final VoidCallback? onOpenInsightTab;
  final VoidCallback? onOpenSolaly;
  final DashboardSnapshot? initialSnapshot;
  final CultivationContextService contextService;
  final SolainsightAggregatorService? aggregatorService;

  const CultivationFlowPage({
    super.key,
    required this.pageBuilder,
    this.onOpenInsightTab,
    this.onOpenSolaly,
    this.initialSnapshot,
    this.contextService = const CultivationContextService(),
    this.aggregatorService,
  });

  @override
  State<CultivationFlowPage> createState() => _CultivationFlowPageState();
}

class _CultivationFlowPageState extends State<CultivationFlowPage> {
  static const Color _forestGreen = Color(0xFF1B4D2E);
  static const Color _cream = Color(0xFFFFFFFF);

  final CultivationFlowEvaluator _evaluator = const CultivationFlowEvaluator();

  late DashboardSnapshot _snapshot;
  CultivationContext _context = const CultivationContext();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.initialSnapshot ?? DashboardSnapshot.empty();
    _loadFlowData();
  }

  Future<void> _loadFlowData() async {
    try {
      final aggregator =
          widget.aggregatorService ?? SolainsightAggregatorService();
      final results = await Future.wait<dynamic>([
        aggregator.loadSnapshot(),
        widget.contextService.loadContext(),
      ]);
      if (!mounted) return;
      final loadedSnapshot = results[0] as DashboardSnapshot;
      var loadedContext = results[1] as CultivationContext;

      // Jika konteks belum punya rencana aktif namun SOLASPACE punya rencana manual aktif,
      // gunakan rencana terbaru secara read-only sebagai konteks awal.
      if (!loadedContext.hasActivePlan &&
          loadedSnapshot.manualSpacePlans.isNotEmpty) {
        final activePlans = loadedSnapshot.manualSpacePlans
            .where((p) => p.isActivePlan)
            .toList();
        if (activePlans.isNotEmpty) {
          final latest = activePlans.first;
          loadedContext = loadedContext.copyWith(
            activeCropId: loadedContext.updatedAt == null
                ? latest.cropId
                : loadedContext.activeCropId,
            activePlanId: latest.id,
            activePlanTitle: latest.title,
          );
        }
      }

      setState(() {
        _snapshot = loadedSnapshot;
        _context = loadedContext;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _openStage(CultivationStageId stage) async {
    await Navigator.push(
      context,
      buildSolaterraPageRoute(widget.pageBuilder(stage)),
    );
    if (!mounted) return;
    await _loadFlowData();
  }

  Future<void> _pickActiveCrop() async {
    final chosen = await showModalBottomSheet<SpaceCropId>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Komoditas Aktif',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilihan ini otomatis digunakan sebagai komoditas awal pada modul budidaya lain.',
                  style: TextStyle(fontSize: 12.5, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: SolaterraCropCatalog.all.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final profile = SolaterraCropCatalog.all[index];
                      final isSelected =
                          profile.cropId == _context.activeCropId;
                      return Material(
                        color: isSelected
                            ? _forestGreen.withValues(alpha: 0.08)
                            : _cream,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: CropPhotoWidget(
                            profile: profile,
                            width: 44,
                            height: 44,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          title: Text(
                            profile.displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _forestGreen,
                            ),
                          ),
                          subtitle: Text(
                            profile.scientificName,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: _forestGreen,
                                )
                              : const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.black38,
                                ),
                          onTap: () => Navigator.pop(ctx, profile.cropId),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null) {
      final updated = await widget.contextService.setActiveCrop(chosen);
      if (!mounted) return;
      setState(() => _context = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = _evaluator.evaluate(snapshot: _snapshot, context: _context);
    final visibleStages = flow.stages
        .where((s) => s.id != CultivationStageId.solaharvest)
        .toList(growable: false);
    final effectiveNextStage =
        flow.nextRecommendedStage.id == CultivationStageId.solaharvest
            ? visibleStages.firstWhere(
                (s) => s.id == CultivationStageId.solagrow,
                orElse: () => visibleStages.first,
              )
            : flow.nextRecommendedStage;
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solainsight);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.primary,
        elevation: 0,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pusat Budidaya',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: palette.primary,
              ),
            ),
            const Text(
              'Alur budidaya dari persiapan lahan hingga perawatan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('cultivation_change_crop_button'),
            tooltip: 'Pilih komoditas budidaya',
            onPressed: _pickActiveCrop,
            icon: Icon(Icons.tune_rounded, color: palette.primary),
          ),
          IconButton(
            tooltip: 'Muat ulang progres',
            onPressed: _loadFlowData,
            icon: Icon(Icons.refresh_rounded, color: palette.secondary),
          ),
        ],
      ),
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
          child: RefreshIndicator(
            color: _forestGreen,
            onRefresh: _loadFlowData,
            child: ListView(
              key: const Key('cultivation_flow_list'),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 112),
              children: [
                _buildPlantCollectionStrip(flow),
                const SizedBox(height: 16),
                _buildNextStepBanner(effectiveNextStage),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Alur Budidaya SOLATERRA',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                        ),
                      ),
                    ),
                    Text(
                      'Akses bebas kapan saja',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.black.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_isLoading && _snapshot.isCompletelyEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(color: palette.primary),
                    ),
                  ),
                for (var i = 0; i < visibleStages.length; i++)
                  _buildStageCard(
                    stage: visibleStages[i],
                    isNext: visibleStages[i].id == effectiveNextStage.id,
                    isLast: i == visibleStages.length - 1,
                  ),
                const SizedBox(height: 12),
                _buildCompanionRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  SolaterraModulePalette _paletteForStage(CultivationStageId id) {
    switch (id) {
      case CultivationStageId.solaspace:
        return SolaterraModulePalette.of(SolaterraModuleId.solaspace);
      case CultivationStageId.solasoil:
        return SolaterraModulePalette.of(SolaterraModuleId.solasoil);
      case CultivationStageId.solaseed:
        return SolaterraModulePalette.of(SolaterraModuleId.solaseed);
      case CultivationStageId.solagrow:
        return SolaterraModulePalette.of(SolaterraModuleId.solagrow);
      case CultivationStageId.solaclimate:
        return SolaterraModulePalette.of(SolaterraModuleId.solaclimate);
      case CultivationStageId.solacare:
        return SolaterraModulePalette.of(SolaterraModuleId.solacare);
      case CultivationStageId.solaharvest:
        return SolaterraModulePalette.of(SolaterraModuleId.solafarm);
    }
  }

  Widget _buildPlantCollectionStrip(CultivationFlowSummary flow) {
    final activeProfile = SolaterraCropCatalog.byId(_context.activeCropId);
    final progressRatio = flow.totalStages == 0
        ? 0.0
        : (flow.completedCount / flow.totalStages).clamp(0.0, 1.0);
    const accent = Color(0xFF7C3AED);
    const secondary = Color(0xFFEA580C);

    return SolaterraGlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      accentColor: accent,
      gradientColors: [
        Colors.white.withValues(alpha: 0.66),
        const Color(0xFFF3E8FF).withValues(alpha: 0.48),
      ],
      child: Row(
        children: [
          CropPhotoWidget(
            profile: activeProfile,
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(14),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Komoditas Aktif • ${flow.completedCount}/${flow.totalStages} Tahap',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  activeProfile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progressRatio,
                    minHeight: 5,
                    backgroundColor: accent.withValues(alpha: 0.14),
                    valueColor: const AlwaysStoppedAnimation<Color>(secondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: _pickActiveCrop,
            icon: const Icon(Icons.swap_horiz_rounded, size: 16),
            label: const Text(
              'Ganti',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.6),
              side: BorderSide(color: accent.withValues(alpha: 0.28)),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextStepBanner(CultivationStageProgress nextStage) {
    final stagePalette = _paletteForStage(nextStage.id);
    final accentColor = nextStage.needsAttention
        ? const Color(0xFFE11D48)
        : stagePalette.primary;

    return SolaterraGlassCard(
      key: const Key('cultivation_next_step_card'),
      padding: const EdgeInsets.all(14),
      radius: 20,
      accentColor: accentColor,
      gradientColors: [
        stagePalette.cardGradient.first.withValues(alpha: 0.72),
        Colors.white.withValues(alpha: 0.56),
      ],
      child: Row(
        children: [
          SizedBox(
            width: 50,
            height: 50,
            child: SolaterraShapedLogo(
              assetPath: SolaterraAssets.forStage(nextStage.id),
              width: 50,
              height: 50,
              shadowColor: stagePalette.primary,
              shadowOpacity: 0.26,
              shadowBlur: 4,
              fallbackBuilder: (_) =>
                  Icon(nextStage.id.icon, color: stagePalette.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nextStage.needsAttention
                      ? 'PRIORITAS PERHATIAN • TAHAP ${nextStage.id.stepNumber}'
                      : 'TAHAP BERIKUTNYA • TAHAP ${nextStage.id.stepNumber}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${nextStage.id.moduleName} — ${nextStage.id.shortTitle}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  nextStage.attentionReason ?? nextStage.statusDetail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: stagePalette.buttonGradient),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: stagePalette.primary.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              key: const Key('cultivation_continue_next_button'),
              onPressed: () => _openStage(nextStage.id),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Lanjut',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStageCard({
    required CultivationStageProgress stage,
    required bool isNext,
    required bool isLast,
  }) {
    final badgeColor = stage.status.badgeColor;
    final stagePalette = _paletteForStage(stage.id);

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: SolaterraGlassCard(
        key: Key('cultivation_stage_${stage.id.name}'),
        padding: const EdgeInsets.all(14),
        radius: 20,
        accentColor: stagePalette.primary,
        gradientColors: [
          Colors.white.withValues(alpha: isNext ? 0.72 : 0.58),
          stagePalette.cardGradient.first.withValues(alpha: isNext ? 0.58 : 0.42),
        ],
        onTap: () => _openStage(stage.id),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: SolaterraShapedLogo(
                    assetPath: SolaterraAssets.forStage(stage.id),
                    width: 46,
                    height: 46,
                    shadowColor: stagePalette.primary,
                    shadowOpacity: 0.26,
                    shadowBlur: 4,
                    fallbackBuilder: (_) => Icon(
                      stage.id.icon,
                      color: stagePalette.primary,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: stage.isCompleted
                        ? stagePalette.primary
                        : stagePalette.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: stage.isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: Colors.white,
                        )
                      : Text(
                          'Tahap ${stage.id.stepNumber}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 9.5,
                            color: stagePalette.primary,
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stage.id.moduleName,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: stagePalette.primary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          stage.status.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stage.id.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    stage.statusDetail,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: stage.needsAttention
                          ? const Color(0xFFE11D48)
                          : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: stagePalette.primary.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanionRow() {
    final insightPalette =
        SolaterraModulePalette.of(SolaterraModuleId.solainsight);
    final solalyPalette = SolaterraModulePalette.of(SolaterraModuleId.solaly);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: widget.onOpenInsightTab,
            icon: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                SolaterraAssets.featureSolainsight,
                width: 22,
                height: 22,
                fit: BoxFit.contain,
              ),
            ),
            label: const Text('SOLAINSIGHT'),
            style: OutlinedButton.styleFrom(
              foregroundColor: insightPalette.primary,
              backgroundColor: Colors.white.withValues(alpha: 0.68),
              side: BorderSide(
                color: insightPalette.primary.withValues(alpha: 0.35),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: solalyPalette.buttonGradient),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: solalyPalette.primary.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: widget.onOpenSolaly,
              icon: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  SolaterraAssets.featureSolaly,
                  width: 22,
                  height: 22,
                  fit: BoxFit.contain,
                ),
              ),
              label: const Text('Tanya SOLALY'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
