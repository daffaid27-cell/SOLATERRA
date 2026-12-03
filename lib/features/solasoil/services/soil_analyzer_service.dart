import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';

/// Pengecualian validasi input sebelum analisis tanah SOLASOIL dijalankan.
class SoilValidationException implements Exception {
  final String message;
  final List<String> errors;

  const SoilValidationException(this.message, {this.errors = const []});

  @override
  String toString() => message;
}

/// Layanan analisis kesesuaian tanah deterministik lokal untuk SOLASOIL.
///
/// Prinsip evaluasi:
/// 1. Hanya parameter dengan dasar evaluasi yang jelas yang dihitung ke skor
///    numerik proporsional ([phWeight] untuk pH tanah berbasis literatur,
///    [textureWeight] untuk tekstur tanah dengan pembedaan literatur vs heuristik).
/// 2. Kelembapan tanah dinilai secara kualitatif selama belum ada ambang angka
///    persen (%) terverifikasi pada [SoilAgronomyRules] dan tidak pernah memakai
///    kelembapan udara (RH) ataupun menghasilkan skor palsu.
/// 3. Catatan unsur hara bebas disimpan terpisah pada
///    [SoilAnalysisRecord.nutrientObservationNote] dan tidak otomatis menjadi
///    faktor pendukung.
/// 4. Data kosong ditolak saat validasi; input tanpa parameter terskor
///    (misalnya hanya catatan hara atau hanya kelembapan tanpa ambang numerik)
///    menghasilkan `suitabilityScore = null` dan
///    [SoilSuitabilityLevel.belumDapatDinilai].
class SoilAnalyzerService {
  static const int phWeight = 60;
  static const int textureWeight = 40;

  final DateTime Function() _clock;
  final String Function()? idGenerator;

  const SoilAnalyzerService({
    DateTime Function()? clock,
    this.idGenerator,
  }) : _clock = clock ?? DateTime.now;

  /// Menganalisis [input] secara deterministik terhadap aturan [SoilAgronomyRules].
  ///
  /// Melempar [SoilValidationException] apabila [input] kosong atau memiliki
  /// nilai di luar rentang valid (`pH 0–14`, `kelembapan 0–100%`).
  SoilAnalysisRecord analyze(SoilInput input) {
    final validation = input.validate();
    if (!validation.isValid) {
      throw SoilValidationException(
        validation.firstError ?? 'Input kondisi tanah tidak valid.',
        errors: validation.errors,
      );
    }

    final rule = SoilAgronomyRules.ruleFor(input.cropId);
    final cropName = input.cropId.displayName;

    final supporting = <String>[];
    final limiting = <String>[];
    final recommendations = <String>[];

    var scoredWeightSum = 0;
    var scoredParameterCount = 0;
    var weightedEarned = 0.0;

    // 1. Evaluasi pH tanah (berbasis literatur primer).
    if (input.soilPh != null) {
      final phEval = _evaluatePh(
        ph: input.soilPh!,
        cropName: cropName,
        rule: rule,
      );
      scoredWeightSum += phWeight;
      scoredParameterCount++;
      weightedEarned += phWeight * phEval.normalizedScore;
      supporting.addAll(phEval.supporting);
      limiting.addAll(phEval.limiting);
      recommendations.addAll(phEval.recommendations);
    }

    // 2. Evaluasi tekstur tanah (membedakan keselarasan literatur vs heuristik).
    if (input.soilTexture != null) {
      final textureEval = _evaluateTexture(
        texture: input.soilTexture!,
        cropName: cropName,
        rule: rule,
      );
      scoredWeightSum += textureWeight;
      scoredParameterCount++;
      weightedEarned += textureWeight * textureEval.normalizedScore;
      supporting.addAll(textureEval.supporting);
      limiting.addAll(textureEval.limiting);
      recommendations.addAll(textureEval.recommendations);
    }

    // 3. Evaluasi kelembapan tanah (kualitatif bila belum ada ambang angka terverifikasi).
    if (input.soilMoisturePercent != null) {
      final moisture = input.soilMoisturePercent!;
      final guidance = rule.moistureGuidance;
      if (!guidance.hasVerifiedPercentRange) {
        recommendations.add(
          'Evaluasi kualitatif kelembapan tanah (${_formatNumber(moisture)}% — [Belum Terverifikasi secara numerik]): '
          'Nilai persen alat ukur tidak dimasukkan ke skor numerik karena bergantung pada jenis sensor dan tekstur tanah, '
          'serta tidak disamakan dengan kelembapan udara (RH). ${guidance.qualitativeLiteratureNote}',
        );
      }
    }

    // 4. Catatan unsur hara (dipisahkan dari faktor pendukung & tidak memengaruhi skor).
    final nutrientNote = input.normalizedNutrientNote;
    if (nutrientNote != null) {
      recommendations.add(
        'Catatan unsur hara Anda tersimpan sebagai referensi pengamatan terpisah dan tidak otomatis dihitung sebagai faktor pendukung maupun skor kesesuaian.',
      );
    }

    // 5. Hitung skor & kategori kesesuaian secara transparan dan proporsional.
    final int? finalScore;
    final SoilSuitabilityLevel suitabilityLevel;

    if (scoredWeightSum == 0) {
      finalScore = null;
      suitabilityLevel = SoilSuitabilityLevel.belumDapatDinilai;
      limiting.add(
        'Belum ada parameter tanah berdasar penilaian (pH tanah atau tekstur tanah) sehingga skor kesesuaian tidak dihitung untuk menghindari angka palsu.',
      );
      recommendations.add(
        'Masukkan minimal hasil pengukuran pH tanah dan/atau pengamatan tekstur tanah agar kesesuaian lahan untuk $cropName dapat dinilai secara objektif.',
      );
    } else {
      final computedScore = ((weightedEarned / scoredWeightSum) * 100.0)
          .round()
          .clamp(0, 100);
      finalScore = computedScore;

      var level = _classifyScore(computedScore);

      // Cegah inflasi status "Sangat Sesuai" bila salah satu parameter terskor
      // (pH atau tekstur) belum tersedia.
      final cappedByPartialScoredData =
          scoredParameterCount < 2 &&
          level == SoilSuitabilityLevel.sangatSesuai;
      if (cappedByPartialScoredData) {
        level = SoilSuitabilityLevel.cukupSesuai;
      }
      suitabilityLevel = level;

      if (input.hasIncompleteData) {
        final missing = input.missingMeasuredParameters.join(', ');
        final capNote = cappedByPartialScoredData
            ? ' Status dibatasi maksimal "Cukup Sesuai" hingga pH dan tekstur tanah keduanya terverifikasi.'
            : '';
        recommendations.add(
          'Keterbatasan data parsial: parameter $missing belum diisi. Hasil ini hanya mencerminkan parameter yang dinilai.$capNote',
        );
      }
    }

    if (recommendations.isEmpty) {
      recommendations.add(
        'Pertahankan kondisi tanah untuk $cropName dengan pemupukan berimbang, kecukupan bahan organik, dan pemantauan pH berkala sebelum musim tanam berikutnya.',
      );
    }

    final now = _clock();
    final id = idGenerator != null
        ? idGenerator!()
        : 'soil_${now.microsecondsSinceEpoch}';

    return SoilAnalysisRecord(
      id: id,
      cropId: input.cropId,
      input: input,
      suitabilityScore: finalScore,
      suitabilityLevel: suitabilityLevel,
      supportingFactors: List<String>.unmodifiable(supporting),
      limitingFactors: List<String>.unmodifiable(limiting),
      recommendations: List<String>.unmodifiable(recommendations),
      nutrientObservationNote: nutrientNote,
      completeness: input.completeness,
      hasIncompleteData: input.hasIncompleteData,
      analyzedAt: now,
    );
  }

