import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';
import 'package:solaterra/features/solaspace/models/garden_economics_models.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_equipment_models.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_water_models.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_economics_adapter.dart';
import 'package:solaterra/features/solaspace/services/garden_electrical_service.dart';
import 'package:solaterra/features/solaspace/services/garden_equipment_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/garden_water_service.dart';

Map<String, dynamic> _v2MockWorkerResponse() {
  return {
    'isPhotoSufficient': true,
    'photoQualityNotes': <String>[],
    'locationSummary': 'Balkon semi-terbuka dengan dinding pembatas dan cahaya parsial.',
    'locationPotentials': ['Sirkulasi udara alami baik'],
    'locationConstraints': ['Lebar area sempit'],
    'dimensionEstimation': {
      'lengthRange': {'minM': 2.0, 'maxM': 2.8},
      'widthRange': {'minM': 1.0, 'maxM': 1.4},
      'heightRange': {'minM': 2.2, 'maxM': 2.6},
      'confidence': 'perkiraan_kasar',
      'isRoughEstimateOnly': true,
      'isSuitableForFinalInstallation': false,
      'limitationReasons': [
        'Tidak ada referensi skala terkalibrasi pada foto.',
      ],
      'assumptions': [
        {
          'statement': 'Estimasi mengacu proporsi pagar balkon standar.',
          'impactNote': 'Perlu diukur ulang dengan meteran.',
        },
      ],
    },
    'recommendedSystem': {
      'name': 'Hidroponik Vertikal Compact',
      'category': 'hidroponik_vertikal',
      'suitabilityReason': 'Memaksimalkan tinggi ruang balkon yang sempit.',
      'difficultyLevel': 'menengah',
      'spaceUsageNote': 'Susun menara vertikal di sisi paling terang.',
    },
    'alternativeSystems': [
      {
        'name': 'Rak Pot Bertingkat',
        'reason': 'Lebih sederhana tanpa pompa listrik.',
        'tradeOff': 'Penyiraman dilakukan manual.',
      },
    ],
    'suitablePlants': [
      {
        'name': 'Tomat Determinate',
        'reason': 'Tajuk kompak cocok untuk wadah bertingkat dengan cahaya memadai.',
        'careNote': 'Jaga sirkulasi udara dan penyiraman teratur.',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Menara/rak vertikal dengan penampung air.',
      'items': ['Menara vertikal / pipa tanam', 'Netpot 5 cm'],
    },
    'growLightNeeds': {
      'isRequired': true,
      'summary': 'Direkomendasikan bila cahaya alami kurang dari 4 jam.',
      'specifications': ['LED grow light full-spectrum IP65'],
      'placementNote': 'Pasang di sisi atas/samping tajuk.',
    },
    'electricalNeeds': {
      'isElectricityRequired': true,
      'summary': 'Dibutuhkan untuk pompa sirkulasi dan grow light.',
      'requirements': ['Stopkontak terlindung dari air'],
      'safetyNotes': ['Gunakan RCD/ELCB dan periksa instalasi oleh teknisi.'],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': true,
      'irrigationType': 'Sirkulasi pompa vertikal',
      'summary': 'Memerlukan pompa submersible dan reservoir bertutup.',
      'items': ['Pompa submersible', 'Reservoir bertutup'],
    },
    'supportingEquipment': ['Meteran', 'pH & TDS meter'],
    'safetyNotes': [
      'Pastikan kapasitas beban struktur balkon sebelum memasang sistem berat.',
      'Gunakan RCD/ELCB dan pisahkan instalasi listrik dari jalur air.',
    ],
    'installationSteps': [
      'Ukur ulang balkon dengan meteran.',
      'Periksa instalasi listrik bersama teknisi kompeten.',
    ],
    'assumptions': ['Dimensi berasal dari estimasi foto kasar.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

void main() {
  group('Fitur 1 — Estimasi Dimensi dari Foto & Referensi Skala', () {
    test('GardenPlannerInput valid tanpa dimensi manual dan memvalidasi referensi skala', () {
      const photoOnlyInput = GardenPlannerInput(
        locationType: GardenLocationType.balkon,
        lightCondition: GardenLightCondition.parsial,
        powerAvailability: GardenPowerAvailability.belumDiketahui,
        waterAvailability: GardenWaterAvailability.manual,
      );
      expect(photoOnlyInput.validate(), isEmpty);
      expect(photoOnlyInput.hasManualLengthAndWidth, isFalse);
      expect(photoOnlyInput.toApiPayload().containsKey('estimatedLengthM'), isFalse);

      const withTileRef = GardenPlannerInput(
        locationType: GardenLocationType.indoor,
        dimensionReference: DimensionReference(
          type: DimensionReferenceType.floorTile,
          knownValueCm: 40,
        ),
        lightCondition: GardenLightCondition.minim,
        powerAvailability: GardenPowerAvailability.tersediaDekat,
        waterAvailability: GardenWaterAvailability.manual,
      );
      expect(withTileRef.validate(), isEmpty);
      expect(withTileRef.toApiPayload()['dimensionReference'], isNotNull);

      const invalidKnownObjRef = GardenPlannerInput(
        locationType: GardenLocationType.indoor,
        dimensionReference: DimensionReference(
          type: DimensionReferenceType.knownObject,
          label: '',
          knownValueCm: 2,
        ),
        lightCondition: GardenLightCondition.minim,
        powerAvailability: GardenPowerAvailability.tersediaDekat,
        waterAvailability: GardenWaterAvailability.manual,
      );
      expect(invalidKnownObjRef.validate().length, 2);
    });

    test('tanpa referensi skala memaksa status perkiraan_kasar dan bukan ukuran final; koreksi manual menaikkan ke dikonfirmasi', () {
      final rough = GardenDimensionEstimation.fromJson({
        'lengthRange': {'minM': 2.0, 'maxM': 3.0},
        'widthRange': {'minM': 1.0, 'maxM': 1.5},
        'confidence': 'tinggi', // coba diklaim tinggi oleh model -> wajib diturunkan!
        'isRoughEstimateOnly': false,
        'isSuitableForFinalInstallation': true,
      });

      expect(rough.confidence, DimensionConfidence.perkiraanKasar);
      expect(rough.isRoughEstimateOnly, isTrue);
      expect(rough.isSuitableForFinalInstallation, isFalse);
      expect(rough.limitationReasons, isNotEmpty);

      final corrected = rough.applyUserCorrection(
        lengthM: 2.4,
        widthM: 1.2,
        heightM: 2.5,
      );
      expect(corrected.isUserCorrected, isTrue);
      expect(corrected.confidence, DimensionConfidence.tinggi);
      expect(corrected.isRoughEstimateOnly, isFalse);
      expect(corrected.lengthRange.userConfirmedM, 2.4);
      expect(corrected.representativeAreaSqm, closeTo(2.88, 1e-6));
    });
  });

  group('Fitur 2 — Analisis Ekonomi Terintegrasi (SpaceEconomicsService)', () {
    const adapter = GardenEconomicsAdapter();

    test('menolak harga referensi eksternal tanpa sumber, lokasi, dan tanggal', () {
      const cfg = GardenEconomicsConfig(
        plantName: 'Cabai Merah Besar',
        plantCount: 20,
        economicsInput: SpaceEconomicsInput(
          marketableConfig: SpaceMarketableYieldConfig(
            manualYieldPerPlantGram: 500,
            marketablePercent: 90,
            postHarvestLossPercent: 5,
          ),
          sellingPrice: SpaceSellingPriceSpec(
            pricePerUnitIdr: 35000,
            origin: SpacePriceOrigin.referenceData,
            sourceName: null,
            location: '',
            referenceDate: null,
          ),
        ),
      );

      final eval = adapter.evaluate(config: cfg);
      expect(eval.validationErrors.length, 3);
      expect(eval.hasResult, isFalse);
    });

    test('menghitung panen layak jual, pendapatan kotor, biaya, keuntungan bersih, margin, R/C, BEP via SpaceEconomicsService', () {
      final cfg = GardenEconomicsConfig(
        plantName: 'Cabai Rawit',
        plantCount: 20,
        economicsInput: SpaceEconomicsInput(
          operationalCosts: const [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 30000,
            ),
            SpaceOperationalCostItem(
              id: 'media',
              name: 'Media Tanam',
              category: SpaceOperationalCostCategory.growingMedia,
              unitCostIdr: 40000,
            ),
            SpaceOperationalCostItem(
              id: 'fert',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 30000,
            ),
            SpaceOperationalCostItem(
              id: 'util',
              name: 'Air & Listrik',
              category: SpaceOperationalCostCategory.waterAndElectricity,
              unitCostIdr: 20000,
            ),
            SpaceOperationalCostItem(
              id: 'labor',
              name: 'Tenaga Kerja Sendiri',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
          ],
          investmentCosts: const [
            SpaceInvestmentCostItem(
              id: 'inv1',
              name: 'Rak & Wadah',
              category: SpaceInvestmentCategory.rackOrStructure,
              purchaseCostIdr: 400000,
              usableCycles: 5,
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            manualYieldPerPlantGram: 500, // 20 * 0.5 kg = 10 kg biologis
            marketablePercent: 90, // 9 kg
            postHarvestLossPercent: 10, // 8.1 kg layak jual
          ),
          sellingPrice: SpaceSellingPriceSpec(
            pricePerUnitIdr: 40000,
            origin: SpacePriceOrigin.referenceData,
            sourceName: 'PIHPS Nasional',
            location: 'Bandung',
            referenceDate: DateTime(2026, 12, 1),
          ),
        ),
      );

      final eval = adapter.evaluate(config: cfg, areaSqm: 3.0);
      expect(eval.validationErrors, isEmpty);
      expect(eval.hasResult, isTrue);

      final scenario = eval.economicsResult!.scenarios.first;
      // 10 kg * 90% * 90% = 8.1 kg
      expect(scenario.netSellableKg, closeTo(8.1, 1e-6));
      // 8.1 * 40.000 = 324.000
      expect(scenario.grossRevenueIdr, closeTo(324000, 1e-6));
      // Operasional 120.000 + penyusutan investasi (400.000 / 5 = 80.000) = 200.000
      expect(scenario.totalOperationalCostIdr, closeTo(120000, 1e-6));
      expect(scenario.investmentAllocationPerCycleIdr, closeTo(80000, 1e-6));
      expect(scenario.totalCostIdr, closeTo(200000, 1e-6));
      // Untung = 124.000
      expect(scenario.netProfitIdr, closeTo(124000, 1e-6));
      expect(scenario.profitMarginPercent, closeTo((124000 / 324000) * 100, 1e-4));
      expect(scenario.revenueCostRatio, closeTo(324000 / 200000, 1e-4));
      expect(scenario.breakEvenSellableKg, closeTo(200000 / 40000, 1e-4));
      expect(scenario.breakEvenPricePerKgIdr, closeTo(200000 / 8.1, 1e-4));
    });
  });

  group('Fitur 3 — Analisis Kebutuhan Listrik (Deterministik)', () {
    const service = GardenElectricalService();

    test('menghitung total Watt, Wh/kWh harian, kWh bulanan, biaya listrik, dan menyertakan peringatan keselamatan wajib', () {
      const input = GardenElectricalCalculationInput(
        devices: [
          GardenElectricalDevice(
            id: 'd1',
            name: 'Grow Light LED',
            category: GardenElectricalDeviceCategory.growLight,
            wattage: 25,
            quantity: 2, // 50 W * 10 jam = 500 Wh
            hoursPerDay: 10,
          ),
          GardenElectricalDevice(
            id: 'd2',
            name: 'Pompa Sirkulasi',
            category: GardenElectricalDeviceCategory.waterPump,
            wattage: 15,
            quantity: 1, // 15 W * 24 jam = 360 Wh
            hoursPerDay: 24,
          ),
        ],
        electricityTariffPerKwhIdr: 1445,
        daysPerMonth: 30,
      );

      final res = service.calculate(input);
      expect(res.validationErrors, isEmpty);
      expect(res.totalInstalledWatt, closeTo(65, 1e-6));
      expect(res.dailyEnergyWh, closeTo(860, 1e-6));
      expect(res.dailyEnergyKwh, closeTo(0.86, 1e-6));
      expect(res.monthlyEnergyKwh, closeTo(25.8, 1e-6));
      expect(res.monthlyCostIdr, closeTo(25.8 * 1445, 1e-4));
      expect(
        res.safetyWarnings.any((w) => w.contains('RCD/ELCB')),
        isTrue,
      );
      expect(
        res.safetyWarnings.any((w) => w.contains('DIY')),
        isTrue,
      );
    });

    test('tanpa tarif listrik tidak mengarang biaya bulanan', () {
      const input = GardenElectricalCalculationInput(
        devices: [
          GardenElectricalDevice(
            id: 'd1',
            name: 'Timer',
            category: GardenElectricalDeviceCategory.timer,
            wattage: 2,
            quantity: 1,
            hoursPerDay: 24,
          ),
        ],
      );

      final res = service.calculate(input);
      expect(res.monthlyCostIdr, isNull);
      expect(res.missingDataPrompts, isNotEmpty);
    });
  });

  group('Fitur 4 — Perhitungan Air dan Pompa (Deterministik)', () {
    const service = GardenWaterService();

    test('tidak memaksa pompa untuk sistem rak_pot dan menampilkan data kurang bila kebutuhan air belum diisi', () {
      const input = GardenWaterCalculationInput(
        cultivationSystemCategory: 'rak_pot',
        usePumpedIrrigation: false,
      );
      final res = service.calculate(input);
      expect(res.isPumpRequired, isFalse);
      expect(res.dailyWaterLiters, isNull);
      expect(res.missingInputs, isNotEmpty);
      expect(res.limitations, isNotEmpty);
    });

    test('membedakan debit per titik vs total, menghitung reservoir, head statis + gesekan pipa, dan rentang pompa untuk NFT', () {
      const input = GardenWaterCalculationInput(
        cultivationSystemCategory: 'nft',
        plantCount: 40,
        waterPerPlantLitersPerDay: 0.5, // 20 L/hari -> reservoir = 20*3*1.2 = 72 L
        reservoirBufferDays: 3,
        distributionPoints: 4,
        flowRatePerPointLph: 60, // 240 L/jam total
        pipeLengthM: 8,
        elevationHeightM: 1.5,
        pipeDiameterMm: 16,
        pumpSpecMaxFlowLph: 600,
        pumpSpecMaxHeadM: 2.5,
      );

      final res = service.calculate(input);
      expect(res.validationErrors, isEmpty);
      expect(res.isPumpRequired, isTrue);
      expect(res.dailyWaterLiters, closeTo(20, 1e-6));
      expect(res.recommendedReservoirLiters, closeTo(72, 1e-6));
      expect(res.flowPerPointLph, closeTo(60, 1e-6));
      expect(res.totalSystemFlowLph, closeTo(240, 1e-6));
      expect(res.staticHeadM, closeTo(1.5, 1e-6));
      expect(res.estimatedFrictionAndFittingLossM, greaterThan(0));
      expect(res.estimatedTotalDynamicHeadM, greaterThan(1.5));
      expect(res.hasPumpRange, isTrue);
      expect(res.existingPumpCheckNote, isNotNull);
    });
  });

  group('Fitur 5 — Rekomendasi Peralatan & Estimasi Biaya Keseluruhan', () {
    const service = GardenEquipmentService();

    test('menyusun kelompok peralatan tanpa merek/harga fiktif dan menghitung total hanya untuk item berharga', () {
      const input = GardenPlannerInput(
        locationType: GardenLocationType.balkon,
        lightCondition: GardenLightCondition.minim,
        powerAvailability: GardenPowerAvailability.tersediaDekat,
        waterAvailability: GardenWaterAvailability.dekatKeran,
      );
      final aiResult = GardenAnalysisResult.fromJson(_v2MockWorkerResponse());

      final items = service.buildRecommendations(
        input: input,
        aiResult: aiResult,
      );
      // Semua 8 kelompok peralatan harus tercakup untuk sistem hidroponik vertikal + grow light + pompa.
      final groups = items.map((e) => e.group).toSet();
      expect(groups.length, GardenEquipmentGroup.values.length);
      expect(items.every((e) => e.isSpecificationOnly), isTrue);

      final withOnePrice = service.buildRecommendations(
        input: input,
        aiResult: aiResult,
        priceOverrides: {
          items.first.id: const GardenEquipmentPriceEntry(
            priceMinIdr: 250000,
            priceMaxIdr: 350000,
            priceSource: 'Toko Tani Lokal',
            priceDate: '2026-12-01',
          ),
        },
      );
      final summary = service.calculateOverallCostSummary(
        equipmentItems: withOnePrice,
      );
      expect(summary.pricedEquipmentItems, 1);
      expect(summary.unpricedEquipmentItems, items.length - 1);
      expect(summary.equipmentCapitalMinIdr, 250000);
      expect(summary.equipmentCapitalMaxIdr, 350000);
      expect(summary.completenessNotes, isNotEmpty);
    });
  });

  group('UI Integrasi V2 — Form Dimensi Opsional & Halaman Hasil 5 Tab', () {
    late Directory tempDir;
    late File samplePhoto;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('solaspace_v2_ui_test_');
      samplePhoto = File('${tempDir.path}${Platform.pathSeparator}balkon.png');
      await samplePhoto.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
    });

    tearDown(() async {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      if (await tempDir.exists()) {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    });

    testWidgets(
        'submit hanya dengan foto tanpa mengisi dimensi manual berhasil menampilkan hasil 5 tab & koreksi ukuran manual',
        (tester) async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final aiService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(_v2MockWorkerResponse()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceAiGardenPage(
            storageService: storage,
            aiService: aiService,
            imagePickerOverride: (_) async => XFile(samplePhoto.path),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pilih foto tanpa mengisi panjang/lebar sama sekali!
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_form_gallery_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('garden_form_gallery_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Submit langsung tanpa dimensi manual
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_form_submit_button')),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_form_submit_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_form_submit_button')));

      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byType(SolaspaceAiGardenResultPage).evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
      final verticalListScrollable = find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      );
      // Tab 1: Estimasi dimensi tampil dengan confidence Perkiraan Kasar
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_dimension_card')),
        220,
        scrollable: verticalListScrollable,
      );
      expect(find.textContaining('Perkiraan Kasar'), findsAtLeastNWidgets(1));

      // Uji Koreksi Ukuran Manual
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_correct_dimension_button')),
        200,
        scrollable: verticalListScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_result_correct_dimension_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('garden_result_correct_dimension_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('garden_dim_dialog_length')),
        '3.0',
      );
      await tester.enterText(
        find.byKey(const Key('garden_dim_dialog_width')),
        '1.5',
      );
      await tester.tap(find.byKey(const Key('garden_dim_dialog_save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tinggi (Dikonfirmasi)'), findsOneWidget);

      // Tab 2: Listrik
      await tester.tap(find.byKey(const Key('garden_result_tab_electrical')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('garden_electrical_calc_card')),
        findsOneWidget,
      );

      // Tab 3: Air & Pompa
      await tester.tap(find.byKey(const Key('garden_result_tab_water')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('garden_water_input_card')), findsOneWidget);

      // Tab 4: Ekonomi
      await tester.tap(find.byKey(const Key('garden_result_tab_economics')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('garden_econ_input_card')), findsOneWidget);

      // Tab 5: Peralatan & Biaya Keseluruhan
      await tester.tap(find.byKey(const Key('garden_result_tab_equipment')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('garden_overall_cost_summary_card')),
        findsOneWidget,
      );
    });
  });
}
