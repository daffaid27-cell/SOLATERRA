// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';

/// Token warna dan komponen UI modular untuk SOLASEED mengikuti warna logo SOLASEED (Ungu, Oranye, Kuning).
class SeedUiTokens {
  SeedUiTokens._();

  static const Color forestGreen = Color(0xFF7C3AED);
  static const Color leafGreen = Color(0xFFEA580C);
  static const Color potatoGold = Color(0xFFFBBF24);
  static const Color botanicalCream = Color(0xFFF5EEFF);
  static const Color tomatoRed = Color(0xFFE11D48);
  static const Color amberWarning = Color(0xFFEA580C);
}

class SeedLimitationBanner extends StatelessWidget {
  const SeedLimitationBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SeedUiTokens.potatoGold.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SeedUiTokens.potatoGold),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: Color(0xFF7D570A),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Analisis foto hanya mengevaluasi tampilan fisik visual dan tidak dapat memastikan daya kecambah atau viabilitas benih secara pasti.',
              style: TextStyle(
                fontSize: 11.5,
                color: Color(0xFF4F3808),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SeedPhotoGuideCard extends StatelessWidget {
  final SeedSampleType sampleType;

  const SeedPhotoGuideCard({super.key, required this.sampleType});

  @override
  Widget build(BuildContext context) {
    final isDrySeed = sampleType == SeedSampleType.benihKering;
    final tips = isDrySeed
        ? const [
            'Sebarkan benih kering pada latar polos terang (mis. kertas putih) agar warna & bentuk kontras.',
            'Ambil dari jarak dekat dengan fokus tajam dan hindari bayangan tangan.',
          ]
        : const [
            'Arahkan kamera ke batang, daun kotiledon, dan pangkal media bibit semai secara jelas.',
            'Gunakan cahaya pagi/terang merata tanpa lampu kilat menyilaukan.',
          ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SeedUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isDrySeed
                ? 'Panduan Foto Benih Kering'
                : 'Panduan Foto Bibit Semai',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: SeedUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 6),
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '• $tip',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.black87,
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SeedResultCard extends StatelessWidget {
  final SeedAnalysisRecord record;

  const SeedResultCard({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final result = record.result;
    if (result == null) return const SizedBox.shrink();

    final gradeColor = switch (result.visualGrade) {
      SeedVisualGrade.baik => SeedUiTokens.forestGreen,
      SeedVisualGrade.cukup => SeedUiTokens.amberWarning,
      SeedVisualGrade.kurang => SeedUiTokens.tomatoRed,
      SeedVisualGrade.fotoTidakMemadai => SeedUiTokens.tomatoRed,
    };

    return Container(
      key: const Key('solaseed_result_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gradeColor.withValues(alpha: 0.35)),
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
                    Text(
                      '${result.sampleType.displayName.toUpperCase()} • ${result.plantType}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      result.isPhotoSufficient
                          ? 'Evaluasi Visual ${result.sampleType.displayName}'
                          : 'Foto Belum Memadai untuk Evaluasi',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: SeedUiTokens.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: gradeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  result.visualGrade.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: gradeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _BulletSection(
            title: 'Pengamatan Visual',
            items: result.visualObservations,
            color: SeedUiTokens.forestGreen,
          ),
          if (result.visibleIssues.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BulletSection(
              title: 'Temuan Kendala Fisik',
              items: result.visibleIssues,
              color: SeedUiTokens.tomatoRed,
            ),
          ],
          if (result.recommendations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BulletSection(
              title: 'Saran Tindak Lanjut',
              items: result.recommendations,
              color: SeedUiTokens.forestGreen,
            ),
          ],
          if (result.limitations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BulletSection(
              title: 'Keterbatasan Evaluasi',
              items: result.limitations,
              color: Colors.black54,
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SeedUiTokens.botanicalCream,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              result.disclaimer,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black87,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletSection extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color;

  const _BulletSection({
    required this.title,
    required this.items,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              '• $item',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black87,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }
}