  static SoilSuitabilityLevel _classifyScore(int score) {
    if (score >= 75) return SoilSuitabilityLevel.sangatSesuai;
    if (score >= 50) return SoilSuitabilityLevel.cukupSesuai;
    return SoilSuitabilityLevel.kurangSesuai;
  }

  _ParameterEval _evaluatePh({
    required double ph,
    required String cropName,
    required CropSoilRule rule,
  }) {
    final threshold = rule.phThreshold;
    final optMin = threshold.optimalMin;
    final optMax = threshold.optimalMax;
    final phText = _formatNumber(ph);
    final rangeText = '${_formatNumber(optMin)}–${_formatNumber(optMax)}';
    final statusBadge = threshold.verificationStatus.label;

    if (ph >= optMin && ph <= optMax) {
      return _ParameterEval(
        normalizedScore: 1.0,
        supporting: [
          'pH tanah ($phText) berada pada rentang optimal $cropName ($rangeText) [$statusBadge].',
        ],
        limiting: const [],
        recommendations: const [],
      );
    }

    final tolerableMax = threshold.literatureTolerableMax;
    if (tolerableMax != null && ph > optMax && ph <= tolerableMax) {
      return _ParameterEval(
        normalizedScore: 0.75,
        supporting: [
          'pH tanah ($phText) masih dalam batas toleransi atas literatur (hingga ${_formatNumber(tolerableMax)}), sedikit di atas rentang optimal $rangeText [$statusBadge].',
        ],
        limiting: const [],
        recommendations: [
          'Pertahankan bahan organik matang agar pH tanah untuk $cropName tetap stabil di kisaran $rangeText dan tidak mengikat unsur mikro.',
        ],
      );
    }

    if (ph < optMin) {
      final delta = optMin - ph;
      final cautionLow = threshold.literatureCautionLow;
      final isSevere =
          (cautionLow != null && cautionLow < optMin && ph < cautionLow) ||
          delta > 1.0;

      if (isSevere) {
        final cautionContext =
            cautionLow != null && cautionLow < optMin && ph < cautionLow
            ? ' dan melewati batas kehati-hatian literatur (<${_formatNumber(cautionLow)})'
            : '';
        return _ParameterEval(
          normalizedScore: 0.15,
          supporting: const [],
          limiting: [
            'pH tanah terlalu masam ($phText < ${_formatNumber(optMin)}$cautionContext) bagi $cropName [$statusBadge].',
          ],
          recommendations: [
            'Lakukan pengapuran bertahap menggunakan kapur pertanian/dolomit saat olah lahan (1–2 minggu sebelum tanam), lalu ukur ulang pH menuju kisaran $rangeText.',
          ],
        );
      }

      final score = delta <= 0.5 ? 0.55 : 0.35;
      return _ParameterEval(
        normalizedScore: score,
        supporting: const [],
        limiting: [
          'pH tanah agak masam ($phText < ${_formatNumber(optMin)}) bagi $cropName [$statusBadge].',
        ],
        recommendations: [
          'Tambahkan dolomit/kapur pertanian secara terukur bersama kompos matang untuk menaikkan pH tanah ke kisaran $rangeText.',
        ],
      );
    }

    // pH di atas ambang optimal / toleransi atas.
    final upperRef = tolerableMax ?? optMax;
    final delta = ph - upperRef;
    if (delta > 1.0) {
      return _ParameterEval(
        normalizedScore: 0.20,
        supporting: const [],
        limiting: [
          'pH tanah terlalu basa ($phText > ${_formatNumber(optMax)}) sehingga berisiko menghambat serapan unsur mikro bagi $cropName [$statusBadge].',
        ],
        recommendations: [
          'Tambahkan kompos/bahan organik matang dan pertimbangkan aplikasi belerang pertanian secara bertahap, lalu ukur ulang pH menuju $rangeText.',
        ],
      );
    }

    final score = delta <= 0.5 ? 0.60 : 0.40;
    return _ParameterEval(
      normalizedScore: score,
      supporting: const [],
      limiting: [
        'pH tanah sedikit basa ($phText > ${_formatNumber(optMax)}) bagi $cropName [$statusBadge].',
      ],
      recommendations: [
        'Campurkan bahan organik matang (kompos/pupuk kandang terfermentasi) untuk menurunkan pH perlahan ke kisaran $rangeText.',
      ],
    );
  }

