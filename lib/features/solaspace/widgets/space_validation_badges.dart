// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

/// Konfigurasi visual (warna dan ikon) untuk badge atau banner SOLASPACE.
///
/// Kelas ini hanya mengatur gaya presentasi dan tidak mendefinisikan status
/// domain baru.
class SpaceBadgeStyle {
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;

  const SpaceBadgeStyle({
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
  });
}

/// Pemetaan warna dan ikon berbasis palet tema SOLATERRA ([SpaceColors])
/// untuk enum status yang sudah ada pada model domain SOLASPACE.
class SpaceBadgePalette {
  SpaceBadgePalette._();

  /// Gaya visual untuk [SpaceValidationStatus] (agronomi, kapasitas, hasil panen).
  static SpaceBadgeStyle forValidationStatus(SpaceValidationStatus status) {
    switch (status) {
      case SpaceValidationStatus.tervalidasiLangsung:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.leafGreen.withValues(alpha: 0.22),
          borderColor: SpaceColors.leafGreen,
          icon: Icons.verified_outlined,
        );
      case SpaceValidationStatus.tervalidasiParsial:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.34),
          borderColor: SpaceColors.potatoGold,
          icon: Icons.fact_check_outlined,
        );
      case SpaceValidationStatus.belumTervalidasi:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.eggplantPurple,
          backgroundColor: SpaceColors.eggplantPurple.withValues(alpha: 0.14),
          borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.45),
          icon: Icons.help_outline,
        );
      case SpaceValidationStatus.tidakDirekomendasikan:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.tomatoRed,
          backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.14),
          borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.45),
          icon: Icons.block_outlined,
        );
    }
  }

  /// Gaya visual untuk [SpaceEconomicReliabilityStatus].
  static SpaceBadgeStyle forEconomicReliability(
    SpaceEconomicReliabilityStatus status,
  ) {
    switch (status) {
      case SpaceEconomicReliabilityStatus.terdukungStudiPenuh:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.leafGreen.withValues(alpha: 0.22),
          borderColor: SpaceColors.leafGreen,
          icon: Icons.verified_user_outlined,
        );
      case SpaceEconomicReliabilityStatus.estimasiParsial:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.34),
          borderColor: SpaceColors.potatoGold,
          icon: Icons.warning_amber_rounded,
        );
      case SpaceEconomicReliabilityStatus.simulasiManual:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.eggplantPurple,
          backgroundColor: SpaceColors.eggplantPurple.withValues(alpha: 0.14),
          borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.45),
          icon: Icons.tune_outlined,
        );
      case SpaceEconomicReliabilityStatus.tidakMemadai:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.tomatoRed,
          backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.14),
          borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.45),
          icon: Icons.error_outline,
        );
    }
  }

  /// Gaya visual untuk [SpaceCostCompleteness].
  static SpaceBadgeStyle forCostCompleteness(
    SpaceCostCompleteness completeness,
  ) {
    switch (completeness) {
      case SpaceCostCompleteness.complete:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.leafGreen.withValues(alpha: 0.22),
          borderColor: SpaceColors.leafGreen,
          icon: Icons.task_alt_outlined,
        );
      case SpaceCostCompleteness.partial:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.34),
          borderColor: SpaceColors.potatoGold,
          icon: Icons.pending_actions_outlined,
        );
      case SpaceCostCompleteness.empty:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.tomatoRed,
          backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.14),
          borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.45),
          icon: Icons.remove_circle_outline,
        );
    }
  }

  /// Gaya visual untuk [SpaceProfitOutcomeStatus].
  static SpaceBadgeStyle forProfitOutcome(SpaceProfitOutcomeStatus status) {
    switch (status) {
      case SpaceProfitOutcomeStatus.profit:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.leafGreen.withValues(alpha: 0.22),
          borderColor: SpaceColors.leafGreen,
          icon: Icons.trending_up_rounded,
        );
      case SpaceProfitOutcomeStatus.breakEven:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.34),
          borderColor: SpaceColors.potatoGold,
          icon: Icons.balance_outlined,
        );
      case SpaceProfitOutcomeStatus.loss:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.tomatoRed,
          backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.14),
          borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.45),
          icon: Icons.trending_down_rounded,
        );
      case SpaceProfitOutcomeStatus.incomplete:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.eggplantPurple,
          backgroundColor: SpaceColors.eggplantPurple.withValues(alpha: 0.14),
          borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.45),
          icon: Icons.hourglass_empty_rounded,
        );
    }
  }

  /// Gaya visual untuk [SpaceCostCategoryStatus] pada daftar cek biaya inti.
  static SpaceBadgeStyle forCostCategoryStatus(SpaceCostCategoryStatus status) {
    switch (status) {
      case SpaceCostCategoryStatus.filled:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.leafGreen.withValues(alpha: 0.22),
          borderColor: SpaceColors.leafGreen,
          icon: Icons.check_circle_outline,
        );
      case SpaceCostCategoryStatus.explicitZero:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.forestGreen,
          backgroundColor: SpaceColors.botanicalCream,
          borderColor: SpaceColors.forestGreen.withValues(alpha: 0.45),
          icon: Icons.exposure_zero_rounded,
        );
      case SpaceCostCategoryStatus.missingCore:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.tomatoRed,
          backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.14),
          borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.45),
          icon: Icons.report_problem_outlined,
        );
      case SpaceCostCategoryStatus.notApplicable:
        return SpaceBadgeStyle(
          foregroundColor: SpaceColors.eggplantPurple,
          backgroundColor: SpaceColors.botanicalCream,
          borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.35),
          icon: Icons.do_not_disturb_on_outlined,
        );
    }
  }
}

