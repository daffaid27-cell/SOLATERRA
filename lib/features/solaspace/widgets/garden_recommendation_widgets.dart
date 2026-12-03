// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

/// Badge status siklus hidup analisis AI Smart Garden Planner.
class GardenStatusBadge extends StatelessWidget {
  final String status;

  const GardenStatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (status) {
      GardenAnalysisStatus.completed => (
          SpaceColors.leafGreen.withValues(alpha: 0.16),
          SpaceColors.forestGreen,
          Icons.check_circle_outline,
        ),
      GardenAnalysisStatus.analyzing => (
          SpaceColors.potatoGold.withValues(alpha: 0.28),
          SpaceColors.forestGreen,
          Icons.hourglass_top_rounded,
        ),
      GardenAnalysisStatus.photoInsufficient => (
          Colors.amber.withValues(alpha: 0.22),
          const Color(0xFF7A4F01),
          Icons.warning_amber_rounded,
        ),
      _ => (
          SpaceColors.tomatoRed.withValues(alpha: 0.14),
          SpaceColors.tomatoRed,
          Icons.error_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              color: fg,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner disclaimer dimensi wajib yang selalu tampil pada hasil analisis AI.
class GardenDimensionDisclaimerBanner extends StatelessWidget {
  final String text;

  const GardenDimensionDisclaimerBanner({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('garden_result_dimension_disclaimer'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6DE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD9A621).withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.straighten_rounded,
            color: Color(0xFF8A5A00),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Batasan Pengukuran Dimensi',
                  style: TextStyle(
                    color: Color(0xFF7A4F01),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: const TextStyle(
                    color: Color(0xFF5D3E02),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Deretan pill ringkasan utilitas utama dari hasil rekomendasi AI.
class GardenUtilitySummaryChips extends StatelessWidget {
  final GardenAnalysisResult result;

  const GardenUtilitySummaryChips({
    super.key,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _UtilityChip(
          icon: Icons.wb_incandescent_outlined,
          label: result.growLightNeeds.isRequired
              ? 'Grow Light: Direkomendasikan'
              : 'Grow Light: Tidak Wajib',
          active: result.growLightNeeds.isRequired,
        ),
        _UtilityChip(
          icon: Icons.bolt_outlined,
          label: result.electricalNeeds.isElectricityRequired
              ? 'Listrik: Diperlukan'
              : 'Listrik: Tidak Wajib',
          active: result.electricalNeeds.isElectricityRequired,
        ),
        _UtilityChip(
          icon: Icons.water_drop_outlined,
          label: result.waterAndPumpNeeds.isPumpRequired
              ? 'Air: Perlu Pompa'
              : 'Air: ${result.waterAndPumpNeeds.irrigationType}',
          active: result.waterAndPumpNeeds.isPumpRequired,
        ),
        _UtilityChip(
          icon: Icons.school_outlined,
          label:
              'Tingkat: ${_capitalize(result.recommendedSystem.difficultyLevel)}',
          active: false,
        ),
      ],
    );
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}

class _UtilityChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;

  const _UtilityChip({
    required this.icon,
    required this.label,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final accent = active ? SpaceColors.eggplantPurple : SpaceColors.forestGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Diagram skematik konseptual sederhana berbasis data respons AI.
///
/// Tidak mengklaim skala atau gambar teknik presisi; memvisualisasikan relasi
/// pencahayaan, sistem utama, tanaman, serta utilitas air & listrik.
class GardenSchematicDiagramCard extends StatelessWidget {
  final GardenPlannerInput input;
  final GardenAnalysisResult result;
  final GardenDimensionEstimation? dimensionEstimation;

  const GardenSchematicDiagramCard({
    super.key,
    required this.input,
    required this.result,
    this.dimensionEstimation,
  });

  @override
  Widget build(BuildContext context) {
    final dimEst = dimensionEstimation ?? result.dimensionEstimation;
    final String dimLabel;
    if (dimEst != null &&
        (dimEst.lengthRange.isUserConfirmed || dimEst.lengthRange.hasRange)) {
      final hPart = dimEst.heightRange != null &&
              (dimEst.heightRange!.isUserConfirmed ||
                  dimEst.heightRange!.hasRange)
          ? ' • Tinggi ${dimEst.heightRange!.formatDisplay()}'
          : '';
      dimLabel =
          'P: ${dimEst.lengthRange.formatDisplay()} × L: ${dimEst.widthRange.formatDisplay()}$hPart';
    } else if (input.hasManualLengthAndWidth) {
      dimLabel = input.estimatedHeightM != null
          ? 'Perkiraan ${_fmt(input.estimatedLengthM!)} × ${_fmt(input.estimatedWidthM!)} × ${_fmt(input.estimatedHeightM!)} m'
          : 'Perkiraan ${_fmt(input.estimatedLengthM!)} × ${_fmt(input.estimatedWidthM!)} m';
    } else {
      dimLabel = 'Dimensi perkiraan dari foto (perlu ukur ulang dengan meteran)';
    }

    final topPlants = result.suitablePlants
        .take(3)
        .map((p) => p.name)
        .join(' • ');

    final locationDisplay =
        result.detectedLocationType !=
                DetectedGardenLocationType.belumDapatDipastikan
            ? result.detectedLocationType.displayName
            : (input.locationType?.displayName ??
                result.detectedLocationType.displayName);
    final lightDisplay = input.lightCondition != null
        ? 'Zona Cahaya: Alami (${input.lightCondition!.displayName})'
        : 'Zona Cahaya: Alami (berdasarkan analisis foto)';

    return GardenSectionCard(
      key: const Key('garden_result_schematic_card'),
      title: 'Diagram Skematik Susunan Kebun',
      icon: Icons.schema_outlined,
      subtitle: 'Visualisasi konseptual dari rekomendasi AI (bukan gambar teknik presisi).',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SpaceColors.botanicalCream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: SpaceColors.forestGreen.withValues(alpha: 0.22),
          ),
        ),
        child: Column(
          children: [
            // Zona Atas: Sumber Cahaya
            _SchematicBand(
              icon: result.growLightNeeds.isRequired
                  ? Icons.wb_incandescent
                  : Icons.wb_sunny_outlined,
              accent: const Color(0xFFB37B00),
              title: result.growLightNeeds.isRequired
                  ? 'Zona Cahaya: Alami + Grow Light'
                  : lightDisplay,
              detail: result.growLightNeeds.placementNote.isNotEmpty
                  ? result.growLightNeeds.placementNote
                  : result.growLightNeeds.summary,
            ),
            const _SchematicConnector(),
            // Zona Tengah: Sistem Kebun + Tanaman
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SpaceColors.forestGreen,
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.grid_view_rounded,
                        color: SpaceColors.forestGreen,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          result.recommendedSystem.name,
                          style: const TextStyle(
                            color: SpaceColors.forestGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$locationDisplay • $dimLabel',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (topPlants.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: SpaceColors.infoBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.eco_outlined,
                            size: 15,
                            color: SpaceColors.forestGreen,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Tanaman: $topPlants',
                              style: const TextStyle(
                                color: SpaceColors.forestGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const _SchematicConnector(),
            // Zona Bawah: Utilitas Air & Listrik Terpisah
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _SchematicBand(
                    icon: Icons.water_drop_outlined,
                    accent: const Color(0xFF1E6F9F),
                    title: result.waterAndPumpNeeds.isPumpRequired
                        ? 'Air + Pompa'
                        : 'Air Manual / Gravitasi',
                    detail: result.waterAndPumpNeeds.irrigationType,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SchematicBand(
                    icon: Icons.bolt_outlined,
                    accent: result.electricalNeeds.isElectricityRequired
                        ? SpaceColors.tomatoRed
                        : SpaceColors.forestGreen,
                    title: result.electricalNeeds.isElectricityRequired
                        ? 'Listrik + RCD/ELCB'
                        : 'Tanpa Listrik',
                    detail: result.electricalNeeds.isElectricityRequired
                        ? 'Jauhkan dari area basah'
                        : 'Risiko listrik minimal',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Catatan: Skema hanya menggambarkan hubungan komponen utama dan '
              'bukan gambar ukur atau gambar teknik presisi.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black54,
                fontSize: 10,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(double v) {
    final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
    return s.replaceAll('.', ',');
  }
}

class _SchematicBand extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String detail;

  const _SchematicBand({
    required this.icon,
    required this.accent,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (detail.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SchematicConnector extends StatelessWidget {
  const _SchematicConnector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Icon(
        Icons.arrow_downward_rounded,
        size: 16,
        color: SpaceColors.forestGreen.withValues(alpha: 0.6),
      ),
    );
  }
}

/// Kartu peringatan keselamatan dengan kontras tinggi.
class GardenSafetyWarningCard extends StatelessWidget {
  final List<String> notes;

  const GardenSafetyWarningCard({
    super.key,
    required this.notes,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('garden_result_safety_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2F1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SpaceColors.tomatoRed.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.health_and_safety_outlined,
                color: SpaceColors.tomatoRed,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peringatan Keselamatan Listrik, Air & Struktur',
                  style: TextStyle(
                    color: SpaceColors.tomatoRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GardenBulletList(
            items: notes,
            bulletColor: SpaceColors.tomatoRed,
          ),
        ],
      ),
    );
  }
}

/// Kartu bagian standar yang selaras dengan gaya SOLASPACE.
class GardenSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;

  const GardenSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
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
          color: SpaceColors.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: SpaceColors.forestGreen),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Daftar poin berbullet rapi.
class GardenBulletList extends StatelessWidget {
  final List<String> items;
  final Color bulletColor;
  final bool numbered;

  const GardenBulletList({
    super.key,
    required this.items,
    this.bulletColor = SpaceColors.forestGreen,
    this.numbered = false,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text(
        'Tidak ada catatan tambahan.',
        style: TextStyle(color: Colors.black54, fontSize: 12),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(items.length, (index) {
        final marker = numbered ? '${index + 1}.' : '•';
        return Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: numbered ? 22 : 14,
                child: Text(
                  marker,
                  style: TextStyle(
                    color: bulletColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  items[index],
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Kartu hasil estimasi dimensi dari foto (rentang, confidence, referensi skala,
/// keterbatasan, asumsi, dan tombol koreksi manual).
class GardenDimensionEstimationCard extends StatelessWidget {
  final GardenDimensionEstimation? estimation;
  final GardenPlannerInput input;
  final VoidCallback? onCorrectDimensions;

  const GardenDimensionEstimationCard({
    super.key,
    required this.estimation,
    required this.input,
    this.onCorrectDimensions,
  });

  @override
  Widget build(BuildContext context) {
    final est = estimation;
    final confidence = est?.confidence ?? DimensionConfidence.perkiraanKasar;
    final isRough = est?.isRoughEstimateOnly ?? !input.hasManualLengthAndWidth;

    final (Color badgeBg, Color badgeFg) = switch (confidence) {
      DimensionConfidence.tinggi => (
          SpaceColors.leafGreen.withValues(alpha: 0.16),
          SpaceColors.forestGreen,
        ),
      DimensionConfidence.sedang => (
          SpaceColors.infoBackground,
          SpaceColors.forestGreen,
        ),
      DimensionConfidence.rendah => (
          Colors.amber.withValues(alpha: 0.2),
          const Color(0xFF7A4F01),
        ),
      DimensionConfidence.perkiraanKasar => (
          SpaceColors.tomatoRed.withValues(alpha: 0.14),
          SpaceColors.tomatoRed,
        ),
    };

    String fmtRange(EstimatedDimensionRange? r, double? fallbackVal) {
      if (r != null && (r.isUserConfirmed || r.hasRange)) {
        return r.formatDisplay();
      }
      if (fallbackVal != null) {
        final s = fallbackVal
            .toStringAsFixed(fallbackVal == fallbackVal.roundToDouble() ? 0 : 1)
            .replaceAll('.', ',');
        return '$s m (input pengguna)';
      }
      return 'Belum diperkirakan';
    }

    return GardenSectionCard(
      key: const Key('garden_result_dimension_card'),
      title: 'Estimasi Dimensi Ruang',
      subtitle: isRough
          ? 'Perkiraan kasar dari foto tunggal — tidak boleh digunakan sebagai ukuran final instalasi.'
          : (est?.isUserCorrected == true
              ? 'Ukuran telah dikonfirmasi / dikoreksi secara manual.'
              : 'Rentang estimasi dibantu referensi skala visual.'),
      icon: Icons.straighten_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Confidence: ${confidence.displayName}',
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (est?.referenceUsed?.hasValidReference == true)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: SpaceColors.botanicalCream,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Ref: ${est!.referenceUsed!.summaryText}',
                    style: const TextStyle(
                      color: SpaceColors.forestGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _DimMetricRow('Perkiraan Panjang', fmtRange(est?.lengthRange, input.estimatedLengthM)),
          _DimMetricRow('Perkiraan Lebar', fmtRange(est?.widthRange, input.estimatedWidthM)),
          if (est?.heightRange != null || input.estimatedHeightM != null)
            _DimMetricRow(
              'Perkiraan Tinggi',
              fmtRange(est?.heightRange, input.estimatedHeightM),
            ),
          if (est != null && est.limitationReasons.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Alasan Keterbatasan Estimasi',
              style: TextStyle(
                color: SpaceColors.tomatoRed,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            GardenBulletList(
              items: est.limitationReasons,
              bulletColor: SpaceColors.tomatoRed,
            ),
          ],
          if (est != null && est.assumptions.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Text(
              'Asumsi Dimensi',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            GardenBulletList(
              items: est.assumptions
                  .map(
                    (a) => a.impactNote.isNotEmpty
                        ? '${a.statement} (${a.impactNote})'
                        : a.statement,
                  )
                  .toList(),
            ),
          ],
          if (onCorrectDimensions != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('garden_result_correct_dimension_button'),
                onPressed: onCorrectDimensions,
                style: OutlinedButton.styleFrom(
                  foregroundColor: SpaceColors.forestGreen,
                  side: const BorderSide(color: SpaceColors.forestGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text(
                  'Koreksi Ukuran Secara Manual',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DimMetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _DimMetricRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 11.5),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Diagram konseptual zona posisi perangkat listrik (bukan diagram wiring DIY).
class GardenElectricalDiagramCard extends StatelessWidget {
  final List<GardenElectricalDeviceBreakdown> breakdowns;

  const GardenElectricalDiagramCard({
    super.key,
    required this.breakdowns,
  });

  @override
  Widget build(BuildContext context) {
    final dryDevices = breakdowns
        .where(
          (b) =>
              b.device.category == GardenElectricalDeviceCategory.timer ||
              b.device.category == GardenElectricalDeviceCategory.other,
        )
        .toList();
    final lightDevices = breakdowns
        .where((b) => b.device.category == GardenElectricalDeviceCategory.growLight)
        .toList();
    final wetDevices = breakdowns
        .where((b) => b.device.category == GardenElectricalDeviceCategory.waterPump)
        .toList();

    return GardenSectionCard(
      key: const Key('garden_electrical_conceptual_diagram'),
      title: 'Diagram Konseptual Posisi Perangkat',
      subtitle:
          'Pemisahan zona kering vs zona basah secara konseptual (bukan diagram penyambungan kabel/wiring).',
      icon: Icons.hub_outlined,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: SpaceColors.botanicalCream,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            _ZoneBox(
              title: 'Zona Kering & Proteksi (RCD / ELCB)',
              accent: SpaceColors.forestGreen,
              items: dryDevices.isEmpty
                  ? const ['Sumber listrik berproteksi RCD/ELCB (diperiksa teknisi)']
                  : dryDevices
                      .map(
                        (d) =>
                            '${d.device.name} (${d.device.quantity}× ${d.device.wattage.toStringAsFixed(0)} W)',
                      )
                      .toList(),
            ),
            const SizedBox(height: 8),
            _ZoneBox(
              title: 'Zona Atas — Pencahayaan',
              accent: const Color(0xFFB37B00),
              items: lightDevices.isEmpty
                  ? const ['Tidak ada grow light terdaftar']
                  : lightDevices
                      .map(
                        (d) =>
                            '${d.device.name} (${d.device.quantity}× ${d.device.wattage.toStringAsFixed(0)} W • ${d.device.hoursPerDay} jam/hari)',
                      )
                      .toList(),
            ),
            const SizedBox(height: 8),
            _ZoneBox(
              title: 'Zona Bawah / Basah — Terpisah dari Sambungan Listrik',
              accent: const Color(0xFF1E6F9F),
              items: wetDevices.isEmpty
                  ? const ['Tidak ada pompa listrik terdaftar']
                  : wetDevices
                      .map(
                        (d) =>
                            '${d.device.name} (${d.device.quantity}× ${d.device.wattage.toStringAsFixed(0)} W • ${d.device.hoursPerDay} jam/hari)',
                      )
                      .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneBox extends StatelessWidget {
  final String title;
  final Color accent;
  final List<String> items;

  const _ZoneBox({
    required this.title,
    required this.accent,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.bold,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 4),
          ...items.map(
            (text) => Text(
              '• $text',
              style: const TextStyle(fontSize: 11, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
