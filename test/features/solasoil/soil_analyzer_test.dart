import 'package:flutter_test/flutter_test.dart';

import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_analyzer_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

void main() {
  final fixedClock = DateTime(2026, 12, 2, 14, 0);
  final analyzer = SoilAnalyzerService(
    clock: () => fixedClock,
    idGenerator: () => 'soil_test_01',
  );

  group('SoilInput validation', () {
    test('rejects empty input and never produces a score', () {
      const empty = SoilInput(cropId: SpaceCropId.cabaiMerahBesar);
      final validation = empty.validate();
      expect(validation.isValid, isFalse);
      expect(validation.firstError, contains('minimal satu parameter'));
      expect(empty.completeness, SoilDataCompleteness.kosong);

      expect(
        () => analyzer.analyze(empty),
        throwsA(isA<SoilValidationException>()),
      );
    });

    test('rejects out-of-range and non-finite pH or soil moisture values', () {
      const phLow = SoilInput(
        cropId: SpaceCropId.cabaiMerahBesar,
        soilPh: -0.1,
      );
      expect(phLow.validate().isValid, isFalse);
      expect(
        () => analyzer.analyze(phLow),
        throwsA(isA<SoilValidationException>()),
      );

      const phHigh = SoilInput(
        cropId: SpaceCropId.cabaiMerahBesar,
        soilPh: 14.5,
      );
      expect(phHigh.validate().isValid, isFalse);

      const phNan = SoilInput(
        cropId: SpaceCropId.cabaiMerahBesar,
        soilPh: double.nan,
      );
      expect(phNan.validate().isValid, isFalse);

      const moistLow = SoilInput(
        cropId: SpaceCropId.tomatDeterminate,
        soilMoisturePercent: -5.0,
      );
      expect(moistLow.validate().isValid, isFalse);

      const moistHigh = SoilInput(
        cropId: SpaceCropId.tomatDeterminate,
        soilMoisturePercent: 101.0,
      );
      expect(moistHigh.validate().isValid, isFalse);
      expect(
        () => analyzer.analyze(moistHigh),
        throwsA(isA<SoilValidationException>()),
      );
    });
  });

  group('All 7 SpaceCropId commodities', () {
    for (final crop in SpaceCropId.values) {
      test(
        '${crop.displayName} evaluates optimal pH + literature texture as Sangat Sesuai and severe acid + heavy clay as Kurang Sesuai',
        () {
          final rule = SoilAgronomyRules.ruleFor(crop);
          expect(rule.references, isNotEmpty);
          expect(rule.moistureGuidance.hasVerifiedPercentRange, isFalse);

          final midPh = double.parse(
            ((rule.phThreshold.optimalMin + rule.phThreshold.optimalMax) / 2)
                .toStringAsFixed(1),
          );
          final optimalTexture =
              rule.textureGuidance.literatureAlignedTextures.first;

          final optimalRecord = analyzer.analyze(
            SoilInput(
              cropId: crop,
              soilPh: midPh,
              soilMoisturePercent: 60.0,
              soilTexture: optimalTexture,
            ),
          );
          expect(optimalRecord.suitabilityScore, 100);
          expect(
            optimalRecord.suitabilityLevel,
            SoilSuitabilityLevel.sangatSesuai,
          );
          expect(optimalRecord.completeness, SoilDataCompleteness.lengkap);
          expect(optimalRecord.hasIncompleteData, isFalse);
          expect(optimalRecord.supportingFactors.length, 2);
          expect(optimalRecord.limitingFactors, isEmpty);

          final severeAcidPh = rule.phThreshold.optimalMin - 1.5;
          final poorRecord = analyzer.analyze(
            SoilInput(
              cropId: crop,
              soilPh: severeAcidPh,
              soilTexture: SoilTexture.tanahLiatBerat,
            ),
          );
          expect(poorRecord.suitabilityScore, lessThan(50));
          expect(
            poorRecord.suitabilityLevel,
            SoilSuitabilityLevel.kurangSesuai,
          );
          expect(poorRecord.limitingFactors.length, greaterThanOrEqualTo(2));
          expect(poorRecord.recommendations, isNotEmpty);
        },
      );
    }
  });

  group('pH below, within, and above literature thresholds', () {
    test(
      'distinguishes acidic, optimal, literature-tolerable, and alkaline pH accurately',
      () {
        // Tomat Determinate: optimal 6.0–6.8, tolerableMax 7.0, cautionLow 5.0
        final severeAcid = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.tomatDeterminate,
            soilPh: 4.5,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(severeAcid.suitabilityScore, 49); // 0.15*60 + 1.0*40 = 49
        expect(severeAcid.suitabilityLevel, SoilSuitabilityLevel.kurangSesuai);
        expect(
          severeAcid.limitingFactors.any((f) => f.contains('terlalu masam')),
          isTrue,
        );
        expect(
          severeAcid.recommendations.any((r) => r.contains('dolomit')),
          isTrue,
        );

        final mildAcid = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.tomatDeterminate,
            soilPh: 5.6,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(mildAcid.suitabilityScore, 73); // 0.55*60 + 40 = 73
        expect(mildAcid.suitabilityLevel, SoilSuitabilityLevel.cukupSesuai);

        final optimal = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.tomatDeterminate,
            soilPh: 6.4,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(optimal.suitabilityScore, 100);
        expect(optimal.suitabilityLevel, SoilSuitabilityLevel.sangatSesuai);

        final tolerableUpper = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.tomatDeterminate,
            soilPh: 6.9,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(tolerableUpper.suitabilityScore, 85); // 0.75*60 + 40 = 85
        expect(
          tolerableUpper.supportingFactors.any(
            (f) => f.contains('toleransi atas literatur'),
          ),
          isTrue,
        );

        final severeAlkaline = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.tomatDeterminate,
            soilPh: 8.5,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(severeAlkaline.suitabilityScore, 52); // 0.20*60 + 40 = 52
        expect(
          severeAlkaline.limitingFactors.any((f) => f.contains('terlalu basa')),
          isTrue,
        );
        expect(
          severeAlkaline.recommendations.any((r) => r.contains('belerang')),
          isTrue,
        );

        // Kentang: optimal 5.0–6.5, cautionLow 4.8 (acid-tolerant vs tomato)
        final potatoPh53 = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.kentangKonsumsi,
            soilPh: 5.3,
            soilTexture: SoilTexture.andosolHumus,
          ),
        );
        expect(potatoPh53.suitabilityScore, 100);
        expect(potatoPh53.suitabilityLevel, SoilSuitabilityLevel.sangatSesuai);

        final potatoPh46 = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.kentangKonsumsi,
            soilPh: 4.6,
            soilTexture: SoilTexture.andosolHumus,
          ),
        );
        expect(potatoPh46.suitabilityScore, 49);
        expect(potatoPh46.suitabilityLevel, SoilSuitabilityLevel.kurangSesuai);
      },
    );
  });

  group('Partial data, unscorable data, soil moisture, texture, and nutrient notes', () {
    test(
      'partial data caps suitability at Cukup Sesuai when pH or texture is missing and explains limitations',
      () {
        final textureOnly = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        expect(textureOnly.completeness, SoilDataCompleteness.parsial);
        expect(textureOnly.hasIncompleteData, isTrue);
        expect(textureOnly.suitabilityScore, 100);
        expect(textureOnly.suitabilityLevel, SoilSuitabilityLevel.cukupSesuai);
        expect(
          textureOnly.recommendations.any(
            (r) =>
                r.contains('Keterbatasan data parsial') &&
                r.contains('pH Tanah'),
          ),
          isTrue,
        );

        final phOnly = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilPh: 6.2,
          ),
        );
        expect(phOnly.completeness, SoilDataCompleteness.parsial);
        expect(phOnly.suitabilityScore, 100);
        expect(phOnly.suitabilityLevel, SoilSuitabilityLevel.cukupSesuai);
        expect(
          phOnly.recommendations.any(
            (r) => r.contains('Tekstur Tanah'),
          ),
          isTrue,
        );
      },
    );

    test(
      'unscorable inputs (moisture-only or nutrient-note-only) return null score and Belum Dapat Dinilai',
      () {
        final moistureOnly = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilMoisturePercent: 65.0,
          ),
        );
        expect(moistureOnly.suitabilityScore, isNull);
        expect(moistureOnly.hasScore, isFalse);
        expect(
          moistureOnly.suitabilityLevel,
          SoilSuitabilityLevel.belumDapatDinilai,
        );
        expect(
          moistureOnly.recommendations.any(
            (r) =>
                r.contains('Evaluasi kualitatif kelembapan tanah') &&
                r.contains('Belum Terverifikasi'),
          ),
          isTrue,
        );

        final noteOnly = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            nutrientNote: 'Sudah diberi kompos dasar',
          ),
        );
        expect(noteOnly.completeness, SoilDataCompleteness.catatanSaja);
        expect(noteOnly.suitabilityScore, isNull);
        expect(
          noteOnly.suitabilityLevel,
          SoilSuitabilityLevel.belumDapatDinilai,
        );
        expect(noteOnly.supportingFactors, isEmpty);
        expect(noteOnly.nutrientObservationNote, 'Sudah diberi kompos dasar');
      },
    );

    test(
      'soil moisture does not affect numeric score when no verified moisture threshold exists',
      () {
        final withLowMoisture = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.paprika,
            soilPh: 6.2,
            soilMoisturePercent: 15.0,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );
        final withHighMoisture = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.paprika,
            soilPh: 6.2,
            soilMoisturePercent: 95.0,
            soilTexture: SoilTexture.lempungGembur,
          ),
        );

        expect(withLowMoisture.suitabilityScore, 100);
        expect(withHighMoisture.suitabilityScore, 100);
        expect(
          withLowMoisture.recommendations.any(
            (r) => r.contains('tidak disamakan dengan kelembapan udara (RH)'),
          ),
          isTrue,
        );
      },
    );

    test(
      'texture evaluation distinguishes literature-based vs heuristic adaptation transparently',
      () {
        final litGood = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.terongUngu,
            soilPh: 6.2,
            soilTexture: SoilTexture.lempungBerpasir,
          ),
        );
        expect(
          litGood.supportingFactors.any(
            (f) => f.contains('[Berbasis Literatur]'),
          ),
          isTrue,
        );

        final litLimiting = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.terongUngu,
            soilPh: 6.2,
            soilTexture: SoilTexture.tanahLiatBerat,
          ),
        );
        expect(
          litLimiting.limitingFactors.any(
            (f) =>
                f.contains('Tanah Liat Berat') &&
                f.contains('[Berbasis Literatur]'),
          ),
          isTrue,
        );
        expect(litLimiting.suitabilityScore, 70); // 60 + 10

        final heuristicConditional = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilPh: 6.2,
            soilTexture: SoilTexture.lempungBerliat,
          ),
        );
        expect(
          heuristicConditional.supportingFactors.any(
            (f) => f.contains('[Adaptasi Heuristik]'),
          ),
          isTrue,
        );
        expect(
          heuristicConditional.limitingFactors.any(
            (f) => f.contains('[Adaptasi Heuristik]'),
          ),
          isTrue,
        );

        final heuristicLimiting = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilPh: 6.2,
            soilTexture: SoilTexture.berpasir,
          ),
        );
        expect(
          heuristicLimiting.limitingFactors.any(
            (f) => f.contains('Berpasir') && f.contains('[Adaptasi Heuristik]'),
          ),
          isTrue,
        );
      },
    );

    test(
      'nutrient note is never automatically added to supportingFactors even when input is negative or positive',
      () {
        final negativeNote = analyzer.analyze(
          const SoilInput(
            cropId: SpaceCropId.cabaiMerahBesar,
            soilPh: 6.2,
            soilTexture: SoilTexture.lempungGembur,
            nutrientNote: 'Tanah miskin hara nitrogen dan daun menguning',
          ),
        );
        expect(
          negativeNote.nutrientObservationNote,
          'Tanah miskin hara nitrogen dan daun menguning',
        );
        expect(
          negativeNote.supportingFactors.any((f) => f.contains('nitrogen')),
          isFalse,
        );
        expect(
          negativeNote.recommendations.any(
            (r) => r.contains('tidak otomatis dihitung sebagai faktor pendukung'),
          ),
          isTrue,
        );
      },
    );
  });
}