  _ParameterEval _evaluateTexture({
    required SoilTexture texture,
    required String cropName,
    required CropSoilRule rule,
  }) {
    final guidance = rule.textureGuidance;

    if (guidance.literatureAlignedTextures.contains(texture)) {
      return _ParameterEval(
        normalizedScore: 1.0,
        supporting: [
          'Tekstur ${texture.label} selaras dengan karakteristik tanah gembur berdrainase baik pada literatur untuk $cropName [Berbasis Literatur].',
        ],
        limiting: const [],
        recommendations: const [],
      );
    }

    if (guidance.conditionalTextures.contains(texture)) {
      if (texture == SoilTexture.andosolHumus) {
        return _ParameterEval(
          normalizedScore: 0.80,
          supporting: [
            'Tekstur ${texture.label} umumnya gembur dan mendukung aerasi akar $cropName [Adaptasi Heuristik].',
          ],
          limiting: const [],
          recommendations: [
            'Pastikan drainase bedengan tetap lancar karena pemetaan kategori ${texture.label} untuk $cropName bersifat adaptasi heuristik.',
          ],
        );
      }
      return _ParameterEval(
        normalizedScore: 0.65,
        supporting: [
          'Tekstur ${texture.label} dapat menyimpan hara cukup baik secara kondisional untuk $cropName [Adaptasi Heuristik].',
        ],
        limiting: [
          'Tekstur ${texture.label} berpotensi memadat bila terlalu basah [Adaptasi Heuristik].',
        ],
        recommendations: [
          'Tambahkan bahan organik matang/sekam bakar dan jaga saluran drainase agar tanah ${texture.label} tetap gembur.',
        ],
      );
    }

    if (texture == SoilTexture.tanahLiatBerat) {
      return _ParameterEval(
        normalizedScore: 0.25,
        supporting: const [],
        limiting: [
          'Tekstur Tanah Liat Berat menjadi pembatas drainase dan aerasi akar bagi $cropName (literatur menyarankan menghindari tanah liat berat/jenuh air) [Berbasis Literatur].',
        ],
        recommendations: [
          'Perbaiki struktur tanah liat berat dengan mencampurkan kompos matang dan sekam bakar/pasir kasar, tinggikan bedengan, serta pastikan saluran pembuangan air lancar.',
        ],
      );
    }

    // SoilTexture.berpasir atau pembatas lainnya.
    return _ParameterEval(
      normalizedScore: 0.35,
      supporting: const [],
      limiting: [
        'Tekstur ${texture.label} cepat meloloskan air dan unsur hara sehingga kurang stabil bagi $cropName [Adaptasi Heuristik].',
      ],
      recommendations: [
        'Perkaya tanah ${texture.label} dengan kompos/humus matang secara berkala, gunakan mulsa, dan atur penyiraman lebih teratur dengan volume terukur.',
      ],
    );
  }

  static String _formatNumber(double value) => value.toStringAsFixed(1);
}

class _ParameterEval {
  final double normalizedScore;
  final List<String> supporting;
  final List<String> limiting;
  final List<String> recommendations;

  const _ParameterEval({
    required this.normalizedScore,
    required this.supporting,
    required this.limiting,
    required this.recommendations,
  });
}
