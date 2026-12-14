// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Item shortcut modul untuk bagian Akses Cepat pada Beranda.
class HomeModuleShortcut {
  final Key tileKey;
  final String label;
  final String caption;
  final IconData icon;
  final String? assetPath;
  final Color color;
  final Color? pastelBackground;
  final List<Color>? gradientColors;
  final VoidCallback onTap;
  final int? stepNumber;
  final CultivationStageStatus? status;

  const HomeModuleShortcut({
    required this.tileKey,
    required this.label,
    required this.caption,
    required this.icon,
    this.assetPath,
    required this.color,
    this.pastelBackground,
    this.gradientColors,
    required this.onTap,
    this.stepNumber,
    this.status,
  });
}

/// Seksi Akses Cepat Modul pada Beranda yang mengikuti urutan proses budidaya
/// SOLATERRA (1–7), dilengkapi kartu ringkas "Tahap Berikutnya" serta tautan
/// menuju tab Budidaya. Aman terhadap overflow pada layar sempit 360×640.
class HomeQuickAccessSection extends StatelessWidget {
  final List<HomeModuleShortcut> shortcuts;
  final VoidCallback? onOpenCultivationTab;
  final CultivationStageProgress? nextStage;
  final VoidCallback? onOpenNextStage;
  final int? completedStageCount;
  final int? totalStageCount;

  const HomeQuickAccessSection({
    super.key,
    required this.shortcuts,
    this.onOpenCultivationTab,
    this.nextStage,
    this.onOpenNextStage,
    this.completedStageCount,
    this.totalStageCount,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 330 ? 4 : 3;
        final rows = <List<HomeModuleShortcut>>[];
        for (var i = 0; i < shortcuts.length; i += columns) {
          final end = (i + columns) > shortcuts.length
              ? shortcuts.length
              : i + columns;
          rows.add(shortcuts.sublist(i, end));
        }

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
                        'Akses Cepat Budidaya',
                        style: TextStyle(
                          color: InsightUiTokens.forestGreen,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Pilih modul budidaya pintar SOLATERRA',
                        style: TextStyle(color: Colors.black54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (onOpenCultivationTab != null)
                  TextButton(
                    key: const Key('home_open_cultivation_tab'),
                    onPressed: onOpenCultivationTab,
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
                      'Semua Modul',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            if (nextStage != null && onOpenNextStage != null) ...[
              const SizedBox(height: 10),
              _NextStageQuickBanner(
                stage: nextStage!,
                completedCount: completedStageCount,
                totalCount: totalStageCount,
                onTap: onOpenNextStage!,
              ),
            ],
            const SizedBox(height: 12),
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: 8),
                      Expanded(
                        child: c < rows[r].length
                            ? _ShortcutTile(
                                shortcut: rows[r][c],
                                entranceIndex: r * columns + c,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _NextStageQuickBanner extends StatelessWidget {
  final CultivationStageProgress stage;
  final int? completedCount;
  final int? totalCount;
  final VoidCallback onTap;

  const _NextStageQuickBanner({
    required this.stage,
    required this.completedCount,
    required this.totalCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAttention = stage.needsAttention;
    final accent = isAttention
        ? const Color(0xFFC62828)
        : InsightUiTokens.forestGreen;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('home_next_stage_card'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 46,
                height: 46,
                child: SolaterraShapedLogo(
                  assetPath: SolaterraAssets.forStage(stage.id),
                  width: 46,
                  height: 46,
                  shadowColor: stage.id.color,
                  shadowOpacity: 0.24,
                  shadowBlur: 4,
                  fallbackBuilder: (_) =>
                      Icon(stage.id.icon, color: stage.id.color, size: 22),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isAttention
                                ? 'Perlu Perhatian • Tahap ${stage.id.stepNumber}'
                                : 'Tahap Berikutnya • Tahap ${stage.id.stepNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                        if (completedCount != null && totalCount != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            '($completedCount/$totalCount)',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black45,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${stage.id.moduleName} • ${stage.id.shortTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: InsightUiTokens.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: InsightUiTokens.forestGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Lanjut',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final HomeModuleShortcut shortcut;
  final int entranceIndex;

  const _ShortcutTile({
    required this.shortcut,
    this.entranceIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = shortcut.status?.badgeColor;
    final isDone = shortcut.status == CultivationStageStatus.completed;

    final tileBg =
        shortcut.pastelBackground ?? shortcut.color.withValues(alpha: 0.08);
    final gradient = shortcut.gradientColors ??
        [
          tileBg,
          Color.lerp(tileBg, Colors.white, 0.45)!,
        ];

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(
        milliseconds: (220 + (entranceIndex * 35)).clamp(220, 400),
      ),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 10),
          child: child,
        ),
      ),
      child: SolaterraInteractiveMotion(
        onTap: shortcut.onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: shortcut.status == CultivationStageStatus.needsAttention
                  ? const Color(0xFFC62828).withValues(alpha: 0.35)
                  : shortcut.color.withValues(alpha: 0.22),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: shortcut.color.withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              key: shortcut.tileKey,
              borderRadius: BorderRadius.circular(22),
              onTap: shortcut.onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SizedBox(
                          height: 56,
                          width: 56,
                          child: shortcut.assetPath != null
                              ? SolaterraShapedLogo(
                                  assetPath: shortcut.assetPath!,
                                  width: 56,
                                  height: 56,
                                  shadowColor: shortcut.color,
                                  shadowOpacity: 0.26,
                                  shadowBlur: 4.5,
                                  shadowOffset: const Offset(0, 3),
                                  fallbackBuilder: (_) => Icon(
                                    shortcut.icon,
                                    color: shortcut.color,
                                    size: 26,
                                  ),
                                )
                              : Icon(
                                  shortcut.icon,
                                  color: shortcut.color,
                                  size: 26,
                                ),
                        ),
                        if (shortcut.stepNumber != null)
                          Positioned(
                            top: -5,
                            left: -6,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: isDone
                                    ? const Color(0xFF1B7F46)
                                    : InsightUiTokens.forestGreen,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: isDone
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 11,
                                      color: Colors.white,
                                    )
                                  : Text(
                                      '${shortcut.stepNumber}',
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                        if (statusColor != null &&
                            shortcut.status ==
                                CultivationStageStatus.needsAttention)
                          Positioned(
                            top: -3,
                            right: -4,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      shortcut.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: shortcut.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shortcut.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.black.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
