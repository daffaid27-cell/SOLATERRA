import 'package:flutter_test/flutter_test.dart';

import 'package:solaterra/features/solaspace/data/space_agronomy_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';

void main() {
  const service = SpacePlannerService();

  group('Perhitungan luas lahan', () {
    test('menghitung luas total dan efektif tanpa margin maupun jalur akses', () {
      final summary = service.calculateLandArea(
        dimensions: const SpaceDimensions(lengthCm: 500, widthCm: 400),
      );

      expect(summary.totalAreaSqm, closeTo(20.0, 1e-9));
      expect(summary.effectiveLengthCm, closeTo(500.0, 1e-9));
      expect(summary.effectiveWidthCm, closeTo(400.0, 1e-9));
      expect(summary.effectiveAreaSqm, closeTo(20.0, 1e-9));
      expect(summary.warnings, isEmpty);
      expect(summary.formulas, isNotEmpty);
      expect(summary.assumptions, isNotEmpty);
    });

    test('mengurangi jarak tepi simetris dan jalur akses utama secara akurat', () {
      final summary = service.calculateLandArea(
        dimensions: const SpaceDimensions(lengthCm: 600, widthCm: 400),
        edgeMarginCm: 25,
        accessPathWidthCm: 50,
      );

      expect(summary.totalAreaSqm, closeTo(24.0, 1e-9));
      expect(summary.effectiveLengthCm, closeTo(550.0, 1e-9));
      expect(summary.effectiveWidthCm, closeTo(300.0, 1e-9));
      expect(summary.effectiveAreaSqm, closeTo(16.5, 1e-9));
      expect(summary.warnings, isEmpty);
    });

    test('memotong area efektif ke 0 dengan peringatan saat margin melampaui lahan', () {
      final summary = service.calculateLandArea(
        dimensions: const SpaceDimensions(lengthCm: 100, widthCm: 100),
        edgeMarginCm: 60,
        accessPathWidthCm: 20,
      );

      expect(summary.effectiveLengthCm, 0.0);
      expect(summary.effectiveWidthCm, 0.0);
      expect(summary.effectiveAreaSqm, 0.0);
      expect(summary.warnings, isNotEmpty);
    });
  });

  group('Opsi A: Kapasitas tanaman (margin 0 vs margin positif)', () {
    test('margin 0 cm memakai model sel floor(D / spacing)', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
      );

      expect(result.totalAreaSqm, closeTo(6.0, 1e-9));
      expect(result.effectiveAreaSqm, closeTo(6.0, 1e-9));
      expect(result.layoutColumns, 6);
      expect(result.layoutRows, 4);
      expect(result.estimatedPlantCapacity, 24);
      expect(result.estimatedYieldMinGram, isNull);
      expect(result.estimatedYieldRefGram, isNull);
      expect(result.estimatedYieldMaxGram, isNull);
      expect(result.yieldStatus, SpaceValidationStatus.belumTervalidasi);
      expect(result.formulas, isNotEmpty);
      expect(result.assumptions.any((a) => a.contains('Model Sel')), isTrue);
    });

    test('margin positif 10 cm pada 300x200 cm memakai model pusat batang floor(D_eff / s) + 1', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        edgeMarginCm: 10,
      );

      // Efektif: 280 x 180 cm -> kolom = floor(280/50)+1 = 6, baris = floor(180/50)+1 = 4 -> 24
      expect(result.effectiveLengthCm, closeTo(280.0, 1e-9));
      expect(result.effectiveWidthCm, closeTo(180.0, 1e-9));
      expect(result.layoutColumns, 6);
      expect(result.layoutRows, 4);
      expect(result.estimatedPlantCapacity, 24);
      expect(
        result.assumptions.any((a) => a.contains('Model Pusat Batang Eksplisit')),
        isTrue,
      );
    });

    test('margin positif + jalur akses menghitung titik pusat tanpa pengurangan tepi ganda', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 600, widthCm: 400),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        edgeMarginCm: 50,
        accessPathWidthCm: 50,
      );

      // Efektif: 500 x 250 cm -> kolom = floor(500/50)+1 = 11, baris = floor(250/50)+1 = 6 -> 66
      expect(result.effectiveLengthCm, closeTo(500.0, 1e-9));
      expect(result.effectiveWidthCm, closeTo(250.0, 1e-9));
      expect(result.layoutColumns, 11);
      expect(result.layoutRows, 6);
      expect(result.estimatedPlantCapacity, 66);
    });

    test('margin positif yang melampaui dimensi lahan tetap menghasilkan kapasitas 0', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 100, widthCm: 100),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        edgeMarginCm: 60,
      );

      expect(result.layoutColumns, 0);
      expect(result.layoutRows, 0);
      expect(result.estimatedPlantCapacity, 0);
      expect(result.warnings, isNotEmpty);
    });

    test('dimensi tidak habis dibagi pada margin 0 dibulatkan ke bawah', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 240, widthCm: 140),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
      );

      expect(result.layoutColumns, 4);
      expect(result.layoutRows, 2);
      expect(result.estimatedPlantCapacity, 8);
    });
  });

  group('Perhitungan kapasitas polybag (seragam dan dua sumbu)', () {
    test('menghitung jumlah wadah pada 300x200 cm, wadah 30x30 cm, celah 10 cm (margin 0 dan 10)', () {
      final noMargin = service.calculatePolybagCapacity(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        containerLengthCm: 30,
        containerWidthCm: 30,
        gapBetweenContainersCm: 10,
      );
      expect(noMargin.layoutColumns, 7);
      expect(noMargin.layoutRows, 5);
      expect(noMargin.containerCount, 35);
      expect(noMargin.estimatedPlantCapacity, 35);

      final withMargin = service.calculatePolybagCapacity(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        containerLengthCm: 30,
        containerWidthCm: 30,
        gapBetweenContainersCm: 10,
        edgeMarginCm: 10,
      );
      expect(withMargin.layoutColumns, 7);
      expect(withMargin.layoutRows, 4);
      expect(withMargin.containerCount, 28);
      expect(withMargin.estimatedPlantCapacity, 28);
      expect(
        withMargin.assumptions.any(
          (a) => a.contains('setelah terisi media tanam'),
        ),
        isTrue,
      );
    });

    test('mendukung celah polybag dua sumbu (columnGapCm dan rowGapCm terpisah)', () {
      // Lahan 300x200 cm, wadah 30x30 cm, columnGap 10 cm, rowGap 40 cm
      // Kolom: floor((300+10)/(30+10)) = 7
      // Baris: floor((200+40)/(30+40)) = floor(240/70) = 3 (3*30 + 2*40 = 170 <= 200)
      final result = service.calculatePolybagCapacity(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        containerLengthCm: 30,
        containerWidthCm: 30,
        columnGapCm: 10,
        rowGapCm: 40,
        plantsPerContainer: 2,
      );

      expect(result.layoutColumns, 7);
      expect(result.layoutRows, 3);
      expect(result.containerCount, 21);
      expect(result.estimatedPlantCapacity, 42);
      expect(
        result.formulas.any((f) => f.contains('30 + 40')),
        isTrue,
      );
    });

    test('fallback ke gapBetweenContainersCm bila hanya satu sumbu diisi', () {
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Polibag Fallback Celah',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          containerLengthCm: 30,
          containerWidthCm: 30,
          gapBetweenContainersCm: 10,
          rowGapCm: 40,
        ),
      );

      // columnGap fallback ke 10 -> 7 kolom; rowGap 40 -> 3 baris
      expect(result.layoutColumns, 7);
      expect(result.layoutRows, 3);
      expect(result.containerCount, 21);
    });

    test('menghitung tepat 1 wadah jika dimensi lahan sama dengan dimensi wadah', () {
      final result = service.calculatePolybagCapacity(
        dimensions: const SpaceDimensions(lengthCm: 30, widthCm: 30),
        containerLengthCm: 30,
        containerWidthCm: 30,
        gapBetweenContainersCm: 10,
      );

      expect(result.layoutColumns, 1);
      expect(result.layoutRows, 1);
      expect(result.containerCount, 1);
      expect(result.estimatedPlantCapacity, 1);
    });
  });

  group('Perencanaan bedengan (konsistensi baris, orientasi, parit tepi luar)', () {
    test('konsistensi penuh antara rowsPerBed otomatis dan eksplisit pada margin 0 maupun positif', () {
      // Kasus 1: margin bedengan 15 cm pada bedengan 100x300 cm, jarak 50x50 cm
      // Lebar bersih = 70 cm -> Opsi A: floor(70/50)+1 = 2 baris
      // Panjang bersih = 270 cm -> Opsi A: floor(270/50)+1 = 6 tanaman/baris
      final autoMargin = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        bedEdgeMarginCm: 15,
      );
      final explicitMargin = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        bedEdgeMarginCm: 15,
        rowsPerBed: 2,
      );

      expect(autoMargin.rowsPerBed, 2);
      expect(explicitMargin.rowsPerBed, 2);
      expect(autoMargin.plantsPerRowInBed, 6);
      expect(explicitMargin.plantsPerRowInBed, 6);
      expect(autoMargin.estimatedPlantCapacity, 12);
      expect(explicitMargin.estimatedPlantCapacity, 12);

      // Kasus 2: margin bedengan 0 cm pada bedengan 100x300 cm, jarak 50x50 cm -> maks 2 baris
      final autoZero = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
      );
      final explicitZeroTooMany = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        rowsPerBed: 3,
      );

      expect(autoZero.rowsPerBed, 2);
      expect(explicitZeroTooMany.rowsPerBed, 0);
      expect(explicitZeroTooMany.estimatedPlantCapacity, 0);
      expect(explicitZeroTooMany.warnings, isNotEmpty);
    });

    test('validasi rowsPerBed == 1 mengikuti geometri sebenarnya pada margin 0 dan positif', () {
      // Margin 50 cm pada lebar 100 cm -> 1 titik tepat di tengah (sisa 0 cm >= 0) -> valid!
      final exactCenter = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        bedEdgeMarginCm: 50,
        rowsPerBed: 1,
      );
      expect(exactCenter.bedCount, 1);
      expect(exactCenter.rowsPerBed, 1);
      expect(exactCenter.plantsPerRowInBed, 5); // floor((300-100)/50)+1 = 5
      expect(exactCenter.estimatedPlantCapacity, 5);

      // Margin 55 cm pada lebar 100 cm -> 2*55 = 110 > 100 -> tidak valid (0 baris)
      final marginOverflow = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        bedEdgeMarginCm: 55,
        rowsPerBed: 1,
      );
      expect(marginOverflow.rowsPerBed, 0);
      expect(marginOverflow.estimatedPlantCapacity, 0);
      expect(marginOverflow.warnings, isNotEmpty);

      // Margin 0 cm, lebar bedengan 40 cm < rowSpacing 50 cm -> 0 baris (model sel)
      final cellTooNarrow = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 40,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        rowsPerBed: 1,
      );
      expect(cellTooNarrow.rowsPerBed, 0);
      expect(cellTooNarrow.estimatedPlantCapacity, 0);
    });

    test('mendukung kedua orientasi bedengan dan mode automatic memilih kapasitas terbesar', () {
      // Lahan 300x200 cm, bedeng 100 cm, parit 40 cm, jarak 50x50 cm:
      // alongLength -> 1 bedengan (100x300) = 12 tanaman
      // alongWidth  -> 2 bedengan (100x200) = 16 tanaman
      final alongLength = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        orientation: SpaceBedOrientation.alongLength,
      );
      final alongWidth = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        orientation: SpaceBedOrientation.alongWidth,
      );
      final automatic = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        orientation: SpaceBedOrientation.automatic,
      );

      expect(alongLength.bedOrientation, SpaceBedOrientation.alongLength);
      expect(alongLength.bedCount, 1);
      expect(alongLength.estimatedPlantCapacity, 12);

      expect(alongWidth.bedOrientation, SpaceBedOrientation.alongWidth);
      expect(alongWidth.bedCount, 2);
      expect(alongWidth.estimatedPlantCapacity, 16);

      expect(automatic.bedOrientation, SpaceBedOrientation.alongWidth);
      expect(automatic.bedCount, 2);
      expect(automatic.estimatedPlantCapacity, 16);
      expect(
        automatic.assumptions.any((a) => a.contains('Mode orientasi otomatis')),
        isTrue,
      );
    });

    test('parit tepi luar (includeOuterFurrows) aktif vs nonaktif dan tidak dihitung ganda dengan jalur akses', () {
      // Lahan 400x300 cm, bedeng 100 cm, parit 40 cm, akses 0 cm:
      // Nonaktif: 2 bedengan butuh 100+40+100 = 240 <= 300 -> 2 bedengan
      // Aktif: 2 bedengan + 3 parit = 320 > 300 -> hanya 1 bedengan (40+100+40 = 180 <= 300)
      final withoutOuter = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 300),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        includeOuterFurrows: false,
      );
      final withOuterNoAccess = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 300),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        includeOuterFurrows: true,
      );

      expect(withoutOuter.bedCount, 2);
      expect(withoutOuter.includeOuterFurrows, isFalse);
      expect(withOuterNoAccess.bedCount, 1);
      expect(withOuterNoAccess.includeOuterFurrows, isTrue);

      // Uji anti-hitung-ganda bersama accessPathWidthCm (50 cm >= parit 40 cm):
      // Lahan lebar 330 cm, akses 50 cm -> lebar efektif = 280 cm.
      // Sisi jalur akses tidak ditambah parit lagi (extra=0); sisi seberang +40 cm -> bentang blok = 240 cm.
      // 2 bedengan butuh 100 + 40 + 100 = 240 cm <= 240 cm (total 50 + 100 + 40 + 100 + 40 = 330 cm)!
      final withOuterAndAccess = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 330),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        accessPathWidthCm: 50,
        includeOuterFurrows: true,
      );
      expect(withOuterAndAccess.bedCount, 2);
      expect(withOuterAndAccess.estimatedPlantCapacity, 32);

      // Jika akses lebih sempit dari parit (akses 20 cm < parit 40 cm):
      // Lahan lebar 180 cm -> lebar efektif = 160 cm; extra sisi akses = 20 cm, sisi seberang = 40 cm -> alokasi 60 cm
      // Bentang blok = 100 cm -> pas 1 bedengan (total: 20+20 + 100 + 40 = 180 cm)!
      final withNarrowAccess = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 180),
        bedWidthCm: 100,
        furrowWidthCm: 40,
        rowSpacingCm: 50,
        plantSpacingCm: 50,
        accessPathWidthCm: 20,
        includeOuterFurrows: true,
      );
      expect(withNarrowAccess.bedCount, 1);
    });
  });

  group('Validasi input nol, negatif, dan tidak valid', () {
    test('menolak panjang atau lebar nol dan negatif', () {
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(lengthCm: 0, widthCm: 200),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(lengthCm: 200, widthCm: -10),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
    });

    test('menolak NaN, Infinity, dan dimensi di luar batas wajar', () {
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(
            lengthCm: double.nan,
            widthCm: 200,
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(
            lengthCm: double.infinity,
            widthCm: 200,
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(lengthCm: 5, widthCm: 200),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(lengthCm: 200000, widthCm: 200),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
    });

    test('menolak margin negatif, jarak tanam tidak valid, dan celah/wadah tidak valid', () {
      expect(
        () => service.calculateLandArea(
          dimensions: const SpaceDimensions(lengthCm: 200, widthCm: 200),
          edgeMarginCm: -5,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculatePlantingCapacity(
          dimensions: const SpaceDimensions(lengthCm: 200, widthCm: 200),
          rowSpacingCm: 0,
          plantSpacingCm: 40,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculatePolybagCapacity(
          dimensions: const SpaceDimensions(lengthCm: 200, widthCm: 200),
          containerLengthCm: 30,
          containerWidthCm: 30,
          rowGapCm: -2,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculatePolybagCapacity(
          dimensions: const SpaceDimensions(lengthCm: 200, widthCm: 200),
          containerLengthCm: 30,
          containerWidthCm: 30,
          plantsPerContainer: 0,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculateBedPlan(
          dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 300),
          bedWidthCm: 100,
          furrowWidthCm: -10,
          rowSpacingCm: 50,
          plantSpacingCm: 40,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
    });

    test('menolak calculatePlan jika parameter wajib hilang atau metode rak belum tervalidasi', () {
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Bedengan Tanpa Parameter',
            cropId: SpaceCropId.terongUngu,
            method: SpaceCultivationMethod.bedengan,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 300),
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Kentang di Rak',
            cropId: SpaceCropId.kentangKonsumsi,
            method: SpaceCultivationMethod.rakVertical,
            dimensions: SpaceDimensions(lengthCm: 200, widthCm: 100),
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak direkomendasikan'),
          ),
        ),
      );
    });
  });

  group('Kondisi lahan terlalu kecil & bedCount == 0', () {
    test('kapasitas tanaman bernilai 0 dengan peringatan bila lahan lebih kecil dari jarak tanam', () {
      final result = service.calculatePlantingCapacity(
        dimensions: const SpaceDimensions(lengthCm: 40, widthCm: 40),
        rowSpacingCm: 50,
        plantSpacingCm: 50,
      );

      expect(result.estimatedPlantCapacity, 0);
      expect(result.layoutRows, 0);
      expect(result.layoutColumns, 0);
      expect(result.warnings, isNotEmpty);
    });

    test('kapasitas polybag bernilai 0 bila lebar efektif lebih kecil dari diameter wadah', () {
      final result = service.calculatePolybagCapacity(
        dimensions: const SpaceDimensions(lengthCm: 100, widthCm: 25),
        containerLengthCm: 30,
        containerWidthCm: 30,
        gapBetweenContainersCm: 10,
      );

      expect(result.containerCount, 0);
      expect(result.layoutRows, 0);
      expect(result.layoutColumns, 0);
      expect(result.estimatedPlantCapacity, 0);
      expect(result.warnings, isNotEmpty);
    });

    test('ketika bedCount == 0, seluruh field turunan dinolkan', () {
      final result = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 500, widthCm: 100),
        bedWidthCm: 120,
        furrowWidthCm: 50,
        rowSpacingCm: 60,
        plantSpacingCm: 40,
      );

      expect(result.bedCount, 0);
      expect(result.rowsPerBed, 0);
      expect(result.plantsPerRowInBed, 0);
      expect(result.plantsPerBed, 0);
      expect(result.layoutRows, 0);
      expect(result.layoutColumns, 0);
      expect(result.estimatedPlantCapacity, 0);
      expect(result.warnings, isNotEmpty);
    });

    test('kapasitas bedengan 0 tanaman bila panjang bedengan lebih kecil dari jarak tanam', () {
      final result = service.calculateBedPlan(
        dimensions: const SpaceDimensions(lengthCm: 30, widthCm: 150),
        bedWidthCm: 120,
        furrowWidthCm: 50,
        rowSpacingCm: 60,
        plantSpacingCm: 40,
      );

      expect(result.bedCount, 1);
      expect(result.plantsPerRowInBed, 0);
      expect(result.plantsPerBed, 0);
      expect(result.layoutRows, 0);
      expect(result.layoutColumns, 0);
      expect(result.estimatedPlantCapacity, 0);
      expect(result.warnings, isNotEmpty);
    });
  });

  group('Kompatibilitas JSON & isolasi katalog agronomi', () {
    test('serialisasi dan deserialisasi data baru serta kompatibilitas JSON lama', () {
      final record = service.createPlanRecord(
        const SpacePlanRequest(
          title: 'Rencana Bedengan Otomatis',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          bedWidthCm: 100,
          furrowWidthCm: 40,
          rowSpacingCm: 50,
          plantSpacingCm: 50,
          bedOrientation: SpaceBedOrientation.automatic,
          includeOuterFurrows: false,
        ),
        id: 'plan-auto-1',
        createdAt: DateTime(2026, 11, 30),
      );

      final restored = SpacePlanRecord.fromJson(record.toJson());
      expect(restored.id, 'plan-auto-1');
      expect(restored.result?.bedOrientation, SpaceBedOrientation.alongWidth);
      expect(restored.result?.includeOuterFurrows, isFalse);
      expect(restored.result?.estimatedPlantCapacity, 16);

      // Simulasi JSON lama dari Tahap 1/2 tanpa field bedOrientation & includeOuterFurrows
      final legacyJson = <String, dynamic>{
        'id': 'legacy-1',
        'title': 'Catatan Lama',
        'cropId': 'cabaiMerahBesar',
        'method': 'polybag',
        'dimensions': {'lengthCm': 200, 'widthCm': 150},
        'createdAt': '2026-11-30T10:00:00.000',
        'result': {
          'estimatedPlantCapacity': 12,
          'containerCount': 12,
          'layoutRows': 3,
          'layoutColumns': 4,
          'capacityStatus': 'belumTervalidasi',
          'yieldStatus': 'belumTervalidasi',
        },
        'note': 'Data lama',
      };

      final parsedLegacy = SpacePlanRecord.fromJson(legacyJson);
      expect(parsedLegacy.id, 'legacy-1');
      expect(parsedLegacy.result?.estimatedPlantCapacity, 12);
      expect(parsedLegacy.result?.bedOrientation, isNull);
      expect(parsedLegacy.result?.includeOuterFurrows, isNull);
      expect(parsedLegacy.result?.formulas, isEmpty);
      expect(parsedLegacy.result?.assumptions, isEmpty);
    });

    test('integritas katalog agronomi teraudit (ID, status, sumber, nullability)', () {
      final specs = SpaceAgronomyCatalog.specs;

      // 1. Katalog tidak kosong.
      expect(specs, isNotEmpty);

      // 2. Seluruh ID spesifikasi terisi dan unik.
      final ids = <String>{};
      for (final spec in specs) {
        final id = spec.id?.trim() ?? '';
        expect(id, isNotEmpty, reason: 'Setiap spesifikasi wajib memiliki ID.');
        expect(ids.add(id), isTrue, reason: 'ID spesifikasi harus unik: $id');

        // 3. Setiap spesifikasi memiliki cropId, method, dan overallStatus valid.
        expect(SpaceCropId.values.contains(spec.cropId), isTrue);
        expect(SpaceCultivationMethod.values.contains(spec.method), isTrue);
        expect(SpaceValidationStatus.values.contains(spec.overallStatus), isTrue);

        if (!spec.isRecommended) {
          // 6. Spesifikasi isRecommended: false harus konsisten tidakDirekomendasikan.
          expect(
            spec.overallStatus,
            SpaceValidationStatus.tidakDirekomendasikan,
            reason: 'Entri $id tidak direkomendasikan namun status bertentangan.',
          );
          expect(
            spec.agronomicNote?.trim(),
            isNotEmpty,
            reason: 'Entri tidak direkomendasikan $id wajib memiliki catatan alasan.',
          );
          expect(spec.yieldRange, isNull);
        } else {
          // 4. Setiap spesifikasi berdata memiliki sumber yang dapat diidentifikasi.
          expect(
            spec.sources,
            isNotEmpty,
            reason: 'Entri $id wajib mencantumkan sumber rujukan.',
          );
          for (final source in spec.sources) {
            expect(source.authors.trim(), isNotEmpty);
            expect(source.year, greaterThan(1900));
            expect(source.title.trim(), isNotEmpty);
            expect(source.publication.trim(), isNotEmpty);
            expect(source.pageOrTable.trim(), isNotEmpty);
            final hasIdentifier =
                (source.doi?.trim().isNotEmpty ?? false) ||
                (source.url?.trim().isNotEmpty ?? false) ||
                (source.doiOrUrl?.trim().isNotEmpty ?? false);
            expect(
              hasIdentifier,
              isTrue,
              reason: 'Sumber pada $id wajib memiliki DOI atau URL.',
            );
          }

          final yieldRange = spec.yieldRange;
          if (yieldRange != null && yieldRange.hasMeasuredYield) {
            expect(
              yieldRange.sources,
              isNotEmpty,
              reason: 'Data hasil panen pada $id wajib memiliki sumber.',
            );
          }
        }
      }

      // 5. Data numerik yang tidak tersedia tetap diperbolehkan bernilai null.
      final hasNullableNumericGap = specs.any(
        (spec) =>
            spec.isRecommended &&
            (spec.rowSpacingCm == null ||
                spec.containerLengthCm == null ||
                spec.yieldRange == null),
      );
      expect(hasNullableNumericGap, isTrue);
    });

    test('pencarian katalog findSpecs, findSpec, resolveSpec, dan findById', () {
      // 7. Kombinasi multi-penelitian dikembalikan lengkap oleh findSpecs().
      final terongBedengan = SpaceAgronomyCatalog.findSpecs(
        SpaceCropId.terongUngu,
        SpaceCultivationMethod.bedengan,
      );
      expect(terongBedengan.length, greaterThanOrEqualTo(2));
      expect(
        terongBedengan.every(
          (s) =>
              s.cropId == SpaceCropId.terongUngu &&
              s.method == SpaceCultivationMethod.bedengan,
        ),
        isTrue,
      );

      final kentangBedengan = SpaceAgronomyCatalog.findSpecs(
        SpaceCropId.kentangKonsumsi,
        SpaceCultivationMethod.bedengan,
      );
      expect(kentangBedengan.length, greaterThanOrEqualTo(2));

      final paprikaGh = SpaceAgronomyCatalog.findSpecs(
        SpaceCropId.paprika,
        SpaceCultivationMethod.greenhouseSubstrat,
      );
      expect(paprikaGh.length, greaterThanOrEqualTo(2));

      // 8. findSpec() dan resolveSpec() tetap kompatibel dan mengembalikan kecocokan.
      final firstCabaiBedengan = SpaceAgronomyCatalog.findSpec(
        SpaceCropId.cabaiMerahBesar,
        SpaceCultivationMethod.bedengan,
      );
      final resolvedCabaiBedengan = service.resolveSpec(
        SpaceCropId.cabaiMerahBesar,
        SpaceCultivationMethod.bedengan,
      );
      expect(firstCabaiBedengan, isNotNull);
      expect(resolvedCabaiBedengan?.id, firstCabaiBedengan?.id);
      expect(firstCabaiBedengan?.cropId, SpaceCropId.cabaiMerahBesar);
      expect(firstCabaiBedengan?.method, SpaceCultivationMethod.bedengan);

      // Kombinasi tanpa data teraudit tetap mengembalikan null.
      expect(
        SpaceAgronomyCatalog.findSpec(
          SpaceCropId.paprika,
          SpaceCultivationMethod.bedengan,
        ),
        isNull,
      );

      // 9. findById() menemukan spesifikasi valid dan mengembalikan null bila tidak ada.
      final atlantik = SpaceAgronomyCatalog.findById(
        'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
      );
      expect(atlantik, isNotNull);
      expect(atlantik?.cropId, SpaceCropId.kentangKonsumsi);
      expect(atlantik?.method, SpaceCultivationMethod.bedengan);

      expect(
        SpaceAgronomyCatalog.findById('id_tidak_terdaftar_solaspace'),
        isNull,
      );
    });
  });

  group('Tahap 3B-3.3A: Integrasi resolusi spesifikasi, kebijakan, dan geometri', () {
    test('memilih spesifikasi valid via specId dan menghasilkan kapasitas tervalidasi langsung', () {
      // Maftuah & Hayati (2019): bedWidth 120, furrow 30, rowSpacing 50, plantSpacing 40, rowsPerBed 2.
      // Lahan 400 x 270 cm (alongLength):
      // bedCount = floor((270 + 30) / (120 + 30)) = 2 bedengan
      // plantsPerRowInBed = floor(400 / 40) = 10 -> 2 rows * 10 = 20/bedeng -> 40 tanaman.
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Cabai Merah Gambut Maftuah',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
      );

      expect(result.specId, 'cabai_merah_besar_bedengan_maftuah_2019');
      expect(result.bedCount, 2);
      expect(result.rowsPerBed, 2);
      expect(result.plantsPerRowInBed, 10);
      expect(result.estimatedPlantCapacity, 40);
      expect(result.capacityStatus, SpaceValidationStatus.tervalidasiLangsung);
      // Maftuah (2019) hanya menyediakan ton/ha (4,5-9,8 ton/ha, 12x panen), tanpa g/tanaman.
      expect(result.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(result.estimatedYieldMinGram, isNull);
      expect(result.estimatedYieldRefGram, isNull);
      expect(result.estimatedYieldMaxGram, isNull);
      expect(result.yieldBasis, SpaceYieldBasis.areaTonPerHa);
      expect(result.studyYieldMinTonPerHa, 4.5);
      expect(result.studyYieldMaxTonPerHa, 9.8);
      expect(result.yieldIsFullCycle, isTrue);
      expect(result.yieldHarvestCount, 12);
      expect(result.studyContextSnapshot?.variety, 'Hot Chilli');
      expect(
        result.studyContextSnapshot?.environment,
        SpaceGrowingEnvironment.openField,
      );
      expect(result.sourceSnapshots, isNotEmpty);
      expect(
        result.parameterProvenances.every(
          (p) => p.origin == SpaceParameterOrigin.catalogStudy,
        ),
        isTrue,
      );
    });

    test('menolak specId kosong, tidak ditemukan, atau tidak cocok cropId/method/environment', () {
      // 1. specId kosong
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Spec Kosong',
            cropId: SpaceCropId.cabaiMerahBesar,
            method: SpaceCultivationMethod.bedengan,
            dimensions: SpaceDimensions(lengthCm: 400, widthCm: 300),
            specId: '   ',
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // 2. specId tidak ditemukan
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Spec Tidak Ada',
            cropId: SpaceCropId.cabaiMerahBesar,
            method: SpaceCultivationMethod.bedengan,
            dimensions: SpaceDimensions(lengthCm: 400, widthCm: 300),
            specId: 'spec_fiktif_999',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak ditemukan'),
          ),
        ),
      );

      // 3. Ketidakcocokan cropId
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Crop Tidak Cocok',
            cropId: SpaceCropId.terongUngu,
            method: SpaceCultivationMethod.bedengan,
            dimensions: SpaceDimensions(lengthCm: 400, widthCm: 300),
            specId: 'cabai_merah_besar_bedengan_maftuah_2019',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak cocok dengan komoditas'),
          ),
        ),
      );

      // 4. Ketidakcocokan method
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Method Tidak Cocok',
            cropId: SpaceCropId.cabaiMerahBesar,
            method: SpaceCultivationMethod.polybag,
            dimensions: SpaceDimensions(lengthCm: 400, widthCm: 300),
            specId: 'cabai_merah_besar_bedengan_maftuah_2019',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak cocok dengan metode'),
          ),
        ),
      );

      // 5. Ketidakcocokan environment (cabai rawit polibag screenhouse diminta untuk openField)
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Environment Tidak Cocok',
            cropId: SpaceCropId.cabaiRawit,
            method: SpaceCultivationMethod.polybag,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            specId: 'cabai_rawit_polybag_screenhouse_marliah_2022',
            environment: SpaceGrowingEnvironment.openField,
            containerLengthCm: 25,
            containerWidthCm: 25,
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak cocok dengan konteks penelitian'),
          ),
        ),
      );

      // 6. Ketidakcocokan environment pada paprika (screenhouse spec diminta untuk greenhouse)
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Paprika Environment Tidak Cocok',
            cropId: SpaceCropId.paprika,
            method: SpaceCultivationMethod.greenhouseSubstrat,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            specId: 'paprika_screenhouse_substrat_supriatna_2021',
            environment: SpaceGrowingEnvironment.greenhouse,
            columnGapCm: 10,
            rowGapCm: 40,
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak cocok dengan konteks penelitian'),
          ),
        ),
      );
    });

    test('mode manual murni (specId null) tidak memilih studi otomatis dan mencatat provenance manual', () {
      final record = service.createPlanRecord(
        const SpacePlanRequest(
          title: 'Bedengan Manual Cabai',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          bedWidthCm: 100,
          furrowWidthCm: 40,
          rowSpacingCm: 50,
          plantSpacingCm: 50,
        ),
        id: 'manual-bed-1',
        createdAt: DateTime(2026, 11, 30),
      );

      final result = record.result!;
      expect(record.specId, isNull);
      expect(result.specId, isNull);
      expect(result.studyContextSnapshot, isNull);
      expect(result.sourceSnapshots, isEmpty);
      expect(result.parameterValidationSnapshot, isNull);
      expect(result.capacityStatus, SpaceValidationStatus.belumTervalidasi);
      expect(result.parameterProvenances, isNotEmpty);
      expect(
        result.parameterProvenances.every(
          (p) => p.origin == SpaceParameterOrigin.manualInput,
        ),
        isTrue,
      );
      expect(
        result.assumptions.any((a) => a.contains('Mode manual murni')),
        isTrue,
      );
    });

    test('pelengkapan parameter manual tanpa mencampur studi lain dan menolak parameter wajib kosong', () {
      // Hamdani (2016) Kentang Atlantik memiliki bedWidth 120, rowSpacing 60,
      // plantSpacing 40, rowsPerBed 2, tetapi furrowWidthCm == null.
      // Planner dilarang mengambil furrowWidthCm 50 cm dari Afrilia (2023).
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Kentang Atlantik Tanpa Parit',
            cropId: SpaceCropId.kentangKonsumsi,
            method: SpaceCultivationMethod.bedengan,
            dimensions: SpaceDimensions(lengthCm: 400, widthCm: 300),
            specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('furrowWidthCm'),
          ),
        ),
      );

      // Lengkapi furrowWidthCm secara manual -> tidak bercampur studi lain, status tervalidasiParsial.
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Kentang Atlantik Parit Manual',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
      );

      // 280 cm muat 2 bedengan (120 + 40 + 120 = 280), panjang 400 / 40 = 10 tan/baris * 2 baris = 20/bedeng -> 40 tan
      expect(result.bedCount, 2);
      expect(result.rowsPerBed, 2);
      expect(result.plantsPerRowInBed, 10);
      expect(result.estimatedPlantCapacity, 40);
      expect(result.capacityStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(result.hasManualParameters, isTrue);

      final furrowProv = result.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'furrowWidthCm',
      );
      expect(furrowProv.origin, SpaceParameterOrigin.manualInput);
      expect(furrowProv.validationStatus, SpaceValidationStatus.belumTervalidasi);

      final bedProv = result.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'bedWidthCm',
      );
      expect(bedProv.origin, SpaceParameterOrigin.catalogStudy);
      expect(
        bedProv.validationStatus,
        SpaceValidationStatus.tervalidasiLangsung,
      );

      // Rismayanti (2024) hanya punya label polibag lipat 40x50 cm (bukan alas terisi):
      // wajib menolak jika tidak ada input dimensi alas terisi atau jarak tanam.
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Cabai Polibag Lipat Tanpa Dimensi Terisi',
            cropId: SpaceCropId.cabaiMerahBesar,
            method: SpaceCultivationMethod.polybag,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            specId: 'cabai_merah_besar_polybag_rismayanti_2024',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('containerLengthCm'),
              contains('40 × 50 cm'),
            ),
          ),
        ),
      );
    });

    test('menolak metode tidak direkomendasikan dari kebijakan katalog termasuk Paprika lahan terbuka', () {
      // Terong rakVertical ditolak kebijakan katalog
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Terong di Rak',
            cropId: SpaceCropId.terongUngu,
            method: SpaceCultivationMethod.rakVertical,
            dimensions: SpaceDimensions(lengthCm: 200, widthCm: 100),
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('tidak direkomendasikan'),
          ),
        ),
      );

      // Paprika bedengan, polybag, rakVertical ditolak meskipun mode manual
      for (final blockedMethod in const [
        SpaceCultivationMethod.bedengan,
        SpaceCultivationMethod.polybag,
        SpaceCultivationMethod.rakVertical,
      ]) {
        expect(
          () => service.calculatePlan(
            SpacePlanRequest(
              title: 'Paprika ${blockedMethod.name}',
              cropId: SpaceCropId.paprika,
              method: blockedMethod,
              dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
              bedWidthCm: 100,
              furrowWidthCm: 40,
              rowSpacingCm: 50,
              plantSpacingCm: 50,
              containerLengthCm: 30,
              containerWidthCm: 30,
            ),
          ),
          throwsA(
            isA<SpaceValidationException>().having(
              (e) => e.message,
              'message',
              contains('tidak direkomendasikan'),
            ),
          ),
        );
      }

      // Paprika greenhouseSubstrat dengan environment openField ditolak (manual maupun specId)
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Paprika Open Field Manual',
            cropId: SpaceCropId.paprika,
            method: SpaceCultivationMethod.greenhouseSubstrat,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            environment: SpaceGrowingEnvironment.openField,
            containerLengthCm: 30,
            containerWidthCm: 30,
            columnGapCm: 10,
            rowGapCm: 40,
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('lahan terbuka'),
          ),
        ),
      );

      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Paprika Open Field Dengan Spec',
            cropId: SpaceCropId.paprika,
            method: SpaceCultivationMethod.greenhouseSubstrat,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            specId: 'paprika_screenhouse_substrat_supriatna_2021',
            environment: SpaceGrowingEnvironment.openField,
            columnGapCm: 10,
            rowGapCm: 40,
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // Paprika manual tanpa environment tidak boleh lolos sebagai rekomendasi (capacityStatus belumTervalidasi + warning)
      final manualPaprikaNoEnv = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika Manual Tanpa Lingkungan',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          containerLengthCm: 30,
          containerWidthCm: 30,
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );
      expect(manualPaprikaNoEnv.specId, isNull);
      expect(
        manualPaprikaNoEnv.capacityStatus,
        SpaceValidationStatus.belumTervalidasi,
      );
      expect(
        manualPaprikaNoEnv.warnings.any(
          (w) => w.contains('bukan rekomendasi agronomi'),
        ),
        isTrue,
      );
    });

    test('kasus Paprika Supriatna 2021: wajib celah manual, 2 tanaman/wadah, konteks screenhouse otomatis', () {
      // Tanpa columnGapCm & rowGapCm harus ditolak (tidak boleh derivasi otomatis 10x40 cm).
      expect(
        () => service.calculatePlan(
          const SpacePlanRequest(
            title: 'Paprika Tanpa Celah Manual',
            cropId: SpaceCropId.paprika,
            method: SpaceCultivationMethod.greenhouseSubstrat,
            dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
            specId: 'paprika_screenhouse_substrat_supriatna_2021',
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('columnGapCm'),
              contains('rowGapCm'),
              contains('40 cm × 70 cm'),
            ),
          ),
        ),
      );

      // Dengan columnGapCm & rowGapCm manual, tanpa environment eksplisit -> memakai screenhouse dari studi,
      // plantsPerContainer = 2 dari spesifikasi, 21 wadah -> 42 tanaman, status tervalidasiParsial.
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika Screenhouse Supriatna',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );

      expect(result.specId, 'paprika_screenhouse_substrat_supriatna_2021');
      expect(
        result.studyContextSnapshot?.environment,
        SpaceGrowingEnvironment.screenhouse,
      );
      expect(result.layoutColumns, 7);
      expect(result.layoutRows, 3);
      expect(result.containerCount, 21);
      expect(result.estimatedPlantCapacity, 42);
      expect(result.capacityStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(
        result.agronomicNotes.any((n) => n.contains('40 cm × 70 cm')),
        isTrue,
      );
      expect(
        result.assumptions.any((a) => a.contains('Rumah Kasa (Screenhouse)')),
        isTrue,
      );

      final colGapProv = result.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'columnGapCm',
      );
      final rowGapProv = result.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'rowGapCm',
      );
      final plantsPerContProv = result.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'plantsPerContainer',
      );
      expect(colGapProv.origin, SpaceParameterOrigin.manualInput);
      expect(rowGapProv.origin, SpaceParameterOrigin.manualInput);
      expect(plantsPerContProv.origin, SpaceParameterOrigin.catalogStudy);
      expect(plantsPerContProv.valueSummary, '2 tanaman/wadah');
    });

    test('jalur jarak tanam dengan plantsPerContainer > 1 menjaga konsistensi wadah dan tanaman', () {
      // Lahan 300 x 200 cm, jarak 50 x 50 cm -> 24 titik wadah * 2 tanaman/wadah = 48 tanaman.
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Greenhouse Substrat Jalur Jarak Tanam 2 Tanaman',
          cropId: SpaceCropId.tomatDeterminate,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          rowSpacingCm: 50,
          plantSpacingCm: 50,
          plantsPerContainer: 2,
        ),
      );

      expect(result.layoutColumns, 6);
      expect(result.layoutRows, 4);
      expect(result.containerCount, 24);
      expect(result.estimatedPlantCapacity, 48);
      expect(result.capacityStatus, SpaceValidationStatus.belumTervalidasi);
      expect(
        result.formulas.any((f) => f.contains('24 wadah × 2 tanaman/wadah = 48')),
        isTrue,
      );
    });

    test('provenance membedakan catalogStudy, manualOverride, dan input sama dengan studi serta audit trail round-trip JSON', () {
      // Input eksplisit sama dengan nilai studi -> tetap catalogStudy & tervalidasiLangsung.
      final sameAsStudy = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Sama Dengan Studi Maftuah',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
          furrowWidthCm: 30,
        ),
      );
      final sameFurrowProv = sameAsStudy.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'furrowWidthCm',
      );
      expect(sameFurrowProv.origin, SpaceParameterOrigin.catalogStudy);
      expect(
        sameAsStudy.capacityStatus,
        SpaceValidationStatus.tervalidasiLangsung,
      );

      // Override manual berbeda dari nilai studi -> manualOverride & tervalidasiParsial.
      final overriddenRecord = service.createPlanRecord(
        const SpacePlanRequest(
          title: 'Override Parit Maftuah',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
          furrowWidthCm: 40,
        ),
        id: 'audit-override-1',
        createdAt: DateTime(2026, 11, 30, 12, 0),
      );

      final overridden = overriddenRecord.result!;
      expect(overriddenRecord.specId, 'cabai_merah_besar_bedengan_maftuah_2019');
      expect(overridden.specId, 'cabai_merah_besar_bedengan_maftuah_2019');
      expect(overridden.capacityStatus, SpaceValidationStatus.tervalidasiParsial);

      final overrideProv = overridden.parameterProvenances.firstWhere(
        (p) => p.parameterKey == 'furrowWidthCm',
      );
      expect(overrideProv.origin, SpaceParameterOrigin.manualOverride);
      expect(overrideProv.validationStatus, SpaceValidationStatus.belumTervalidasi);
      expect(overrideProv.note, contains('30 cm'));

      // Round-trip JSON penuh untuk SpacePlanRecord & SpacePlanResult audit trail.
      final restored = SpacePlanRecord.fromJson(overriddenRecord.toJson());
      expect(restored.specId, 'cabai_merah_besar_bedengan_maftuah_2019');
      expect(restored.result?.specId, 'cabai_merah_besar_bedengan_maftuah_2019');
      expect(restored.result?.studyContextSnapshot?.variety, 'Hot Chilli');
      expect(
        restored.result?.studyContextSnapshot?.location,
        'Palangkaraya, Kalimantan Tengah',
      );
      expect(restored.result?.sourceSnapshots.length, 1);
      expect(
        restored.result?.sourceSnapshots.first.doi,
        '10.29244/jhi.10.2.102-111',
      );
      expect(
        restored.result?.sourceSnapshots.first.sourceType,
        SpaceSourceType.primaryExperiment,
      );
      expect(
        restored.result?.parameterValidationSnapshot?.spacingStatus,
        SpaceValidationStatus.tervalidasiLangsung,
      );
      expect(restored.result?.parameterProvenances.length, 5);
      expect(restored.result?.estimatedYieldMinGram, isNull);
      expect(restored.result?.yieldBasis, SpaceYieldBasis.areaTonPerHa);
      expect(restored.result?.studyYieldMinTonPerHa, 4.5);
      expect(restored.result?.studyYieldMaxTonPerHa, 9.8);

      // Studi tanpa parameter geometri (Daryanto 2020) yang seluruh geometrinya diisi manual -> belumTervalidasi.
      final allManualOnSpec = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Tomat Determinate GH Manual Geometri',
          cropId: SpaceCropId.tomatDeterminate,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'tomat_determinate_gh_daryanto_2020',
          containerLengthCm: 30,
          containerWidthCm: 30,
          gapBetweenContainersCm: 10,
        ),
      );
      expect(allManualOnSpec.specId, 'tomat_determinate_gh_daryanto_2020');
      expect(
        allManualOnSpec.capacityStatus,
        SpaceValidationStatus.belumTervalidasi,
      );
    });
  });

  group('Tahap 3B-3.3B: Yield Guard dan estimasi hasil panen deterministik', () {
    test('hasil satu siklus penuh dengan rentang min/ref/max (Kentang Atlantik Hamdani 2016)', () {
      // Hamdani (2016): bedWidth 120, rowSpacing 60, plantSpacing 40, rowsPerBed 2, furrow manual 40.
      // Lahan 400 x 280 cm -> 2 bedengan x 2 baris x 10 tan/baris = 40 tanaman.
      // Yield per tanaman: min 450.8 g, ref 608.0 g, max 702.1 g (1 siklus penuh, 1x panen, tervalidasiLangsung).
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Kentang Atlantik Yield Penuh',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
      );

      expect(result.estimatedPlantCapacity, 40);
      expect(result.capacityStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(result.yieldStatus, SpaceValidationStatus.tervalidasiLangsung);
      expect(result.yieldBasis, SpaceYieldBasis.perPlantGram);
      expect(result.yieldIsFullCycle, isTrue);
      expect(result.yieldHarvestCount, 1);
      expect(result.yieldIsLowerBoundOnly, isFalse);
      expect(result.estimatedYieldMinGram, closeTo(40 * 450.8, 1e-6));
      expect(result.estimatedYieldRefGram, closeTo(40 * 608.0, 1e-6));
      expect(result.estimatedYieldMaxGram, closeTo(40 * 702.1, 1e-6));
      // Tidak mencampur yield per tanaman dengan snapshot ton/ha.
      expect(result.studyYieldMinTonPerHa, isNull);
      expect(result.studyYieldRefTonPerHa, isNull);
      expect(result.studyYieldMaxTonPerHa, isNull);
      expect(
        result.agronomicNotes.any((n) => n.contains('bersifat estimasi')),
        isTrue,
      );
    });

    test('hasil panen parsial dengan harvestCount menurunkan status yield maksimal tervalidasiParsial', () {
      // Rismayanti (2024): min 71.26, ref 163.74, max 169.16 g/tan (isFullCycle: false, harvestCount: 2).
      // Lahan 300 x 200 cm, wadah 25x25 cm, celah 5 cm -> 10 x 6 = 60 wadah = 60 tanaman.
      final rismayanti = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Cabai Polibag Panen Parsial Rismayanti',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'cabai_merah_besar_polybag_rismayanti_2024',
          containerLengthCm: 25,
          containerWidthCm: 25,
          gapBetweenContainersCm: 5,
        ),
      );

      expect(rismayanti.estimatedPlantCapacity, 60);
      expect(rismayanti.yieldBasis, SpaceYieldBasis.perPlantGram);
      expect(rismayanti.yieldIsFullCycle, isFalse);
      expect(rismayanti.yieldHarvestCount, 2);
      expect(rismayanti.yieldIsLowerBoundOnly, isFalse);
      expect(rismayanti.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(rismayanti.estimatedYieldMinGram, closeTo(60 * 71.26, 1e-6));
      expect(rismayanti.estimatedYieldRefGram, closeTo(60 * 163.74, 1e-6));
      expect(rismayanti.estimatedYieldMaxGram, closeTo(60 * 169.16, 1e-6));
      expect(
        rismayanti.warnings.any(
          (w) => w.contains('PANEN PARSIAL') && w.contains('bukan satu siklus penuh'),
        ),
        isTrue,
      );

      // Risnawati (2023) Terong Laguna: min 2072.91, ref null, max 2315.25 g/tan (isFullCycle: false, harvestCount: 4).
      // Pastikan nilai ref yang null tidak diisi asumsi dan harvestCount = 4 tidak digandakan.
      final risnawati = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Terong Laguna Panen Parsial Risnawati',
          cropId: SpaceCropId.terongUngu,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 320, widthCm: 200),
          specId: 'terong_ungu_bedengan_laguna_risnawati_2023',
          bedWidthCm: 160,
        ),
      );

      // 1 bedengan 160x320 cm, jarak 80x80 -> 2 baris x 4 tan/baris = 8 tanaman.
      expect(risnawati.estimatedPlantCapacity, 8);
      expect(risnawati.yieldIsFullCycle, isFalse);
      expect(risnawati.yieldHarvestCount, 4);
      expect(risnawati.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(risnawati.estimatedYieldMinGram, closeTo(8 * 2072.91, 1e-6));
      expect(risnawati.estimatedYieldRefGram, isNull);
      expect(risnawati.estimatedYieldMaxGram, closeTo(8 * 2315.25, 1e-6));
    });

    test('siklus panen tidak diketahui (isFullCycle == null) mempertahankan null dan memberi peringatan', () {
      // Nurshanti (2026) Terong Yupita: rowSpacing 70, plantSpacing 60;
      // yield min 653.43, ref 1343.46, max 1559.68 g/tan, isFullCycle == null.
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Terong Yupita Siklus Tidak Diketahui',
          cropId: SpaceCropId.terongUngu,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'terong_ungu_bedengan_yupita_nurshanti_2026',
          bedWidthCm: 140,
          furrowWidthCm: 40,
        ),
      );

      // 1 bedengan 140x300 cm, 70x60 cm -> 2 baris x 5 tan/baris = 10 tanaman.
      expect(result.estimatedPlantCapacity, 10);
      expect(result.yieldBasis, SpaceYieldBasis.perPlantGram);
      expect(result.yieldIsFullCycle, isNull);
      expect(result.yieldHarvestCount, isNull);
      expect(result.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(result.estimatedYieldMinGram, closeTo(10 * 653.43, 1e-6));
      expect(result.estimatedYieldRefGram, closeTo(10 * 1343.46, 1e-6));
      expect(result.estimatedYieldMaxGram, closeTo(10 * 1559.68, 1e-6));
      expect(
        result.warnings.any(
          (w) => w.contains('tidak menjelaskan secara lengkap apakah hasil tersebut mencakup satu siklus penuh'),
        ),
        isTrue,
      );
    });

    test('hasil batas bawah saja (Paprika Supriatna 2021) dan pemakaian estimatedPlantCapacity bukan containerCount', () {
      // Supriatna (2021): polibag Ø30 cm, 2 tanaman/wadah, minPerPlantGram: 2500.0, isLowerBoundOnly: true.
      // Lahan 300 x 200 cm, columnGap 10, rowGap 40 -> 21 wadah, 42 tanaman.
      // Estimasi batas bawah wajib 42 x 2500 = 105.000 g (BUKAN 21 x 2500 = 52.500 g).
      final result = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika Supriatna Batas Bawah',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );

      expect(result.containerCount, 21);
      expect(result.estimatedPlantCapacity, 42);
      expect(result.yieldBasis, SpaceYieldBasis.perPlantGram);
      expect(result.yieldIsLowerBoundOnly, isTrue);
      expect(result.yieldIsFullCycle, isNull);
      expect(result.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(result.estimatedYieldMinGram, closeTo(42 * 2500.0, 1e-6));
      expect(result.estimatedYieldRefGram, isNull);
      expect(result.estimatedYieldMaxGram, isNull);
      expect(
        result.warnings.any((w) => w.contains('batas bawah hasil observasi')),
        isTrue,
      );
      expect(
        result.formulas.any((f) => f.contains('42 tanaman × 2500')),
        isTrue,
      );
    });

    test('data hanya ton/ha (Maftuah 2019 & Susila 2020) menyimpan snapshot per ha tanpa konversi atau ekstrapolasi', () {
      // 1. Maftuah (2019): 4.5-9.8 ton/ha, isFullCycle: true, harvestCount: 12, capacityStatus tervalidasiLangsung.
      final maftuah = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Cabai Gambut Hanya Ton/Ha',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
      );

      expect(maftuah.capacityStatus, SpaceValidationStatus.tervalidasiLangsung);
      expect(maftuah.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(maftuah.yieldBasis, SpaceYieldBasis.areaTonPerHa);
      expect(maftuah.estimatedYieldMinGram, isNull);
      expect(maftuah.estimatedYieldRefGram, isNull);
      expect(maftuah.estimatedYieldMaxGram, isNull);
      expect(maftuah.studyYieldMinTonPerHa, 4.5);
      expect(maftuah.studyYieldRefTonPerHa, isNull);
      expect(maftuah.studyYieldMaxTonPerHa, 9.8);
      expect(maftuah.yieldIsFullCycle, isTrue);
      expect(maftuah.yieldHarvestCount, 12);
      expect(maftuah.yieldLimitationNote, contains('ton/hektare'));
      expect(maftuah.yieldLimitationNote, contains('tidak dikalikan dengan luas lahan pengguna'));

      // 2. Susila (2020): 0.92-3.46 ton/ha, isFullCycle: false, harvestCount: 8, validationStatus tervalidasiLangsung.
      // Tetap menghasilkan yieldStatus tervalidasiParsial + peringatan panen parsial.
      final susila = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Cabai Rawit Susila Parsial Ton/Ha',
          cropId: SpaceCropId.cabaiRawit,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 500, widthCm: 200),
          specId: 'cabai_rawit_bedengan_susila_2020',
          furrowWidthCm: 40,
        ),
      );

      expect(susila.yieldBasis, SpaceYieldBasis.areaTonPerHa);
      expect(susila.estimatedYieldMinGram, isNull);
      expect(susila.studyYieldMinTonPerHa, 0.92);
      expect(susila.studyYieldMaxTonPerHa, 3.46);
      expect(susila.yieldIsFullCycle, isFalse);
      expect(susila.yieldHarvestCount, 8);
      expect(susila.yieldStatus, SpaceValidationStatus.tervalidasiParsial);
      expect(
        susila.warnings.any((w) => w.contains('PANEN PARSIAL')),
        isTrue,
      );
    });

    test('data panen tidak tersedia tidak meminjam studi lain dan tidak mengikuti status capacity', () {
      // Afrilia (2023) Kentang Granola: 4 parameter bedengan lengkap -> capacityStatus tervalidasiLangsung,
      // tetapi yieldRange == null (tidak boleh mengambil yield dari Hamdani 2016!).
      final afrilia = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Kentang Granola Tanpa Yield',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 270),
          specId: 'kentang_konsumsi_bedengan_granola_afrilia_2023',
        ),
      );

      expect(afrilia.estimatedPlantCapacity, greaterThan(0));
      expect(afrilia.capacityStatus, SpaceValidationStatus.tervalidasiLangsung);
      expect(afrilia.yieldStatus, SpaceValidationStatus.belumTervalidasi);
      expect(afrilia.yieldBasis, SpaceYieldBasis.unavailable);
      expect(afrilia.estimatedYieldMinGram, isNull);
      expect(afrilia.estimatedYieldRefGram, isNull);
      expect(afrilia.estimatedYieldMaxGram, isNull);
      expect(afrilia.studyYieldMinTonPerHa, isNull);
      expect(afrilia.studyYieldRefTonPerHa, isNull);
      expect(afrilia.studyYieldMaxTonPerHa, isNull);

      // Dermawan (2019) Cabai Merah Polibag: yieldRange == null (tidak boleh mengambil yield Rismayanti 2024!).
      final dermawan = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Cabai Polibag Dermawan Tanpa Yield',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'cabai_merah_besar_polybag_dermawan_2019',
          containerLengthCm: 25,
          containerWidthCm: 25,
          gapBetweenContainersCm: 5,
        ),
      );

      expect(dermawan.estimatedPlantCapacity, 60);
      expect(dermawan.yieldBasis, SpaceYieldBasis.unavailable);
      expect(dermawan.yieldStatus, SpaceValidationStatus.belumTervalidasi);
      expect(dermawan.estimatedYieldMinGram, isNull);
      expect(dermawan.estimatedYieldRefGram, isNull);
      expect(dermawan.estimatedYieldMaxGram, isNull);
    });

    test('mode manual murni dan kapasitas 0 tidak menghasilkan estimasi hasil panen', () {
      // Mode manual murni meskipun katalog memiliki data Kentang Atlantik.
      final manual = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Kentang Manual Tanpa Spec',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          bedWidthCm: 120,
          furrowWidthCm: 40,
          rowSpacingCm: 60,
          plantSpacingCm: 40,
        ),
      );

      expect(manual.estimatedPlantCapacity, 40);
      expect(manual.specId, isNull);
      expect(manual.yieldBasis, SpaceYieldBasis.unavailable);
      expect(manual.yieldStatus, SpaceValidationStatus.belumTervalidasi);
      expect(manual.estimatedYieldMinGram, isNull);
      expect(manual.estimatedYieldRefGram, isNull);
      expect(manual.estimatedYieldMaxGram, isNull);
      expect(manual.studyYieldMinTonPerHa, isNull);

      // Lahan terlalu kecil (kapasitas == 0) meskipun specId memiliki yield valid.
      final zeroCapacity = service.calculatePlan(
        const SpacePlanRequest(
          title: 'Kentang Atlantik Lahan Terlalu Kecil',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 100, widthCm: 100),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
      );

      expect(zeroCapacity.estimatedPlantCapacity, 0);
      expect(zeroCapacity.yieldBasis, SpaceYieldBasis.unavailable);
      expect(zeroCapacity.yieldStatus, SpaceValidationStatus.belumTervalidasi);
      expect(zeroCapacity.estimatedYieldMinGram, isNull);
      expect(zeroCapacity.estimatedYieldRefGram, isNull);
      expect(zeroCapacity.estimatedYieldMaxGram, isNull);
    });

    test('snapshot metadata yield tersimpan lengkap di JSON dan JSON lama tetap kompatibel', () {
      // 1. Round-trip JSON untuk basis perPlantGram (Hamdani 2016).
      final gramRecord = service.createPlanRecord(
        const SpacePlanRequest(
          title: 'Roundtrip Yield Per Tanaman',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'yield-json-gram',
        createdAt: DateTime(2026, 11, 30, 14, 0),
      );

      final restoredGram = SpacePlanRecord.fromJson(gramRecord.toJson());
      expect(restoredGram.result?.yieldBasis, SpaceYieldBasis.perPlantGram);
      expect(restoredGram.result?.yieldIsFullCycle, isTrue);
      expect(restoredGram.result?.yieldHarvestCount, 1);
      expect(restoredGram.result?.yieldIsLowerBoundOnly, isFalse);
      expect(
        restoredGram.result?.yieldStatus,
        SpaceValidationStatus.tervalidasiLangsung,
      );
      expect(
        restoredGram.result?.estimatedYieldMinGram,
        closeTo(40 * 450.8, 1e-6),
      );
      expect(
        restoredGram.result?.estimatedYieldRefGram,
        closeTo(40 * 608.0, 1e-6),
      );
      expect(
        restoredGram.result?.estimatedYieldMaxGram,
        closeTo(40 * 702.1, 1e-6),
      );
      expect(restoredGram.result?.yieldLimitationNote, isNotEmpty);
      expect(restoredGram.result?.sourceSnapshots, isNotEmpty);

      // 2. Round-trip JSON untuk basis areaTonPerHa (Maftuah 2019).
      final haRecord = service.createPlanRecord(
        const SpacePlanRequest(
          title: 'Roundtrip Yield Ton Per Ha',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
        id: 'yield-json-ha',
        createdAt: DateTime(2026, 11, 30, 14, 5),
      );

      final restoredHa = SpacePlanRecord.fromJson(haRecord.toJson());
      expect(restoredHa.result?.yieldBasis, SpaceYieldBasis.areaTonPerHa);
      expect(restoredHa.result?.estimatedYieldMinGram, isNull);
      expect(restoredHa.result?.studyYieldMinTonPerHa, 4.5);
      expect(restoredHa.result?.studyYieldRefTonPerHa, isNull);
      expect(restoredHa.result?.studyYieldMaxTonPerHa, 9.8);
      expect(restoredHa.result?.yieldHarvestCount, 12);
      expect(restoredHa.result?.yieldLimitationNote, contains('ton/hektare'));

      // 3. JSON lama tanpa field yield baru tetap terbaca tanpa error.
      final legacyRecord = SpacePlanRecord.fromJson(<String, dynamic>{
        'id': 'legacy-yield-1',
        'title': 'Catatan Lama Sebelum 3B-3.3B',
        'cropId': 'cabaiRawit',
        'method': 'bedengan',
        'dimensions': {'lengthCm': 300, 'widthCm': 200},
        'createdAt': '2026-11-30T10:00:00.000',
        'result': {
          'estimatedPlantCapacity': 20,
          'capacityStatus': 'belumTervalidasi',
          'yieldStatus': 'belumTervalidasi',
        },
      });
      expect(legacyRecord.result?.yieldBasis, SpaceYieldBasis.unavailable);
      expect(legacyRecord.result?.studyYieldMinTonPerHa, isNull);
      expect(legacyRecord.result?.studyYieldRefTonPerHa, isNull);
      expect(legacyRecord.result?.studyYieldMaxTonPerHa, isNull);
      expect(legacyRecord.result?.yieldIsFullCycle, isNull);
      expect(legacyRecord.result?.yieldHarvestCount, isNull);
      expect(legacyRecord.result?.yieldIsLowerBoundOnly, isNull);
      expect(legacyRecord.result?.yieldLimitationNote, isNull);
    });
  });
}
