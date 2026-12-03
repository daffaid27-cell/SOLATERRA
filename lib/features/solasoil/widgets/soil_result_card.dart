// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/widgets/soil_ui_tokens.dart';

/// Kartu hasil analisis kesesuaian tanah SOLASOIL.
///
/// Menampilkan skor (hanya bila tersedia), kategori kesesuaian, status
/// kelengkapan data, faktor pendukung, faktor pembatas, rekomendasi, catatan
/// unsur hara terpisah, serta dasar agronomi (literatur vs heuristik vs belum
/// terverifikasi).
class SoilResultCard extends StatelessWidget {
  final SoilAnalysisRecord record;
  final CropSoilRule rule;
  final bool showSaveAction;
  final bool canSave;
  final bool isSaving;
  final bool isSaved;
  final String? storageError;
  final VoidCallback? onSave;

  const SoilResultCard({
    super.key,
    required this.record,
    required this.rule,
    this.showSaveAction = true,
    this.canSave = false,
    this.isSaving = false,
    this.isSaved = false,
    this.storageError,
    this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = SoilUiTokens.suitabilityColor(record.suitabilityLevel);
    final completenessColor = SoilUiTokens.completenessColor(
      record.completeness,
    );

    final phText = record.input.soilPh != null
        ? record.input.soilPh!.toStringAsFixed(1)
        : '—';
    final moistureText = record.input.soilMoisturePercent != null
        ? '${record.input.soilMoisturePercent!.toStringAsFixed(1)}%'
        : '—';
    final textureText = record.input.soilTexture?.label ?? 'Belum diisi';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hasil Analisis Tanah',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.cropId.displayName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: SoilUiTokens.forestGreen,
                      ),
                    ),
                    Text(
                      record.cropId.scientificName,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    SoilUiTokens.formatSuitabilityBadge(record),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _PillTag(
                label: 'Kelengkapan: ${record.completeness.label}',
                foreground: completenessColor,
                background: completenessColor.withValues(alpha: 0.10),
              ),
              _PillTag(
                label: record.hasScore
                    ? 'Skor Terukur: ${record.suitabilityScore}/100'
                    : 'Skor: Belum Dapat Dinilai',
                foreground: accentColor,
                background: accentColor.withValues(alpha: 0.10),
              ),
              _PillTag(
                label: SoilUiTokens.formatDateTime(record.analyzedAt),
                foreground: Colors.black54,
                background: Colors.black.withValues(alpha: 0.05),
              ),
            ],
          ),
          if (record.hasIncompleteData) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: SoilUiTokens.potatoGold.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SoilUiTokens.amberWarning.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 17,
                    color: SoilUiTokens.amberWarning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      record.input.missingMeasuredParameters.isEmpty
                          ? 'Data pengamatan belum lengkap.'
                          : 'Data belum lengkap (${record.input.missingMeasuredParameters.join(', ')} belum diisi). Tambahkan parameter tersebut agar evaluasi kesesuaian tanah lebih menyeluruh.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF5A3900),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SummaryMetricCell(label: 'pH Tanah', value: phText),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryMetricCell(
                    label: 'Kelembapan',
                    value: moistureText,
                    subtitle: record.input.hasMoisture ? 'Kualitatif' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryMetricCell(
                    label: 'Tekstur',
                    value: textureText,
                  ),
                ),
              ],
            ),
          ),
          if (record.nutrientObservationNote != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: SoilUiTokens.slateBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SoilUiTokens.slateBlue.withValues(alpha: 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Catatan Unsur Hara (Pengamatan Terpisah)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: SoilUiTokens.slateBlue,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    record.nutrientObservationNote!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (record.supportingFactors.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Faktor Pendukung',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: SoilUiTokens.forestGreen,
              ),
            ),
            const SizedBox(height: 6),
            ...record.supportingFactors.map(
              (factor) => _BulletItem(
                text: factor,
                icon: Icons.check_circle_outline,
                color: SoilUiTokens.forestGreen,
              ),
            ),
          ],
          if (record.limitingFactors.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Faktor Pembatas',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: SoilUiTokens.tomatoRed,
              ),
            ),
            const SizedBox(height: 6),
            ...record.limitingFactors.map(
              (factor) => _BulletItem(
                text: factor,
                icon: Icons.warning_amber_rounded,
                color: SoilUiTokens.tomatoRed,
              ),
            ),
          ],
          if (record.recommendations.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SoilUiTokens.leafGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rekomendasi Perbaikan & Catatan Evaluasi',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: SoilUiTokens.forestGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...record.recommendations.map(
                    (rec) => _BulletItem(
                      text: rec,
                      icon: Icons.tips_and_updates_outlined,
                      color: SoilUiTokens.forestGreen,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SoilUiTokens.botanicalCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 16,
                  color: SoilUiTokens.forestGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    record.nonSensorNotice,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black87,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              key: const Key('soil_agronomy_basis_tile'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 6),
              title: const Text(
                'Dasar Agronomi & Referensi Tanah',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SoilUiTokens.forestGreen,
                ),
              ),
              children: [
                _EvidenceNoteBlock(
                  title: 'Ambang pH Tanah (Berbasis Literatur)',
                  badgeLabel: rule.phThreshold.verificationStatus.label,
                  badgeColors: SoilUiTokens.verificationColors(
                    rule.phThreshold.verificationStatus,
                  ),
                  body: rule.phThreshold.basisNote,
                ),
                const SizedBox(height: 8),
                _EvidenceNoteBlock(
                  title: 'Tekstur Tanah (Literatur vs Heuristik)',
                  badgeLabel: rule.textureGuidance.evidenceLevel.label,
                  badgeColors: SoilUiTokens.evidenceColors(
                    rule.textureGuidance.evidenceLevel,
                  ),
                  body:
                      '${rule.textureGuidance.literatureTextureNote} ${rule.textureGuidance.heuristicMappingNote}',
                ),
                const SizedBox(height: 8),
                _EvidenceNoteBlock(
                  title: 'Kelembapan Tanah (Belum Terverifikasi Numerik)',
                  badgeLabel: rule.moistureGuidance.evidenceLevel.label,
                  badgeColors: SoilUiTokens.evidenceColors(
                    rule.moistureGuidance.evidenceLevel,
                  ),
                  body:
                      '${rule.moistureGuidance.qualitativeLiteratureNote} ${rule.moistureGuidance.measurementCautionNote}',
                ),
                const SizedBox(height: 8),
                ...rule.references.map(
                  (ref) => _SoilReferenceCard(reference: ref),
                ),
              ],
            ),
          ),
          if (storageError != null && storageError!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              storageError!,
              style: const TextStyle(
                fontSize: 11.5,
                color: SoilUiTokens.tomatoRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (showSaveAction) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('soil_save_button'),
                onPressed: canSave ? onSave : null,
                icon: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        isSaved
                            ? Icons.check_circle_outline
                            : Icons.save_outlined,
                        size: 18,
                      ),
                label: Text(
                  isSaved
                      ? 'Tersimpan di Riwayat SOLASOIL'
                      : 'Simpan Hasil Analisis',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: SoilUiTokens.leafGreen,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: SoilUiTokens.leafGreen.withValues(
                    alpha: 0.65,
                  ),
                  disabledForegroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final String label;
  final Color foreground;
  final Color background;

  const _PillTag({
    required this.label,
    required this.foreground,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

class _SummaryMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;

  const _SummaryMetricCell({
    required this.label,
    required this.value,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: SoilUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: SoilUiTokens.forestGreen,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                color: SoilUiTokens.slateBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BulletItem extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;

  const _BulletItem({
    required this.text,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black87,
                height: 1.38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenceNoteBlock extends StatelessWidget {
  final String title;
  final String badgeLabel;
  final (Color fg, Color bg) badgeColors;
  final String body;

  const _EvidenceNoteBlock({
    required this.title,
    required this.badgeLabel,
    required this.badgeColors,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = badgeColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SoilUiTokens.botanicalCream.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: SoilUiTokens.forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black87,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _SoilReferenceCard extends StatelessWidget {
  final SoilAgronomyReference reference;

  const _SoilReferenceCard({required this.reference});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = SoilUiTokens.verificationColors(
      reference.verificationStatus,
    );
    final yearText = reference.year != null
        ? ' (${reference.year})'
        : ' (tahun belum terverifikasi)';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  reference.sourceTitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  reference.verificationStatus.label,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Penulis/Lembaga: ${reference.authors}$yearText',
            style: const TextStyle(fontSize: 11, color: Colors.black87),
          ),
          Text(
            'Penerbit: ${reference.publisher}',
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          if (reference.sectionOrPage != null)
            Text(
              'Bagian/Halaman: ${reference.sectionOrPage}',
              style: const TextStyle(fontSize: 10.5, color: Colors.black54),
            ),
          if (reference.urlOrDoi != null)
            Text(
              'URL/Tautan: ${reference.urlOrDoi}',
              style: const TextStyle(
                fontSize: 10,
                color: SoilUiTokens.slateBlue,
              ),
            ),
          const SizedBox(height: 3),
          Text(
            'Status verifikasi: ${reference.verificationNote}',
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