/// Komponen badge status dasar yang selalu menggabungkan ikon, warna kontras,
/// dan label teks jelas agar warna tidak pernah menjadi satu-satunya pembeda.
class SpaceStatusBadge extends StatelessWidget {
  final String label;
  final String? prefixLabel;
  final SpaceBadgeStyle style;
  final bool compact;

  const SpaceStatusBadge({
    super.key,
    required this.label,
    required this.style,
    this.prefixLabel,
    this.compact = false,
  });

  String get effectiveText =>
      prefixLabel != null && prefixLabel!.trim().isNotEmpty
          ? '${prefixLabel!.trim()} $label'
          : label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: effectiveText,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: style.backgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: style.borderColor, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              style.icon,
              size: compact ? 13 : 15,
              color: style.foregroundColor,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                effectiveText,
                style: TextStyle(
                  color: style.foregroundColor,
                  fontSize: compact ? 10 : 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge reusable untuk [SpaceValidationStatus] (validasi agronomi umum,
/// status kapasitas tanaman, maupun status estimasi hasil panen).
class SpaceValidationStatusBadge extends StatelessWidget {
  final SpaceValidationStatus status;
  final String? prefixLabel;
  final bool compact;

  /// Badge status validasi agronomi umum.
  const SpaceValidationStatusBadge({
    super.key,
    required this.status,
    this.prefixLabel,
    this.compact = false,
  });

  /// Badge status validasi kapasitas tanaman (`SpacePlanResult.capacityStatus`).
  const SpaceValidationStatusBadge.capacity({
    super.key,
    required this.status,
    this.compact = false,
  }) : prefixLabel = 'Kapasitas:';

  /// Badge status validasi estimasi hasil panen (`SpacePlanResult.yieldStatus`).
  const SpaceValidationStatusBadge.yieldEstimate({
    super.key,
    required this.status,
    this.compact = false,
  }) : prefixLabel = 'Hasil Panen:';

  @override
  Widget build(BuildContext context) {
    return SpaceStatusBadge(
      label: status.label,
      prefixLabel: prefixLabel,
      style: SpaceBadgePalette.forValidationStatus(status),
      compact: compact,
    );
  }
}

/// Badge reusable untuk status keandalan ekonomi ([SpaceEconomicReliabilityStatus]).
class SpaceEconomicReliabilityBadge extends StatelessWidget {
  final SpaceEconomicReliabilityStatus status;
  final bool compact;

  const SpaceEconomicReliabilityBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return SpaceStatusBadge(
      label: status.label,
      style: SpaceBadgePalette.forEconomicReliability(status),
      compact: compact,
    );
  }
}

/// Badge reusable untuk kelengkapan biaya produksi ([SpaceCostCompleteness]).
class SpaceCostCompletenessBadge extends StatelessWidget {
  final SpaceCostCompleteness completeness;
  final bool compact;

  const SpaceCostCompletenessBadge({
    super.key,
    required this.completeness,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return SpaceStatusBadge(
      label: completeness.label,
      style: SpaceBadgePalette.forCostCompleteness(completeness),
      compact: compact,
    );
  }
}

/// Badge reusable untuk status hasil ekonomi ([SpaceProfitOutcomeStatus]).
///
/// Mendukung [displayLabel] opsional agar UI dapat menampilkan
/// `SpaceProfitScenarioResult.displayOutcomeLabel` langsung dari domain tanpa
/// menyimpulkan ulang label di lapisan UI.
class SpaceProfitOutcomeBadge extends StatelessWidget {
  final SpaceProfitOutcomeStatus status;
  final String? displayLabel;
  final bool compact;

  const SpaceProfitOutcomeBadge({
    super.key,
    required this.status,
    this.displayLabel,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedLabel =
        displayLabel != null && displayLabel!.trim().isNotEmpty
            ? displayLabel!.trim()
            : status.label;
    return SpaceStatusBadge(
      label: resolvedLabel,
      style: SpaceBadgePalette.forProfitOutcome(status),
      compact: compact,
    );
  }
}

/// Badge reusable untuk status satu pos kebutuhan biaya ([SpaceCostCategoryStatus]).
class SpaceCostCategoryStatusBadge extends StatelessWidget {
  final SpaceCostCategoryStatus status;
  final bool compact;

  const SpaceCostCategoryStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return SpaceStatusBadge(
      label: status.displayName,
      style: SpaceBadgePalette.forCostCategoryStatus(status),
      compact: compact,
    );
  }
}

/// Banner peringatan atau asumsi reusable yang menampilkan daftar pesan
/// langsung dari layanan domain tanpa membuat kesimpulan agronomi maupun
/// ekonomi sendiri.
class SpaceWarningBanner extends StatelessWidget {
  final String title;
  final List<String> messages;
  final SpaceBadgeStyle style;

  const SpaceWarningBanner({
    super.key,
    required this.title,
    required this.messages,
    required this.style,
  });

  /// Banner untuk peringatan agronomi dari `SpacePlanResult.warnings`.
  factory SpaceWarningBanner.agronomic({
    Key? key,
    required List<String> messages,
    String title = 'Peringatan Agronomi',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.forestGreen,
        backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.24),
        borderColor: SpaceColors.potatoGold,
        icon: Icons.warning_amber_rounded,
      ),
    );
  }

  /// Banner untuk asumsi & keterbatasan hasil panen dari domain.
  factory SpaceWarningBanner.yieldAssumptions({
    Key? key,
    required List<String> messages,
    String title = 'Asumsi & Batasan Hasil Panen',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.eggplantPurple,
        backgroundColor: SpaceColors.botanicalCream,
        borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.45),
        icon: Icons.info_outline_rounded,
      ),
    );
  }

  /// Banner untuk asumsi persentase hasil layak jual dari domain.
  factory SpaceWarningBanner.marketableAssumptions({
    Key? key,
    required List<String> messages,
    String title = 'Asumsi Hasil Layak Jual',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.forestGreen,
        backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.24),
        borderColor: SpaceColors.potatoGold,
        icon: Icons.scale_outlined,
      ),
    );
  }

  /// Banner untuk asumsi susut/kerusakan pascapanen dari domain.
  factory SpaceWarningBanner.postHarvestLossAssumptions({
    Key? key,
    required List<String> messages,
    String title = 'Asumsi Susut Pascapanen',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.forestGreen,
        backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.24),
        borderColor: SpaceColors.potatoGold,
        icon: Icons.inventory_2_outlined,
      ),
    );
  }

  /// Banner untuk asumsi alokasi aset investasi (mis. default 100%).
  factory SpaceWarningBanner.assetAllocationAssumptions({
    Key? key,
    required List<String> messages,
    String title = 'Asumsi Alokasi Aset Investasi',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.eggplantPurple,
        backgroundColor: SpaceColors.eggplantPurple.withValues(alpha: 0.10),
        borderColor: SpaceColors.eggplantPurple.withValues(alpha: 0.45),
        icon: Icons.pie_chart_outline_rounded,
      ),
    );
  }

  /// Banner untuk peringatan biaya produksi yang belum lengkap.
  factory SpaceWarningBanner.incompleteCost({
    Key? key,
    required List<String> messages,
    String title = 'Kelengkapan Biaya Produksi',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.forestGreen,
        backgroundColor: SpaceColors.potatoGold.withValues(alpha: 0.28),
        borderColor: SpaceColors.potatoGold,
        icon: Icons.receipt_long_outlined,
      ),
    );
  }

  /// Banner untuk konflik atau pelanggaran alokasi aset bersama.
  factory SpaceWarningBanner.sharedAssetConflict({
    Key? key,
    required List<String> messages,
    String title = 'Konflik Alokasi Aset Bersama',
  }) {
    return SpaceWarningBanner(
      key: key,
      title: title,
      messages: messages,
      style: SpaceBadgeStyle(
        foregroundColor: SpaceColors.tomatoRed,
        backgroundColor: SpaceColors.tomatoRed.withValues(alpha: 0.10),
        borderColor: SpaceColors.tomatoRed.withValues(alpha: 0.50),
        icon: Icons.error_outline_rounded,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanedMessages = messages
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    if (cleanedMessages.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: style.backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: style.borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            style.icon,
            size: 20,
            color: style.foregroundColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: style.foregroundColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < cleanedMessages.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (cleanedMessages.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(right: 6, top: 1),
                          child: Text(
                            '•',
                            style: TextStyle(
                              color: style.foregroundColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          cleanedMessages[i],
                          style: TextStyle(
                            color: style.foregroundColor,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Komponen pembungkus tipis untuk menampilkan pesan `errors` dan `warnings`
/// dari [SpaceSharedAssetValidationResult] apa adanya tanpa menyimpulkan ulang.
class SpaceSharedAssetNoticeBanner extends StatelessWidget {
  final SpaceSharedAssetValidationResult validation;

  const SpaceSharedAssetNoticeBanner({
    super.key,
    required this.validation,
  });

  @override
  Widget build(BuildContext context) {
    final hasErrors = validation.errors.any((e) => e.trim().isNotEmpty);
    final hasWarnings = validation.warnings.any((w) => w.trim().isNotEmpty);
    if (!hasErrors && !hasWarnings) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasErrors)
          SpaceWarningBanner.sharedAssetConflict(
            messages: validation.errors,
          ),
        if (hasErrors && hasWarnings) const SizedBox(height: 10),
        if (hasWarnings)
          SpaceWarningBanner.assetAllocationAssumptions(
            title: 'Peringatan Aset Bersama',
            messages: validation.warnings,
          ),
      ],
    );
  }
}
