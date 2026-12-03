import 'package:flutter_test/flutter_test.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';

void main() {
  const planner = SpacePlannerService();
  const economics = SpaceEconomicsService();

  SpacePlanResult buildHamdaniFullCyclePlan() {
    // Hamdani (2016) Kentang Atlantik: 400x280 cm, furrow manual 40 cm -> 2 bedengan, 40 tanaman.
    // Yield: min 450.8 g, ref 608.0 g, max 702.1 g (isFullCycle: true, tervalidasiLangsung).
    return planner.calculatePlan(
      const SpacePlanRequest(
        title: 'Kentang Atlantik Hamdani',
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
        specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
        furrowWidthCm: 40,
      ),
    );
  }

  List<SpaceOperationalCostItem> buildCompleteBedenganCosts() {
    return const [
      SpaceOperationalCostItem(
        id: 'op-seed',
        name: 'Benih Kentang',
        category: SpaceOperationalCostCategory.seedOrSeedling,
        basisUnit: SpaceCostBasisUnit.perPlant,
        unitCostIdr: 1500,
        quantityPerBasis: 1,
      ),
      SpaceOperationalCostItem(
        id: 'op-fert',
        name: 'Pupuk Dasar & Susulan',
        category: SpaceOperationalCostCategory.fertilizer,
        basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
        unitCostIdr: 40000,
        quantityPerBasis: 1,
      ),
      SpaceOperationalCostItem(
        id: 'op-pest',
        name: 'Pengendalian Hama',
        category: SpaceOperationalCostCategory.pestControl,
        basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
        unitCostIdr: 20000,
        quantityPerBasis: 1,
      ),
      SpaceOperationalCostItem(
        id: 'op-labor',
        name: 'Tenaga Kerja',
        category: SpaceOperationalCostCategory.labor,
        basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
        unitCostIdr: 80000,
        quantityPerBasis: 1,
      ),
    ];
  }

  group('1. Semua basis biaya operasional & CRUD item', () {
    test('menghitung akurat seluruh 6 basis biaya operasional dengan quantityPerBasis', () {
      // Gunakan hasil buatan dengan bedCount, containerCount, effectiveAreaSqm, dan kapasitas lengkap
      // atau uji terpisah: (a) bedengan untuk perPlant/perBed/perSqm/perCycle/perKg, (b) polybag untuk perContainer.
      final bedPlan = buildHamdaniFullCyclePlan();
      // effectiveAreaSqm = 400*280/10000 = 11.2 m², bedCount = 2, capacity = 40
      // ref biological yield = 40 * 608 / 1000 = 24.32 kg
      final bedRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Bibit',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perPlant,
              unitCostIdr: 500,
              quantityPerBasis: 1.5, // 500 * 1.5 * 40 = 30.000
            ),
            SpaceOperationalCostItem(
              id: 'mulsa',
              name: 'Mulsa Bedengan',
              category: SpaceOperationalCostCategory.otherOperational,
              basisUnit: SpaceCostBasisUnit.perBed,
              unitCostIdr: 25000,
              quantityPerBasis: 1, // 25.000 * 1 * 2 = 50.000
            ),
            SpaceOperationalCostItem(
              id: 'olah',
              name: 'Olah Lahan',
              category: SpaceOperationalCostCategory.labor,
              basisUnit: SpaceCostBasisUnit.perSquareMeterEffective,
              unitCostIdr: 5000,
              quantityPerBasis: 1, // 5.000 * 1 * 11.2 = 56.000
            ),
            SpaceOperationalCostItem(
              id: 'pupuk',
              name: 'Pupuk Karungan',
              category: SpaceOperationalCostCategory.fertilizer,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 35000,
              quantityPerBasis: 2, // 35.000 * 2 = 70.000
            ),
            SpaceOperationalCostItem(
              id: 'pest',
              name: 'Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 14000,
              quantityPerBasis: 1, // 14.000
            ),
            SpaceOperationalCostItem(
              id: 'kemas',
              name: 'Kemasan per kg',
              category: SpaceOperationalCostCategory.packaging,
              basisUnit: SpaceCostBasisUnit.perKgSellable,
              unitCostIdr: 1000,
              quantityPerBasis: 1, // 1.000/kg
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );

      // Base operational = 30.000 + 50.000 + 56.000 + 70.000 + 14.000 = 220.000
      expect(bedRes.baseOperationalCostPerCycleIdr, closeTo(220000.0, 1e-6));
      expect(bedRes.variableCostPerSellableKgIdr, closeTo(1000.0, 1e-6));

      final refScenario = bedRes.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );
      expect(refScenario.sellableLinkedOperationalCostIdr, closeTo(24.32 * 1000, 1e-6));
      expect(refScenario.totalOperationalCostIdr, closeTo(220000.0 + 24320.0, 1e-6));

      // Uji perContainer pada Paprika Supriatna 2021 (21 wadah, 42 tanaman).
      final paprikaPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika Wadah',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );
      final paprikaRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: paprikaPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'media',
              name: 'Arang Sekam',
              category: SpaceOperationalCostCategory.growingMedia,
              basisUnit: SpaceCostBasisUnit.perContainer,
              unitCostIdr: 2000,
              quantityPerBasis: 3, // 2.000 * 3 * 21 wadah = 126.000 (BUKAN 42 tanaman!)
            ),
          ],
        ),
      );
      expect(paprikaRes.baseOperationalCostPerCycleIdr, closeTo(126000.0, 1e-6));
    });

    test('peringatan potensi hitung ganda bila quantityPerBasis sama dengan jumlah basis & mendukung upsert/remove', () {
      final bedPlan = buildHamdaniFullCyclePlan(); // 40 tanaman
      var input = const SpaceEconomicsInput();
      input = economics.upsertOperationalCost(
        input,
        const SpaceOperationalCostItem(
          id: 'seed-double',
          name: 'Benih Salah Input',
          category: SpaceOperationalCostCategory.seedOrSeedling,
          basisUnit: SpaceCostBasisUnit.perPlant,
          unitCostIdr: 500,
          quantityPerBasis: 40, // sama dengan 40 tanaman -> soft warning!
        ),
      );

      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: input,
      );
      expect(
        res.warnings.any((w) => w.contains('terhitung dua kali')),
        isTrue,
      );

      // Ubah lalu hapus item
      input = economics.upsertOperationalCost(
        input,
        input.operationalCosts.first.copyWith(quantityPerBasis: 1),
      );
      expect(input.operationalCosts.single.quantityPerBasis, 1.0);
      input = economics.removeOperationalCost(input, 'seed-double');
      expect(input.operationalCosts, isEmpty);
    });
  });

  group('2 & 3. Kelengkapan biaya per metode, eksplisit Rp0, dan kategori tidak relevan', () {
    test('bedengan menandai media tanam, wadah, rak, dan greenhouse sebagai notApplicable', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 90,
            postHarvestLossPercent: 5,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );

      expect(res.costCompleteness, SpaceCostCompleteness.complete);
      expect(res.missingCoreCostKeys, isEmpty);
      final mediaCheck = res.costRequirementChecks.firstWhere(
        (c) => c.requirementKey == 'growingMedia',
      );
      expect(mediaCheck.status, SpaceCostCategoryStatus.notApplicable);
    });

    test('biaya eksplisit Rp0 memenuhi kategori inti, sedangkan Rp0 non-eksplisit tetap missingCore', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final withExplicitZero = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 50000,
            ),
            SpaceOperationalCostItem(
              id: 'f',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 30000,
            ),
            SpaceOperationalCostItem(
              id: 'p',
              name: 'Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              unitCostIdr: 15000,
            ),
            SpaceOperationalCostItem(
              id: 'l',
              name: 'Tenaga Kerja Keluarga',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
          ],
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(withExplicitZero.costCompleteness, SpaceCostCompleteness.complete);
      final laborCheck = withExplicitZero.costRequirementChecks.firstWhere(
        (c) => c.requirementKey == 'labor',
      );
      expect(laborCheck.status, SpaceCostCategoryStatus.explicitZero);

      // Rp0 tanpa isExplicitZero -> tetap missingCore (partial)
      final nonExplicitZero = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 50000,
            ),
            SpaceOperationalCostItem(
              id: 'f',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 30000,
            ),
            SpaceOperationalCostItem(
              id: 'p',
              name: 'Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              unitCostIdr: 15000,
            ),
            SpaceOperationalCostItem(
              id: 'l',
              name: 'Tenaga Kerja Belum Diisi',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 0,
              isExplicitZero: false,
            ),
          ],
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(nonExplicitZero.costCompleteness, SpaceCostCompleteness.partial);
      expect(nonExplicitZero.missingCoreCostKeys, contains('labor'));
    });

    test('polybag, greenhouseSubstrat, dan rakVertical memeriksa kategori inti sesuai metode', () {
      const dummyResult = SpacePlanResult(
        effectiveAreaSqm: 6.0,
        estimatedPlantCapacity: 20,
        containerCount: 20,
        capacityStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      );

      final polybagPartial = economics.calculateEconomics(
        method: SpaceCultivationMethod.polybag,
        planResult: dummyResult,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 10000,
            ),
          ],
        ),
      );
      expect(
        polybagPartial.missingCoreCostKeys,
        containsAll(['growingMedia', 'fertilizer', 'waterAndElectricity', 'labor', 'container']),
      );

      final ghPartial = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: dummyResult,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 10000,
            ),
          ],
        ),
      );
      expect(
        ghPartial.missingCoreCostKeys,
        containsAll([
          'growingMedia',
          'fertilizer',
          'waterAndElectricity',
          'labor',
          'container',
          'greenhouseStructure',
        ]),
      );

      final rakPartial = economics.calculateEconomics(
        method: SpaceCultivationMethod.rakVertical,
        planResult: dummyResult,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 10000,
            ),
          ],
        ),
      );
      expect(
        rakPartial.missingCoreCostKeys,
        containsAll([
          'growingMedia',
          'fertilizer',
          'waterAndElectricity',
          'labor',
          'rackStructure',
          'container',
        ]),
      );
    });
  });

  group('4, 5, 6. Penyusutan investasi, persentase alokasi aset, dan validasi lintas rencana', () {
    test('menghitung penyusutan mode byTotalCycles dan byUsefulLifeYears beserta alokasi aset & modal penuh vs teralokasi', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          investmentCosts: const [
            // Mode byTotalCycles: (1.200.000 - 200.000) / 5 siklus * 50% = 100.000/siklus
            // Full purchase: 1.200.000, allocated capital: 600.000
            SpaceInvestmentCostItem(
              id: 'inv-sprayer',
              name: 'Sprayer Elektrik',
              category: SpaceInvestmentCategory.cultivationEquipment,
              purchaseCostIdr: 1200000,
              salvageValueIdr: 200000,
              depreciationBasis: SpaceDepreciationBasis.byTotalCycles,
              usableCycles: 5,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'sprayer-utama',
            ),
            // Mode byUsefulLifeYears: (6.000.000 - 0) / (3 thn * 2 siklus/thn = 6) * 25% = 250.000/siklus
            // Full purchase: 6.000.000, allocated capital: 1.500.000
            SpaceInvestmentCostItem(
              id: 'inv-irigasi',
              name: 'Pompa & Irigasi',
              category: SpaceInvestmentCategory.irrigationSystem,
              purchaseCostIdr: 6000000,
              salvageValueIdr: 0,
              depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
              usefulLifeYears: 3,
              cyclesPerYear: 2,
              assetAllocationPercent: 25,
              sharedAssetGroupId: 'irigasi-blok',
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 25000),
        ),
      );

      expect(res.investmentSummary.totalFullPurchaseCostIdr, closeTo(7200000.0, 1e-6));
      expect(res.investmentSummary.totalAllocatedInitialCapitalIdr, closeTo(2100000.0, 1e-6));
      expect(res.investmentSummary.totalAllocationPerCycleIdr, closeTo(350000.0, 1e-6));
      expect(res.investmentSummary.hasAssumedFullAllocation, isFalse);
    });

    test('alokasi aset null memakai default 100%, menandai isAllocationAssumedFull, dan membatasi reliability', () {
      // Gunakan skenario studi penuh (Afrilia tidak punya yield; buat planResult langsung penuh untuk uji tepat aturan cap)
      const fullStudyPlan = SpacePlanResult(
        effectiveAreaSqm: 10.0,
        estimatedPlantCapacity: 40,
        bedCount: 2,
        estimatedYieldMinGram: 20000.0,
        estimatedYieldRefGram: 25000.0,
        estimatedYieldMaxGram: 30000.0,
        yieldIsFullCycle: true,
        yieldHarvestCount: 1,
        yieldIsLowerBoundOnly: false,
        yieldBasis: SpaceYieldBasis.perPlantGram,
        capacityStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      );

      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: fullStudyPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          investmentCosts: const [
            SpaceInvestmentCostItem(
              id: 'inv-pump',
              name: 'Pompa Bersama',
              category: SpaceInvestmentCategory.irrigationSystem,
              purchaseCostIdr: 1000000,
              usableCycles: 10,
              // assetAllocationPercent == null -> asumsi 100% pada aset bersama -> cap estimasiParsial
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 90,
            postHarvestLossPercent: 5,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 20000),
        ),
      );

      expect(res.investmentSummary.hasAssumedFullAllocation, isTrue);
      expect(res.investmentSummary.items.single.isAllocationAssumedFull, isTrue);
      expect(res.investmentSummary.items.single.effectiveAllocationPercent, 100.0);
      expect(
        res.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(
        res.warnings.any((w) => w.contains('default 100%')),
        isTrue,
      );
    });

    test('menolak total alokasi aset bersama > 100% dalam 1 input dan memvalidasi lintas SpacePlanRecord', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'a1',
                name: 'GH Blok A',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: 60,
                sharedAssetGroupId: 'gh-1',
              ),
              SpaceInvestmentCostItem(
                id: 'a2',
                name: 'GH Blok B',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: 50,
                sharedAssetGroupId: 'gh-1',
              ),
            ],
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('melebihi batas 100%'),
          ),
        ),
      );

      // Validasi lintas rencana (tanpa SharedPreferences).
      final baseRecord = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Rencana 1',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'rec-1',
        createdAt: DateTime(2026, 11, 30),
      );

      final rec1 = economics.attachEconomicsToRecord(
        baseRecord,
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-rec1',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 20000000,
              usableCycles: 20,
              assetAllocationPercent: 60,
              sharedAssetGroupId: 'gh-bersama',
            ),
          ],
        ),
      );
      final rec2Valid = economics.attachEconomicsToRecord(
        baseRecord.copyWith(id: 'rec-2', title: 'Rencana 2'),
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-rec2',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 20000000,
              usableCycles: 20,
              assetAllocationPercent: 40,
              sharedAssetGroupId: 'gh-bersama',
            ),
          ],
        ),
      );
      final rec3Overflow = economics.attachEconomicsToRecord(
        baseRecord.copyWith(id: 'rec-3', title: 'Rencana 3'),
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-rec3',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 20000000,
              usableCycles: 20,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'gh-bersama',
            ),
          ],
        ),
      );

      final validCheck = economics.validateSharedAssetAllocations([rec1, rec2Valid]);
      expect(validCheck.isValid, isTrue);
      expect(validCheck.totalAllocationPercentByGroup['gh-bersama'], closeTo(100.0, 1e-6));

      final invalidCheck = economics.validateSharedAssetAllocations([rec1, rec3Overflow]);
      expect(invalidCheck.isValid, isFalse);
      expect(invalidCheck.totalAllocationPercentByGroup['gh-bersama'], closeTo(110.0, 1e-6));
      expect(invalidCheck.errors.first, contains('melebihi batas maksimum 100%'));
    });
  });

  group('7 & 8. Wadah reusable vs disposable dan struktur greenhouse milik sendiri vs sewa', () {
    test('memenuhi pos inti dengan salah satunya dan memperingatkan jika keduanya aktif bersamaan', () {
      final paprikaPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika GH',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );

      const coreFiveOps = [
        SpaceOperationalCostItem(
          id: 's',
          name: 'Bibit',
          category: SpaceOperationalCostCategory.seedOrSeedling,
          unitCostIdr: 50000,
        ),
        SpaceOperationalCostItem(
          id: 'm',
          name: 'Arang Sekam',
          category: SpaceOperationalCostCategory.growingMedia,
          unitCostIdr: 60000,
        ),
        SpaceOperationalCostItem(
          id: 'f',
          name: 'AB Mix',
          category: SpaceOperationalCostCategory.fertilizer,
          unitCostIdr: 80000,
        ),
        SpaceOperationalCostItem(
          id: 'w',
          name: 'Air Listrik',
          category: SpaceOperationalCostCategory.waterAndElectricity,
          unitCostIdr: 40000,
        ),
        SpaceOperationalCostItem(
          id: 'l',
          name: 'Tenaga Kerja',
          category: SpaceOperationalCostCategory.labor,
          unitCostIdr: 150000,
        ),
      ];

      // Kasus A: Wadah habis pakai (operasional) + Greenhouse sewa (operasional) -> complete tanpa warning ganda.
      final rentedAndDisposable = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: paprikaPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            ...coreFiveOps,
            SpaceOperationalCostItem(
              id: 'c-disp',
              name: 'Polibag Habis Pakai',
              category: SpaceOperationalCostCategory.disposableContainer,
              basisUnit: SpaceCostBasisUnit.perContainer,
              unitCostIdr: 1000,
              quantityPerBasis: 1,
            ),
            SpaceOperationalCostItem(
              id: 'gh-rent',
              name: 'Sewa Screenhouse per Siklus',
              category: SpaceOperationalCostCategory.structureRental,
              unitCostIdr: 300000,
            ),
          ],
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 30000),
        ),
      );
      expect(rentedAndDisposable.costCompleteness, SpaceCostCompleteness.complete);
      expect(
        rentedAndDisposable.warnings.any((w) => w.contains('menghitung ganda')),
        isFalse,
      );

      // Kasus B: Wadah reusable (investasi) + Greenhouse milik sendiri (investasi) -> complete tanpa warning ganda.
      final ownedAndReusable = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: paprikaPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: coreFiveOps,
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'c-reuse',
              name: 'Planterbag Pakai Ulang',
              category: SpaceInvestmentCategory.reusableContainer,
              purchaseCostIdr: 210000,
              usableCycles: 5,
              assetAllocationPercent: 100,
            ),
            SpaceInvestmentCostItem(
              id: 'gh-own',
              name: 'Screenhouse Milik Sendiri',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 20,
              assetAllocationPercent: 20,
            ),
          ],
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 30000),
        ),
      );
      expect(ownedAndReusable.costCompleteness, SpaceCostCompleteness.complete);
      expect(
        ownedAndReusable.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(42000 + 100000, 1e-6),
      );

      // Kasus C: Keduanya aktif bersamaan -> muncul peringatan potensi penghitungan ganda.
      final bothActive = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: paprikaPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            ...coreFiveOps,
            SpaceOperationalCostItem(
              id: 'c-disp',
              name: 'Polibag Habis Pakai',
              category: SpaceOperationalCostCategory.disposableContainer,
              unitCostIdr: 20000,
            ),
            SpaceOperationalCostItem(
              id: 'gh-rent',
              name: 'Sewa Screenhouse',
              category: SpaceOperationalCostCategory.structureRental,
              unitCostIdr: 300000,
            ),
          ],
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'c-reuse',
              name: 'Planterbag',
              category: SpaceInvestmentCategory.reusableContainer,
              purchaseCostIdr: 210000,
              usableCycles: 5,
              assetAllocationPercent: 100,
            ),
            SpaceInvestmentCostItem(
              id: 'gh-own',
              name: 'Screenhouse Sendiri',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 20,
              assetAllocationPercent: 20,
            ),
          ],
        ),
      );
      expect(
        bothActive.warnings.where((w) => w.contains('penghitungan ganda') || w.contains('menghitung ganda')).length,
        2,
      );
    });
  });

  group('9, 10, 11. Hasil layak jual, normalisasi harga, keuntungan, margin, R/C, dan BEP', () {
    test('normalisasi harga Rp/kg, Rp/g, Rp/ton dan peringatan harga referensi pasar', () {
      expect(
        economics.normalizePriceToPerKg(
          const SpaceSellingPriceSpec(
            pricePerUnitIdr: 20000,
            unit: SpacePriceUnit.perKilogram,
          ),
        ),
        closeTo(20000.0, 1e-9),
      );
      expect(
        economics.normalizePriceToPerKg(
          const SpaceSellingPriceSpec(
            pricePerUnitIdr: 20,
            unit: SpacePriceUnit.perGram,
          ),
        ),
        closeTo(20000.0, 1e-9),
      );
      expect(
        economics.normalizePriceToPerKg(
          const SpaceSellingPriceSpec(
            pricePerUnitIdr: 20000000,
            unit: SpacePriceUnit.perTon,
          ),
        ),
        closeTo(20000.0, 1e-9),
      );
    });

    test('hasil layak jual 2-tahap, profit, breakEven, loss, margin, R/C, dan BEP akurat tanpa pembulatan prematur', () {
      // Gunakan skenario studi penuh deterministik: 40 tanaman, ref = 20.000 g (20 kg biologis).
      const plan = SpacePlanResult(
        effectiveAreaSqm: 10.0,
        estimatedPlantCapacity: 40,
        bedCount: 2,
        estimatedYieldRefGram: 20000.0,
        yieldIsFullCycle: true,
        yieldHarvestCount: 1,
        yieldIsLowerBoundOnly: false,
        yieldBasis: SpaceYieldBasis.perPlantGram,
        capacityStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      );

      // Marketable 80% -> 16 kg; susut pascapanen 10% -> 16 * 0.9 = 14.4 kg layak jual.
      // Base operational: 60.000 + 40.000 + 20.000 + 80.000 = 200.000
      // Variable per kg: 2.000/kg -> 2.000 * 14.4 = 28.800
      // Investment allocation: 100.000/siklus -> F_cycle = 300.000, totalCost = 328.800
      // Harga 30.000 Rp/kg -> Gross = 14.4 * 30.000 = 432.000
      // NetProfit = 432.000 - 328.800 = 103.200 (profit!)
      // Margin = 103.200 / 432.000 * 100 = 23.888888...%
      // R/C = 432.000 / 328.800 = 1.3138686...
      // BEP kg = 300.000 / (30.000 - 2.000) = 300.000 / 28.000 = 10.7142857... kg
      // BEP price = 328.800 / 14.4 = 22.833333... Rp/kg
      final profitRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: plan,
        input: SpaceEconomicsInput(
          operationalCosts: [
            ...buildCompleteBedenganCosts(),
            const SpaceOperationalCostItem(
              id: 'op-pack',
              name: 'Kemasan & Ongkir',
              category: SpaceOperationalCostCategory.packaging,
              basisUnit: SpaceCostBasisUnit.perKgSellable,
              unitCostIdr: 2000,
              quantityPerBasis: 1,
            ),
          ],
          investmentCosts: const [
            SpaceInvestmentCostItem(
              id: 'inv-tool',
              name: 'Alat',
              category: SpaceInvestmentCategory.cultivationEquipment,
              purchaseCostIdr: 1000000,
              usableCycles: 10,
              assetAllocationPercent: 100,
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 80,
            postHarvestLossPercent: 10,
          ),
          sellingPrice: const SpaceSellingPriceSpec(
            pricePerUnitIdr: 30000,
            unit: SpacePriceUnit.perKilogram,
            origin: SpacePriceOrigin.userInput,
          ),
        ),
      );

      expect(
        profitRes.reliabilityStatus,
        SpaceEconomicReliabilityStatus.terdukungStudiPenuh,
      );
      expect(profitRes.isMarketablePercentAssumed, isFalse);
      expect(profitRes.isPostHarvestLossAssumed, isFalse);

      final sc = profitRes.scenarios.single;
      expect(sc.biologicalYieldKg, closeTo(20.0, 1e-9));
      expect(sc.gradedMarketableKg, closeTo(16.0, 1e-9));
      expect(sc.netSellableKg, closeTo(14.4, 1e-9));
      expect(sc.grossRevenueIdr, closeTo(432000.0, 1e-6));
      expect(sc.totalCostIdr, closeTo(328800.0, 1e-6));
      expect(sc.netProfitIdr, closeTo(103200.0, 1e-6));
      expect(sc.profitMarginPercent, closeTo(103200.0 / 432000.0 * 100.0, 1e-6));
      expect(sc.revenueCostRatio, closeTo(432000.0 / 328800.0, 1e-6));
      expect(sc.breakEvenSellableKg, closeTo(300000.0 / 28000.0, 1e-6));
      expect(sc.breakEvenPricePerKgIdr, closeTo(328800.0 / 14.4, 1e-6));
      expect(sc.outcomeStatus, SpaceProfitOutcomeStatus.profit);
      expect(sc.displayOutcomeLabel, 'Estimasi Untung (Berbasis Studi)');

      // Uji status IMPAS (harga = 200.000 / 20 kg = 10.000 Rp/kg, tanpa investasi/perKg)
      final bepRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: plan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(), // 200.000
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 10000),
        ),
      );
      expect(bepRes.scenarios.single.netProfitIdr, closeTo(0.0, 1e-9));
      expect(bepRes.scenarios.single.outcomeStatus, SpaceProfitOutcomeStatus.breakEven);

      // Uji status RUGI + harga referensi pasar menurunkan reliability
      final lossRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: plan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(), // 200.000
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(
            pricePerUnitIdr: 8000,
            origin: SpacePriceOrigin.referenceData,
            sourceName: 'Panel Harga',
            location: 'Nasional',
            referenceDate: DateTime(2026, 11, 30),
          ),
        ),
      );
      expect(lossRes.scenarios.single.netProfitIdr, closeTo(-40000.0, 1e-6));
      expect(lossRes.scenarios.single.outcomeStatus, SpaceProfitOutcomeStatus.loss);
      expect(
        lossRes.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(
        lossRes.warnings.any((w) => w.contains('tidak otomatis sama dengan harga jual aktual')),
        isTrue,
      );
    });
  });

  group('12 & 13. Skenario panen katalog (parsial, siklus tak diketahui, batas bawah, ton/ha, unavailable) & simulasi manual', () {
    test('panen parsial (Rismayanti 2024 & Risnawati 2023) dan siklus tak diketahui (Nurshanti 2026)', () {
      final rismayantiPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Rismayanti',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'cabai_merah_besar_polybag_rismayanti_2024',
          containerLengthCm: 25,
          containerWidthCm: 25,
          gapBetweenContainersCm: 5,
        ),
      );
      final rismayantiEco = economics.calculateEconomics(
        method: SpaceCultivationMethod.polybag,
        planResult: rismayantiPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 35000),
        ),
      );
      expect(
        rismayantiEco.scenarios.map((s) => s.scenarioType).toList(),
        [
          SpaceProfitScenarioType.minimum,
          SpaceProfitScenarioType.reference,
          SpaceProfitScenarioType.maximum,
        ],
      );
      expect(
        rismayantiEco.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(
        rismayantiEco.warnings.any((w) => w.contains('PANEN PARSIAL')),
        isTrue,
      );

      // Risnawati 2023: min & max saja (ref == null) -> hanya 2 skenario, tidak mengarang ref!
      final risnawatiPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Risnawati',
          cropId: SpaceCropId.terongUngu,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 320, widthCm: 200),
          specId: 'terong_ungu_bedengan_laguna_risnawati_2023',
          bedWidthCm: 160,
        ),
      );
      final risnawatiEco = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: risnawatiPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 10000),
        ),
      );
      expect(
        risnawatiEco.scenarios.map((s) => s.scenarioType).toList(),
        [SpaceProfitScenarioType.minimum, SpaceProfitScenarioType.maximum],
      );

      // Nurshanti 2026: isFullCycle == null
      final nurshantiPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Nurshanti',
          cropId: SpaceCropId.terongUngu,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'terong_ungu_bedengan_yupita_nurshanti_2026',
          bedWidthCm: 140,
          furrowWidthCm: 40,
        ),
      );
      final nurshantiEco = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: nurshantiPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 10000),
        ),
      );
      expect(
        nurshantiEco.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(
        nurshantiEco.warnings.any((w) => w.contains('tidak menjelaskan secara lengkap')),
        isTrue,
      );
    });

    test('batas bawah saja (Paprika Supriatna 2021) hanya menghasilkan 1 skenario lowerBoundOnly berbasis 42 tanaman', () {
      final paprikaPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Paprika Supriatna',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
      );
      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: paprikaPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Bibit',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 100000,
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 30000),
        ),
      );

      expect(res.scenarios.length, 1);
      expect(res.scenarios.single.scenarioType, SpaceProfitScenarioType.lowerBoundOnly);
      // 42 tanaman * 2.5 kg = 105 kg (bukan 21 wadah * 2.5 = 52.5 kg!)
      expect(res.scenarios.single.biologicalYieldKg, closeTo(105.0, 1e-6));
      expect(res.scenarios.single.grossRevenueIdr, closeTo(105.0 * 30000, 1e-6));
      expect(res.reliabilityStatus, SpaceEconomicReliabilityStatus.estimasiParsial);
    });

    test('data ton/ha (Maftuah 2019) & unavailable (Afrilia 2023) tidak membuat skenario studi, tetapi mendukung simulasi manual', () {
      final maftuahPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Maftuah Ton/Ha',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 270),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
      );
      final maftuahNoManual = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: maftuahPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 30000),
        ),
      );
      expect(maftuahNoManual.scenarios, isEmpty);
      expect(maftuahNoManual.yieldOrigin, SpaceYieldInputOrigin.unavailable);
      expect(
        maftuahNoManual.reliabilityStatus,
        SpaceEconomicReliabilityStatus.tidakMemadai,
      );

      // Dengan input simulasi manual per tanaman (40 tan * 500 g = 20 kg)
      final maftuahManualPerPlant = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: maftuahPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
            manualYieldPerPlantGram: 500,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 30000),
        ),
      );
      expect(maftuahManualPerPlant.yieldOrigin, SpaceYieldInputOrigin.manualUserSimulation);
      expect(
        maftuahManualPerPlant.reliabilityStatus,
        SpaceEconomicReliabilityStatus.simulasiManual,
      );
      expect(
        maftuahManualPerPlant.scenarios.single.scenarioType,
        SpaceProfitScenarioType.manualSimulation,
      );
      expect(maftuahManualPerPlant.scenarios.single.biologicalYieldKg, closeTo(20.0, 1e-6));
      expect(
        maftuahManualPerPlant.scenarios.single.displayOutcomeLabel,
        'Simulasi Untung (Input Manual)',
      );

      // Afrilia 2023 (unavailable) dengan manualTotalYieldKg
      final afriliaPlan = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Afrilia Unavailable',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 270),
          specId: 'kentang_konsumsi_bedengan_granola_afrilia_2023',
        ),
      );
      final afriliaNoManual = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: afriliaPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(afriliaNoManual.scenarios, isEmpty);
      expect(
        afriliaNoManual.reliabilityStatus,
        SpaceEconomicReliabilityStatus.tidakMemadai,
      );

      final afriliaManualTotal = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: afriliaPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 90,
            postHarvestLossPercent: 0,
            manualTotalYieldKg: 30,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(afriliaManualTotal.scenarios.single.netSellableKg, closeTo(27.0, 1e-6));
      expect(
        afriliaManualTotal.reliabilityStatus,
        SpaceEconomicReliabilityStatus.simulasiManual,
      );
    });
  });

  group('14 & 15. Biaya kosong/parsial/lengkap, harga kosong, dan peringatan asumsi sistem', () {
    test('biaya kosong mengunci profit null/incomplete; biaya parsial memberi label sementara; harga kosong tetap menghitung BEP harga', () {
      final bedPlan = buildHamdaniFullCyclePlan();

      // 1. Biaya kosong -> profit null, outcome incomplete, reliability tidakMemadai.
      final emptyCostRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(emptyCostRes.costCompleteness, SpaceCostCompleteness.empty);
      expect(
        emptyCostRes.reliabilityStatus,
        SpaceEconomicReliabilityStatus.tidakMemadai,
      );
      expect(emptyCostRes.scenarios.first.grossRevenueIdr, isNotNull);
      expect(emptyCostRes.scenarios.first.netProfitIdr, isNull);
      expect(emptyCostRes.scenarios.first.outcomeStatus, SpaceProfitOutcomeStatus.incomplete);
      // Flag persentase masih asumsi sistem
      expect(emptyCostRes.isMarketablePercentAssumed, isTrue);
      expect(emptyCostRes.isPostHarvestLossAssumed, isTrue);
      expect(
        emptyCostRes.warnings.any((w) => w.contains('asumsi sistem 100%')),
        isTrue,
      );
      expect(
        emptyCostRes.warnings.any((w) => w.contains('asumsi sistem 0%')),
        isTrue,
      );

      // 2. Biaya parsial -> isProvisionalBecausePartialCost == true, label bukan "Keuntungan Bersih Aktual"
      final partialCostRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'only-seed',
              name: 'Benih Saja',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 50000,
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(partialCostRes.costCompleteness, SpaceCostCompleteness.partial);
      expect(
        partialCostRes.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(partialCostRes.scenarios.first.isProvisionalBecausePartialCost, isTrue);
      expect(
        partialCostRes.scenarios.first.displayOutcomeLabel,
        'Surplus Sementara (Biaya Belum Lengkap)',
      );

      // 3. Harga kosong -> pendapatan & profit null, tetapi BEP harga tetap dihitung!
      final noPriceRes = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(), // 200.000
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
        ),
      );
      final refSc = noPriceRes.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );
      expect(refSc.grossRevenueIdr, isNull);
      expect(refSc.netProfitIdr, isNull);
      expect(refSc.outcomeStatus, SpaceProfitOutcomeStatus.incomplete);
      expect(refSc.breakEvenSellableKg, isNull);
      // 200.000 / 24.32 kg = 8223.6842... Rp/kg
      expect(refSc.breakEvenPricePerKgIdr, closeTo(200000.0 / 24.32, 1e-6));
    });
  });

  group('16. Round-trip JSON & kompatibilitas JSON lama', () {
    test('SpacePlanRecord dengan economicsInput dan economicsResult round-trip sempurna dan JSON lama tetap kompatibel', () {
      final baseRecord = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Kentang Ekonomi JSON',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'eco-json-1',
        createdAt: DateTime(2026, 11, 30, 16, 0),
      );

      final enriched = economics.attachEconomicsToRecord(
        baseRecord,
        SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          investmentCosts: const [
            SpaceInvestmentCostItem(
              id: 'inv-1',
              name: 'Sprayer',
              category: SpaceInvestmentCategory.cultivationEquipment,
              purchaseCostIdr: 500000,
              salvageValueIdr: 50000,
              usableCycles: 9,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'sprayer-a',
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 90,
            postHarvestLossPercent: 5,
          ),
          sellingPrice: SpaceSellingPriceSpec(
            pricePerUnitIdr: 16000,
            unit: SpacePriceUnit.perKilogram,
            origin: SpacePriceOrigin.userAdjustedReference,
            sourceName: 'Pasar Induk',
            location: 'Bandung',
            referenceDate: DateTime(2026, 11, 29),
          ),
        ),
      );

      final restored = SpacePlanRecord.fromJson(enriched.toJson());
      expect(restored.economicsInput?.operationalCosts.length, 4);
      expect(restored.economicsInput?.investmentCosts.single.assetAllocationPercent, 50.0);
      expect(restored.economicsInput?.sellingPrice?.location, 'Bandung');
      expect(restored.economicsResult?.scenarios.length, 3);
      expect(
        restored.economicsResult?.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(25000.0, 1e-6),
      );
      expect(restored.economicsResult?.costCompleteness, SpaceCostCompleteness.complete);
      expect(restored.economicsResult?.sourceSummaries, isNotEmpty);

      // JSON lama tanpa economicsInput & economicsResult serta enum tidak dikenal tetap aman.
      final legacy = SpacePlanRecord.fromJson(<String, dynamic>{
        'id': 'legacy-pre-3b34',
        'title': 'Data Lama',
        'cropId': 'cabaiRawit',
        'method': 'polybag',
        'dimensions': {'lengthCm': 200, 'widthCm': 150},
        'createdAt': '2026-11-30T10:00:00.000',
      });
      expect(legacy.economicsInput, isNull);
      expect(legacy.economicsResult, isNull);

      final unknownEnums = SpaceEconomicsResult.fromJson(<String, dynamic>{
        'method': 'metode_asing',
        'yieldOrigin': 'asal_asing',
        'reliabilityStatus': 'status_asing',
        'costCompleteness': 'kelengkapan_asing',
        'scenarios': [
          {
            'scenarioType': 'tipe_asing',
            'outcomeStatus': 'hasil_asing',
          },
        ],
      });
      expect(unknownEnums.yieldOrigin, SpaceYieldInputOrigin.unavailable);
      expect(
        unknownEnums.reliabilityStatus,
        SpaceEconomicReliabilityStatus.tidakMemadai,
      );
      expect(
        unknownEnums.scenarios.single.outcomeStatus,
        SpaceProfitOutcomeStatus.incomplete,
      );
    });
  });

  group('17. Validasi NaN, Infinity, negatif, batas tidak valid, dan pembagian nol', () {
    test('menolak NaN, Infinity, nilai negatif, salvage > purchase, duplikat ID, dan basis tidak tersedia', () {
      final bedPlan = buildHamdaniFullCyclePlan();

      // NaN & Infinity
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: double.nan),
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            operationalCosts: [
              SpaceOperationalCostItem(
                id: 'inf',
                name: 'Biaya Inf',
                category: SpaceOperationalCostCategory.labor,
                unitCostIdr: double.infinity,
              ),
            ],
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // Negatif & persen > 100
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            marketableConfig: SpaceMarketableYieldConfig(marketablePercent: 105),
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            operationalCosts: [
              SpaceOperationalCostItem(
                id: 'neg',
                name: 'Negatif',
                category: SpaceOperationalCostCategory.labor,
                unitCostIdr: -100,
              ),
            ],
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // Salvage > purchase & usableCycles < 1
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'bad-inv',
                name: 'Aset Salah',
                category: SpaceInvestmentCategory.cultivationEquipment,
                purchaseCostIdr: 100000,
                salvageValueIdr: 200000,
                usableCycles: 0,
              ),
            ],
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // Dual manual yield input sekaligus ditolak
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            marketableConfig: SpaceMarketableYieldConfig(
              manualYieldPerPlantGram: 500,
              manualTotalYieldKg: 20,
            ),
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // Basis perContainer pada rencana bedengan (containerCount == null) ditolak
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            operationalCosts: [
              SpaceOperationalCostItem(
                id: 'bad-basis',
                name: 'Salah Basis',
                category: SpaceOperationalCostCategory.growingMedia,
                basisUnit: SpaceCostBasisUnit.perContainer,
                unitCostIdr: 1000,
              ),
            ],
          ),
        ),
        throwsA(isA<SpaceValidationException>()),
      );
    });

    test('pembagian nol (netSellableKg == 0, grossRevenue == 0, totalCost == 0, price <= variableCostPerKg) aman tanpa NaN/Infinity', () {
      final bedPlan = buildHamdaniFullCyclePlan();

      // 1. marketablePercent == 0 -> netSellableKg == 0 & grossRevenue == 0
      final zeroSellable = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 0,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      final scZero = zeroSellable.scenarios.first;
      expect(scZero.netSellableKg, 0.0);
      expect(scZero.grossRevenueIdr, 0.0);
      expect(scZero.profitMarginPercent, isNull);
      expect(scZero.breakEvenPricePerKgIdr, isNull);
      expect(scZero.outcomeStatus, SpaceProfitOutcomeStatus.loss);

      // 2. Harga jual <= biaya variabel per kg -> breakEvenSellableKg == null + warning
      final badMargin = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: [
            ...buildCompleteBedenganCosts(),
            const SpaceOperationalCostItem(
              id: 'mahal-kg',
              name: 'Ongkir Mahal',
              category: SpaceOperationalCostCategory.transportAndSelling,
              basisUnit: SpaceCostBasisUnit.perKgSellable,
              unitCostIdr: 15000,
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 10000),
        ),
      );
      expect(badMargin.scenarios.first.breakEvenSellableKg, isNull);
      expect(
        badMargin.warnings.any((w) => w.contains('titik impas volume (BEP) tidak dapat dicapai')),
        isTrue,
      );

      // 3. Semua biaya eksplisit Rp0 -> totalCost == 0 -> R/C == null (bukan Infinity!)
      final allZeroCost = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'z1',
              name: 'Benih Sendiri',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
            SpaceOperationalCostItem(
              id: 'z2',
              name: 'Kompos Sendiri',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
            SpaceOperationalCostItem(
              id: 'z3',
              name: 'Tanpa Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
            SpaceOperationalCostItem(
              id: 'z4',
              name: 'Tenaga Sendiri',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 0,
              isExplicitZero: true,
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      expect(allZeroCost.costCompleteness, SpaceCostCompleteness.complete);
      expect(allZeroCost.scenarios.first.totalCostIdr, 0.0);
      expect(allZeroCost.scenarios.first.revenueCostRatio, isNull);
      expect(allZeroCost.scenarios.first.breakEvenSellableKg, 0.0);
      expect(allZeroCost.scenarios.first.breakEvenPricePerKgIdr, 0.0);
    });
  });

  group('Tahap 3B-3.4C: Koreksi bug audit dan penguatan validasi ekonomi', () {
    test('1. draft biaya Rp0 non-eksplisit menghasilkan costCompleteness empty dan mengunci profit', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'draft-op',
              name: 'Draft Benih Belum Diisi',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 0,
              isExplicitZero: false,
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );

      expect(res.costCompleteness, SpaceCostCompleteness.empty);
      expect(res.reliabilityStatus, SpaceEconomicReliabilityStatus.tidakMemadai);
      final sc = res.scenarios.first;
      expect(sc.netProfitIdr, isNull);
      expect(sc.profitMarginPercent, isNull);
      expect(sc.breakEvenSellableKg, isNull);
      expect(sc.outcomeStatus, SpaceProfitOutcomeStatus.incomplete);
    });

    test('2. menolak kontradiksi isExplicitZero == true dengan nominal biaya atau investasi positif', () {
      final bedPlan = buildHamdaniFullCyclePlan();

      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            operationalCosts: [
              SpaceOperationalCostItem(
                id: 'bad-zero-op',
                name: 'Kontradiksi Operasional',
                category: SpaceOperationalCostCategory.labor,
                unitCostIdr: 50000,
                isExplicitZero: true,
              ),
            ],
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('eksplisit Rp0'),
          ),
        ),
      );

      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'bad-zero-inv',
                name: 'Kontradiksi Investasi',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 1000000,
                usableCycles: 5,
                isExplicitZero: true,
              ),
            ],
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('eksplisit Rp0'),
          ),
        ),
      );
    });

    test('3. investasi eksplisit Rp0 tidak wajib usableCycles, tidak memicu asumsi 100%, dan memenuhi kategori inti', () {
      const fullStudyGhPlan = SpacePlanResult(
        effectiveAreaSqm: 10.0,
        estimatedPlantCapacity: 40,
        containerCount: 40,
        estimatedYieldRefGram: 25000.0,
        yieldIsFullCycle: true,
        yieldHarvestCount: 1,
        yieldIsLowerBoundOnly: false,
        yieldBasis: SpaceYieldBasis.perPlantGram,
        capacityStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      );

      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: fullStudyGhPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Bibit',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 40000,
            ),
            SpaceOperationalCostItem(
              id: 'm',
              name: 'Media',
              category: SpaceOperationalCostCategory.growingMedia,
              unitCostIdr: 40000,
            ),
            SpaceOperationalCostItem(
              id: 'f',
              name: 'AB Mix',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 50000,
            ),
            SpaceOperationalCostItem(
              id: 'w',
              name: 'Air Listrik',
              category: SpaceOperationalCostCategory.waterAndElectricity,
              unitCostIdr: 20000,
            ),
            SpaceOperationalCostItem(
              id: 'l',
              name: 'Tenaga Kerja',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 80000,
            ),
            SpaceOperationalCostItem(
              id: 'c',
              name: 'Polibag Habis Pakai',
              category: SpaceOperationalCostCategory.disposableContainer,
              unitCostIdr: 20000,
            ),
          ],
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-paid',
              name: 'Greenhouse Sudah Lunas',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 0,
              isExplicitZero: true,
              // usableCycles null dan assetAllocationPercent null -> tetap valid!
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 90,
            postHarvestLossPercent: 5,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 25000),
        ),
      );

      expect(res.costCompleteness, SpaceCostCompleteness.complete);
      expect(res.investmentSummary.hasAssumedFullAllocation, isFalse);
      expect(res.investmentSummary.items.single.isAllocationAssumedFull, isFalse);
      expect(res.investmentSummary.totalAllocationPerCycleIdr, 0.0);
      expect(
        res.reliabilityStatus,
        SpaceEconomicReliabilityStatus.terdukungStudiPenuh,
      );
      final ghCheck = res.costRequirementChecks.firstWhere(
        (c) => c.requirementKey == 'greenhouseStructure',
      );
      expect(ghCheck.status, SpaceCostCategoryStatus.explicitZero);
    });

    test('4. investasi dengan salvageValue == purchaseCost tetap dianggap filled walau penyusutan Rp0', () {
      const ghPlan = SpacePlanResult(
        effectiveAreaSqm: 10.0,
        estimatedPlantCapacity: 40,
        containerCount: 40,
        estimatedYieldRefGram: 25000.0,
        yieldIsFullCycle: true,
        yieldBasis: SpaceYieldBasis.perPlantGram,
        capacityStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      );

      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.greenhouseSubstrat,
        planResult: ghPlan,
        input: const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-no-dep',
              name: 'Greenhouse Nilai Sisa Penuh',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 5000000,
              salvageValueIdr: 5000000,
              usableCycles: 10,
              assetAllocationPercent: 100,
              sharedAssetGroupId: 'gh-nod',
            ),
          ],
        ),
      );

      expect(res.costCompleteness, SpaceCostCompleteness.partial);
      expect(res.investmentSummary.totalFullPurchaseCostIdr, 5000000.0);
      expect(res.investmentSummary.totalAllocationPerCycleIdr, 0.0);
      final ghCheck = res.costRequirementChecks.firstWhere(
        (c) => c.requirementKey == 'greenhouseStructure',
      );
      expect(ghCheck.status, SpaceCostCategoryStatus.filled);
    });

    test('5. SpaceCostLineBreakdown membedakan tarif perKgSellable dari biaya tetap per siklus dan JSON lama aman', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final res = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: [
            ...buildCompleteBedenganCosts(), // total base = 200.000
            const SpaceOperationalCostItem(
              id: 'pack-kg',
              name: 'Kemasan per kg',
              category: SpaceOperationalCostCategory.packaging,
              basisUnit: SpaceCostBasisUnit.perKgSellable,
              unitCostIdr: 1500,
              quantityPerBasis: 1,
            ),
          ],
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );

      final perKgLine = res.operationalBreakdowns.firstWhere(
        (b) => b.itemId == 'pack-kg',
      );
      final lumpSumLine = res.operationalBreakdowns.firstWhere(
        (b) => b.itemId == 'op-fert',
      );
      expect(perKgLine.basisUnit, SpaceCostBasisUnit.perKgSellable);
      expect(perKgLine.isPerKgRate, isTrue);
      expect(perKgLine.computedCostIdr, 1500.0);
      expect(perKgLine.formulaNote, contains('tarif per kg'));

      expect(lumpSumLine.basisUnit, SpaceCostBasisUnit.perCycleLumpSum);
      expect(lumpSumLine.isPerKgRate, isFalse);

      // Penjumlahan breakdown non-perKg persis sama dengan baseOperationalCostPerCycleIdr.
      final summedBase = res.operationalBreakdowns
          .where((b) => !b.isPerKgRate)
          .fold<double>(0.0, (sum, b) => sum + b.computedCostIdr);
      expect(summedBase, closeTo(res.baseOperationalCostPerCycleIdr, 1e-6));

      // JSON lama tanpa key basisUnit tetap terbaca bersih dengan basisUnit == null.
      final legacyLine = SpaceCostLineBreakdown.fromJson(<String, dynamic>{
        'itemId': 'old-1',
        'name': 'Biaya Lama',
        'categoryKey': 'labor',
        'isInvestment': false,
        'computedCostIdr': 50000,
        'formulaNote': 'Rp 50000',
      });
      expect(legacyLine.basisUnit, isNull);
      expect(legacyLine.isPerKgRate, isFalse);
    });

    test('6. normalisasi sharedAssetGroupId case-insensitive dan warning aset bersama tanpa group ID', () {
      final baseRecord = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Blok A',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'par-1',
        createdAt: DateTime(2026, 11, 30),
      );

      final recA = economics.attachEconomicsToRecord(
        baseRecord,
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'inv-a',
              name: 'Greenhouse Utama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 60,
              sharedAssetGroupId: ' GH-Utama ',
            ),
          ],
        ),
      );
      final recB = economics.attachEconomicsToRecord(
        baseRecord.copyWith(id: 'par-2', title: 'Blok B'),
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'inv-b',
              name: 'Greenhouse Utama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'gh-utama',
            ),
            SpaceInvestmentCostItem(
              id: 'inv-no-group',
              name: 'Pompa Tanpa Group',
              category: SpaceInvestmentCategory.irrigationSystem,
              purchaseCostIdr: 2000000,
              usableCycles: 10,
              assetAllocationPercent: 50,
            ),
          ],
        ),
      );

      final check = economics.validateSharedAssetAllocations([recA, recB]);
      expect(check.isValid, isFalse);
      expect(check.totalAllocationPercentByGroup['gh-utama'], closeTo(110.0, 1e-6));
      expect(check.errors.single, contains('gh-utama'));
      expect(
        check.warnings.any((w) => w.contains('Pompa Tanpa Group')),
        isTrue,
      );
      // Pada calculateEconomics juga muncul warning untuk aset bersama tanpa sharedAssetGroupId.
      expect(
        recB.economicsResult!.warnings.any(
          (w) => w.contains('Pompa Tanpa Group') && w.contains('sharedAssetGroupId'),
        ),
        isTrue,
      );
    });

    test('7. harga jual Rp0 dan yield manual 0 kg aman tanpa NaN atau Infinity', () {
      final bedPlan = buildHamdaniFullCyclePlan();
      final zeroPrice = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 0),
        ),
      );
      final scZeroPrice = zeroPrice.scenarios.first;
      expect(scZeroPrice.grossRevenueIdr, 0.0);
      expect(scZeroPrice.netProfitIdr, closeTo(-200000.0, 1e-6));
      expect(scZeroPrice.profitMarginPercent, isNull);
      expect(scZeroPrice.breakEvenSellableKg, isNull);
      expect(scZeroPrice.outcomeStatus, SpaceProfitOutcomeStatus.loss);

      final zeroManualYield = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: bedPlan,
        input: SpaceEconomicsInput(
          operationalCosts: buildCompleteBedenganCosts(),
          marketableConfig: const SpaceMarketableYieldConfig(
            marketablePercent: 100,
            postHarvestLossPercent: 0,
            manualTotalYieldKg: 0,
          ),
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      final scZeroYield = zeroManualYield.scenarios.single;
      expect(scZeroYield.netSellableKg, 0.0);
      expect(scZeroYield.grossRevenueIdr, 0.0);
      expect(scZeroYield.breakEvenPricePerKgIdr, isNull);
      expect(scZeroYield.outcomeStatus, SpaceProfitOutcomeStatus.loss);
    });

    test('8. menolak manualTotalYieldKg > 0 ketika kapasitas tanaman 0', () {
      const zeroCapPlan = SpacePlanResult(
        effectiveAreaSqm: 1.0,
        estimatedPlantCapacity: 0,
        bedCount: 0,
        capacityStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      );

      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: zeroCapPlan,
          input: const SpaceEconomicsInput(
            marketableConfig: SpaceMarketableYieldConfig(
              manualTotalYieldKg: 10,
            ),
            sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('kapasitas tanaman'),
          ),
        ),
      );
    });

    test('9. validasi defensif yield mentah (NaN/negatif), rakVertical sewa struktur, dan round-trip JSON penuh', () {
      // Yield mentah negatif / NaN pada SpacePlanResult ditolak
      const badNegYieldPlan = SpacePlanResult(
        estimatedPlantCapacity: 10,
        estimatedYieldMinGram: -100,
        yieldBasis: SpaceYieldBasis.perPlantGram,
      );
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: badNegYieldPlan,
          input: const SpaceEconomicsInput(),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      const badNanYieldPlan = SpacePlanResult(
        estimatedPlantCapacity: 10,
        estimatedYieldRefGram: double.nan,
        yieldBasis: SpaceYieldBasis.perPlantGram,
      );
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: badNanYieldPlan,
          input: const SpaceEconomicsInput(),
        ),
        throwsA(isA<SpaceValidationException>()),
      );

      // rakVertical menerima structureRental untuk memenuhi rackStructure + warning jika ganda dengan rackOrStructure
      const rakPlan = SpacePlanResult(
        effectiveAreaSqm: 4.0,
        estimatedPlantCapacity: 20,
        containerCount: 20,
      );
      final rakRented = economics.calculateEconomics(
        method: SpaceCultivationMethod.rakVertical,
        planResult: rakPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 's',
              name: 'Bibit',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              unitCostIdr: 20000,
            ),
            SpaceOperationalCostItem(
              id: 'm',
              name: 'Media',
              category: SpaceOperationalCostCategory.growingMedia,
              unitCostIdr: 30000,
            ),
            SpaceOperationalCostItem(
              id: 'f',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              unitCostIdr: 20000,
            ),
            SpaceOperationalCostItem(
              id: 'w',
              name: 'Air',
              category: SpaceOperationalCostCategory.waterAndElectricity,
              unitCostIdr: 10000,
            ),
            SpaceOperationalCostItem(
              id: 'l',
              name: 'Tenaga',
              category: SpaceOperationalCostCategory.labor,
              unitCostIdr: 40000,
            ),
            SpaceOperationalCostItem(
              id: 'c',
              name: 'Pot Sekali Pakai',
              category: SpaceOperationalCostCategory.disposableContainer,
              unitCostIdr: 15000,
            ),
            SpaceOperationalCostItem(
              id: 'r-rent',
              name: 'Sewa Rak Vertikal',
              category: SpaceOperationalCostCategory.structureRental,
              unitCostIdr: 50000,
            ),
          ],
        ),
      );
      expect(rakRented.costCompleteness, SpaceCostCompleteness.complete);

      final rakDouble = economics.calculateEconomics(
        method: SpaceCultivationMethod.rakVertical,
        planResult: rakPlan,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'r-rent',
              name: 'Sewa Rak',
              category: SpaceOperationalCostCategory.structureRental,
              unitCostIdr: 50000,
            ),
          ],
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'r-own',
              name: 'Rak Milik Sendiri',
              category: SpaceInvestmentCategory.rackOrStructure,
              purchaseCostIdr: 500000,
              usableCycles: 5,
              assetAllocationPercent: 100,
              sharedAssetGroupId: 'rak-1',
            ),
          ],
        ),
      );
      expect(
        rakDouble.warnings.any((w) => w.contains('penghitungan ganda')),
        isTrue,
      );

      // Round-trip JSON penuh seluruh field detail SpaceEconomicsResult
      final baseRec = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Roundtrip Detail Penuh',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'full-rt-1',
        createdAt: DateTime(2026, 11, 30, 17, 0),
      );
      final attached = economics.attachEconomicsToRecord(
        baseRec,
        SpaceEconomicsInput(
          operationalCosts: [
            ...buildCompleteBedenganCosts(),
            const SpaceOperationalCostItem(
              id: 'pkg',
              name: 'Kemasan',
              category: SpaceOperationalCostCategory.packaging,
              basisUnit: SpaceCostBasisUnit.perKgSellable,
              unitCostIdr: 1000,
            ),
          ],
          sellingPrice: const SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );

      final restored = SpacePlanRecord.fromJson(attached.toJson());
      final rEco = restored.economicsResult!;
      expect(rEco.isMarketablePercentAssumed, isTrue);
      expect(rEco.isPostHarvestLossAssumed, isTrue);
      expect(rEco.costRequirementChecks.length, 8);
      expect(
        rEco.operationalBreakdowns.firstWhere((b) => b.itemId == 'pkg').basisUnit,
        SpaceCostBasisUnit.perKgSellable,
      );
      expect(
        rEco.operationalBreakdowns.firstWhere((b) => b.itemId == 'pkg').isPerKgRate,
        isTrue,
      );
      expect(
        rEco.scenarios.first.displayOutcomeLabel,
        attached.economicsResult!.scenarios.first.displayOutcomeLabel,
      );
      expect(
        rEco.scenarios.first.isProvisionalBecausePartialCost,
        attached.economicsResult!.scenarios.first.isProvisionalBecausePartialCost,
      );
    });
  });

  group('Tahap 3B-3.4D: Validasi konsistensi atribut aset bersama lintas rencana paralel', () {
    SpacePlanRecord buildRecordWithInvestments({
      required String id,
      required String title,
      required List<SpaceInvestmentCostItem> investments,
    }) {
      final base = planner.createPlanRecord(
        SpacePlanRequest(
          title: title,
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: id,
        createdAt: DateTime(2026, 11, 30),
      );
      return economics.attachEconomicsToRecord(
        base,
        SpaceEconomicsInput(investmentCosts: investments),
      );
    }

    test('1. grup aset dengan data identik lintas rencana paralel valid tanpa konflik', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-a',
            name: 'Greenhouse Utama',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 12000000,
            salvageValueIdr: 1000000,
            usableCycles: 20,
            assetAllocationPercent: 60,
            sharedAssetGroupId: 'gh-utama',
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-b',
            name: 'Greenhouse Utama',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 12000000,
            salvageValueIdr: 1000000,
            usableCycles: 20,
            assetAllocationPercent: 40,
            sharedAssetGroupId: 'gh-utama',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isTrue);
      expect(res.errors, isEmpty);
      expect(res.conflicts, isEmpty);
      expect(res.totalAllocationPercentByGroup['gh-utama'], closeTo(100.0, 1e-6));
    });

    test('2. harga pembelian berbeda dalam satu grup menghasilkan status tidak valid dan konflik purchaseCostIdr', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-p1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-a',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-1',
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-p2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-b',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 12000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-1',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isFalse);
      expect(res.conflicts.length, 1);
      expect(res.conflicts.single.groupId, 'gh-1');
      expect(res.conflicts.single.attributeName, 'purchaseCostIdr');
      expect(res.errors.single, contains('purchaseCostIdr'));
    });

    test('3. nilai sisa berbeda dalam satu grup menghasilkan status tidak valid dan konflik salvageValueIdr', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-s1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-a',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 500000,
            usableCycles: 10,
            assetAllocationPercent: 40,
            sharedAssetGroupId: 'gh-salv',
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-s2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-b',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 1500000,
            usableCycles: 10,
            assetAllocationPercent: 40,
            sharedAssetGroupId: 'gh-salv',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isFalse);
      expect(res.conflicts.single.attributeName, 'salvageValueIdr');
      expect(res.errors.single, contains('salvageValueIdr'));
    });

    test('4. kategori aset berbeda dalam satu grup menghasilkan status tidak valid dan konflik category', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-c1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'a-1',
            name: 'Instalasi',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 3000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'aset-x',
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-c2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'a-2',
            name: 'Instalasi',
            category: SpaceInvestmentCategory.cultivationEquipment,
            purchaseCostIdr: 3000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'aset-x',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isFalse);
      expect(res.conflicts.single.attributeName, 'category');
      expect(res.errors.single, contains('category'));
    });

    test('5. usableCycles dan parameter umur manfaat berbeda dalam satu grup menghasilkan konflik', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-u1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p-1',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 2000000,
            salvageValueIdr: 0,
            usableCycles: 8,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-1',
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-u2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p-2',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 2000000,
            salvageValueIdr: 0,
            usableCycles: 12,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-1',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isFalse);
      expect(res.conflicts.single.attributeName, 'usableCycles');
      expect(res.errors.single, contains('usableCycles'));

      // Juga uji konflik dalam 1 input (intra-plan) dengan usableCycles berbeda -> lempar SpaceValidationException.
      final bedPlan = buildHamdaniFullCyclePlan();
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'same-1',
                name: 'Pompa Sisi A',
                category: SpaceInvestmentCategory.irrigationSystem,
                purchaseCostIdr: 2000000,
                usableCycles: 8,
                assetAllocationPercent: 40,
                sharedAssetGroupId: 'pompa-intra',
              ),
              SpaceInvestmentCostItem(
                id: 'same-2',
                name: 'Pompa Sisi B',
                category: SpaceInvestmentCategory.irrigationSystem,
                purchaseCostIdr: 2000000,
                usableCycles: 10,
                assetAllocationPercent: 40,
                sharedAssetGroupId: 'pompa-intra',
              ),
            ],
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            contains('usableCycles'),
          ),
        ),
      );
    });

    test('6. ID grup dengan perbedaan huruf besar/kecil dan spasi tetap terdeteksi sebagai satu grup', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-case1',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-a',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: '  GH-Utama  ',
          ),
        ],
      );
      final rec2Identical = buildRecordWithInvestments(
        id: 'd-case2',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-b',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-utama',
          ),
        ],
      );
      final rec3Conflict = buildRecordWithInvestments(
        id: 'd-case3',
        title: 'Blok C',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-c',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 15000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 30,
            sharedAssetGroupId: 'Gh-Utama ',
          ),
        ],
      );

      final validNorm = economics.validateSharedAssetAllocations([rec1, rec2Identical]);
      expect(validNorm.isValid, isTrue);
      expect(validNorm.totalAllocationPercentByGroup.keys, ['gh-utama']);
      expect(validNorm.totalAllocationPercentByGroup['gh-utama'], closeTo(100.0, 1e-6));

      final conflictNorm = economics.validateSharedAssetAllocations([rec1, rec3Conflict]);
      expect(conflictNorm.isValid, isFalse);
      expect(conflictNorm.conflicts.single.groupId, 'gh-utama');
      expect(conflictNorm.conflicts.single.attributeName, 'purchaseCostIdr');
    });

    test('7. grup aset tanpa ID dilewati dari penjumlahan grup dan memunculkan warning untuk aset bersama', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-noid1',
        title: 'Blok Tanpa ID 1',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p1',
            name: 'Sprayer Bersama',
            category: SpaceInvestmentCategory.cultivationEquipment,
            purchaseCostIdr: 800000,
            usableCycles: 5,
            assetAllocationPercent: 50,
            sharedAssetGroupId: null,
          ),
        ],
      );
      final rec2 = buildRecordWithInvestments(
        id: 'd-noid2',
        title: 'Blok Tanpa ID 2',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p2',
            name: 'Pompa Spasi Kosong',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 1500000,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: '   ',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isTrue);
      expect(res.totalAllocationPercentByGroup, isEmpty);
      expect(res.conflicts, isEmpty);
      expect(res.warnings.length, 2);
    });

    test('8. beberapa grup aset berbeda dievaluasi independen satu sama lain', () {
      final rec1 = buildRecordWithInvestments(
        id: 'd-m1',
        title: 'Blok 1',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh1',
            name: 'Greenhouse 1',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 15000000,
            salvageValueIdr: 1000000,
            usableCycles: 20,
            assetAllocationPercent: 60,
            sharedAssetGroupId: 'gh-a',
          ),
          SpaceInvestmentCostItem(
            id: 'ir1',
            name: 'Irigasi 1',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 3000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'irigasi-b',
          ),
        ],
      );
      final rec2AllValid = buildRecordWithInvestments(
        id: 'd-m2',
        title: 'Blok 2',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh2',
            name: 'Greenhouse 1',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 15000000,
            salvageValueIdr: 1000000,
            usableCycles: 20,
            assetAllocationPercent: 40,
            sharedAssetGroupId: 'GH-A',
          ),
          SpaceInvestmentCostItem(
            id: 'ir2',
            name: 'Irigasi 1',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 3000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'Irigasi-B',
          ),
        ],
      );
      final rec2OneConflict = buildRecordWithInvestments(
        id: 'd-m3',
        title: 'Blok 3',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh3',
            name: 'Greenhouse 1',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 15000000,
            salvageValueIdr: 1000000,
            usableCycles: 20,
            assetAllocationPercent: 40,
            sharedAssetGroupId: 'gh-a',
          ),
          SpaceInvestmentCostItem(
            id: 'ir3',
            name: 'Irigasi 1',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 4500000, // konflik harga beli hanya di grup irigasi-b
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'irigasi-b',
          ),
        ],
      );

      final allValid = economics.validateSharedAssetAllocations([rec1, rec2AllValid]);
      expect(allValid.isValid, isTrue);
      expect(allValid.totalAllocationPercentByGroup['gh-a'], closeTo(100.0, 1e-6));
      expect(allValid.totalAllocationPercentByGroup['irigasi-b'], closeTo(100.0, 1e-6));

      final partialConflict = economics.validateSharedAssetAllocations([rec1, rec2OneConflict]);
      expect(partialConflict.isValid, isFalse);
      expect(partialConflict.conflicts.length, 1);
      expect(partialConflict.conflicts.single.groupId, 'irigasi-b');
      expect(partialConflict.conflicts.single.attributeName, 'purchaseCostIdr');
      expect(partialConflict.totalAllocationPercentByGroup['gh-a'], closeTo(100.0, 1e-6));
    });
  });

  group('Tahap 3B-3.4F: Koreksi regresi validasi aset bersama', () {
    SpacePlanRecord buildRawRecord({
      required String id,
      required String title,
      required List<SpaceInvestmentCostItem> investments,
    }) {
      return SpacePlanRecord(
        id: id,
        title: title,
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
        createdAt: DateTime(2026, 11, 30),
        economicsInput: SpaceEconomicsInput(investmentCosts: investments),
      );
    }

    test('1. aset berbayar vs eksplisit Rp0 dalam grup sama terdeteksi konflik (lintas rencana & intra-rencana)', () {
      final paidRec = buildRawRecord(
        id: 'f-1a',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-paid',
            name: 'Greenhouse',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 0,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-shared',
          ),
        ],
      );
      final zeroRec = buildRawRecord(
        id: 'f-1b',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-zero',
            name: 'Greenhouse',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 0,
            isExplicitZero: true,
            sharedAssetGroupId: 'gh-shared',
          ),
        ],
      );

      final cross = economics.validateSharedAssetAllocations([paidRec, zeroRec]);
      expect(cross.isValid, isFalse);
      // Aset eksplisit Rp0 tidak dijumlahkan ke total alokasi -> tetap 50%
      expect(cross.totalAllocationPercentByGroup['gh-shared'], closeTo(50.0, 1e-6));
      final attrNames = cross.conflicts.map((c) => c.attributeName).toSet();
      expect(attrNames, containsAll(['isExplicitZero', 'purchaseCostIdr']));

      // Intra-rencana juga menolak konflik berbayar vs eksplisit Rp0
      final bedPlan = buildHamdaniFullCyclePlan();
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: SpaceEconomicsInput(
            investmentCosts: [
              paidRec.economicsInput!.investmentCosts.single,
              zeroRec.economicsInput!.investmentCosts.single,
            ],
          ),
        ),
        throwsA(
          isA<SpaceValidationException>().having(
            (e) => e.message,
            'message',
            allOf(contains('isExplicitZero'), contains('purchaseCostIdr')),
          ),
        ),
      );
    });

    test('2. aset eksplisit Rp0 dengan harga pembelian negatif, NaN, atau Infinity menghasilkan error validasi', () {
      final negZeroRec = buildRawRecord(
        id: 'f-2a',
        title: 'Blok Negatif',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'bad-neg',
            name: 'GH Negatif',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: -5000,
            isExplicitZero: true,
            sharedAssetGroupId: 'gh-neg',
          ),
        ],
      );
      final nanZeroRec = buildRawRecord(
        id: 'f-2b',
        title: 'Blok NaN',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'bad-nan',
            name: 'GH NaN',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: double.nan,
            isExplicitZero: true,
            sharedAssetGroupId: 'gh-nan',
          ),
        ],
      );

      final resNeg = economics.validateSharedAssetAllocations([negZeroRec]);
      expect(resNeg.isValid, isFalse);
      expect(resNeg.errors.any((e) => e.contains('tidak valid')), isTrue);

      final resNan = economics.validateSharedAssetAllocations([nanZeroRec]);
      expect(resNan.isValid, isFalse);
      expect(resNan.errors.any((e) => e.contains('tidak valid')), isTrue);

      final bedPlan = buildHamdaniFullCyclePlan();
      expect(
        () => economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: negZeroRec.economicsInput!,
        ),
        throwsA(isA<SpaceValidationException>()),
      );
    });

    test('3. alokasi negatif atau > 100% tidak menimbulkan error batas 100% palsu di _validateInputs', () {
      final bedPlan = buildHamdaniFullCyclePlan();

      // Item 1 = 50% (valid), Item 2 = -10% (invalid).
      // Sebelumnya Item 2 fallback 100% -> 50+100 = 150% -> error palsu "melebihi batas 100%"!
      try {
        economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'alloc-ok',
                name: 'GH A',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: 50,
                sharedAssetGroupId: 'gh-alloc',
              ),
              SpaceInvestmentCostItem(
                id: 'alloc-neg',
                name: 'GH B',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: -10,
                sharedAssetGroupId: 'gh-alloc',
              ),
            ],
          ),
        );
        fail('Harusnya melempar SpaceValidationException');
      } on SpaceValidationException catch (e) {
        expect(e.errors.any((m) => m.contains('harus > 0% dan <= 100%')), isTrue);
        expect(e.errors.any((m) => m.contains('melebihi batas 100%')), isFalse);
      }

      // Item 1 = 50% (valid), Item 2 = 120% (invalid) -> tidak memicu error total palsu
      try {
        economics.calculateEconomics(
          method: SpaceCultivationMethod.bedengan,
          planResult: bedPlan,
          input: const SpaceEconomicsInput(
            investmentCosts: [
              SpaceInvestmentCostItem(
                id: 'alloc-ok2',
                name: 'GH A',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: 50,
                sharedAssetGroupId: 'gh-alloc2',
              ),
              SpaceInvestmentCostItem(
                id: 'alloc-over',
                name: 'GH B',
                category: SpaceInvestmentCategory.greenhouseOrShade,
                purchaseCostIdr: 10000000,
                usableCycles: 10,
                assetAllocationPercent: 120,
                sharedAssetGroupId: 'gh-alloc2',
              ),
            ],
          ),
        );
        fail('Harusnya melempar SpaceValidationException');
      } on SpaceValidationException catch (e) {
        expect(e.errors.any((m) => m.contains('harus > 0% dan <= 100%')), isTrue);
        expect(e.errors.any((m) => m.contains('melebihi batas 100%')), isFalse);
      }
    });

    test('4. depreciationBasis berbeda hanya melaporkan konflik depreciationBasis tanpa duplikasi field penyusutan', () {
      final recCycles = buildRawRecord(
        id: 'f-4a',
        title: 'Blok Siklus',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p-a',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 4000000,
            depreciationBasis: SpaceDepreciationBasis.byTotalCycles,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-basis',
          ),
        ],
      );
      final recYears = buildRawRecord(
        id: 'f-4b',
        title: 'Blok Tahun',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'p-b',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 4000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-basis',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([recCycles, recYears]);
      expect(res.isValid, isFalse);
      expect(res.conflicts.length, 1);
      expect(res.conflicts.single.attributeName, 'depreciationBasis');
    });

    test('5 & 6. usefulLifeYears berbeda dan cyclesPerYear berbeda pada mode byUsefulLifeYears terdeteksi', () {
      final recBase = buildRawRecord(
        id: 'f-5a',
        title: 'Blok 1',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-1',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-yr',
          ),
        ],
      );
      final recDiffYears = buildRawRecord(
        id: 'f-5b',
        title: 'Blok 2',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-2',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 3,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-yr',
          ),
        ],
      );
      final recDiffCpy = buildRawRecord(
        id: 'f-6b',
        title: 'Blok 3',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'gh-3',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5,
            cyclesPerYear: 3,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-yr',
          ),
        ],
      );

      final resYears = economics.validateSharedAssetAllocations([recBase, recDiffYears]);
      expect(resYears.isValid, isFalse);
      expect(resYears.conflicts.single.attributeName, 'usefulLifeYears');

      final resCpy = economics.validateSharedAssetAllocations([recBase, recDiffCpy]);
      expect(resCpy.isValid, isFalse);
      expect(resCpy.conflicts.single.attributeName, 'cyclesPerYear');
    });

    test('7. field penyusutan tidak aktif yang berbeda tidak menimbulkan konflik palsu', () {
      // Keduanya byTotalCycles dengan usableCycles == 10, tapi stale usefulLifeYears/cyclesPerYear berbeda.
      final recA = buildRawRecord(
        id: 'f-7a',
        title: 'Blok A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'a',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byTotalCycles,
            usableCycles: 10,
            usefulLifeYears: 5, // stale / tidak aktif
            cyclesPerYear: 2, // stale / tidak aktif
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-stale',
          ),
        ],
      );
      final recB = buildRawRecord(
        id: 'f-7b',
        title: 'Blok B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'b',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byTotalCycles,
            usableCycles: 10,
            usefulLifeYears: null,
            cyclesPerYear: null,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-stale',
          ),
        ],
      );
      expect(economics.validateSharedAssetAllocations([recA, recB]).isValid, isTrue);

      // Keduanya byUsefulLifeYears (5 thn x 2), tapi stale usableCycles berbeda.
      final recC = buildRawRecord(
        id: 'f-7c',
        title: 'Blok C',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'c',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 2000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usableCycles: 99, // stale / tidak aktif
            usefulLifeYears: 5,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-stale',
          ),
        ],
      );
      final recD = buildRawRecord(
        id: 'f-7d',
        title: 'Blok D',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'd',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 2000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usableCycles: null,
            usefulLifeYears: 5,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'pompa-stale',
          ),
        ],
      );
      expect(economics.validateSharedAssetAllocations([recC, recD]).isValid, isTrue);
    });

    test('8. nilai nullable: null-null valid dan null-terisi terdeteksi konflik', () {
      final recNull1 = buildRawRecord(
        id: 'f-8a',
        title: 'Null 1',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'n1',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: null,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-null',
          ),
        ],
      );
      final recNull2 = buildRawRecord(
        id: 'f-8b',
        title: 'Null 2',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'n2',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: null,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-null',
          ),
        ],
      );
      final recFilled = buildRawRecord(
        id: 'f-8c',
        title: 'Terisi',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'n3',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5,
            cyclesPerYear: 2,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'gh-null',
          ),
        ],
      );

      final bothNull = economics.validateSharedAssetAllocations([recNull1, recNull2]);
      expect(bothNull.isValid, isTrue);
      expect(bothNull.conflicts, isEmpty);

      final nullVsFilled = economics.validateSharedAssetAllocations([recNull1, recFilled]);
      expect(nullVsFilled.isValid, isFalse);
      expect(nullVsFilled.conflicts.single.attributeName, 'usefulLifeYears');
    });

    test('9 & 12. toleransi numerik simetris (<= epsilon valid, > epsilon konflik) dan independen urutan daftar rencana', () {
      // 3 rencana: mid = 100.0, high = mid + 0.8e-9, low = mid - 0.8e-9
      // Rentang max - min = 1.6e-9 > 1e-9 -> WAJIB konflik terlepas urutan!
      // (Pakai skala 100.0 agar ±0.8e-9 berada di atas ULP IEEE-754 double.)
      final rMid = buildRawRecord(
        id: 'f-9m',
        title: 'Mid',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'm',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 100.0,
            usableCycles: 10,
            assetAllocationPercent: 30,
            sharedAssetGroupId: 'gh-eps',
          ),
        ],
      );
      final rHigh = buildRawRecord(
        id: 'f-9h',
        title: 'High',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'h',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 100.0 + 0.8e-9,
            usableCycles: 10,
            assetAllocationPercent: 30,
            sharedAssetGroupId: 'gh-eps',
          ),
        ],
      );
      final rLow = buildRawRecord(
        id: 'f-9l',
        title: 'Low',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'l',
            name: 'GH',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 100.0 - 0.8e-9,
            usableCycles: 10,
            assetAllocationPercent: 30,
            sharedAssetGroupId: 'gh-eps',
          ),
        ],
      );

      final order1 = economics.validateSharedAssetAllocations([rMid, rHigh, rLow]);
      final order2 = economics.validateSharedAssetAllocations([rLow, rMid, rHigh]);
      final order3 = economics.validateSharedAssetAllocations([rHigh, rLow, rMid]);

      expect(order1.isValid, isFalse);
      expect(order2.isValid, isFalse);
      expect(order3.isValid, isFalse);
      expect(order1.conflicts.single.attributeName, 'purchaseCostIdr');
      expect(order2.conflicts.single.attributeName, 'purchaseCostIdr');
      expect(order3.conflicts.single.attributeName, 'purchaseCostIdr');

      // Dalam toleransi: max - min = 0.5e-9 <= 1e-9 -> valid pada semua urutan!
      final rCloseA = buildRawRecord(
        id: 'f-9ca',
        title: 'Close A',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'ca',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 1000.0,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5.0,
            cyclesPerYear: 2.0,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'p-eps-ok',
          ),
        ],
      );
      final rCloseB = buildRawRecord(
        id: 'f-9cb',
        title: 'Close B',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'cb',
            name: 'Pompa',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 1000.0 + 0.5e-9,
            depreciationBasis: SpaceDepreciationBasis.byUsefulLifeYears,
            usefulLifeYears: 5.0 + 0.5e-9,
            cyclesPerYear: 2.0 - 0.5e-9,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'p-eps-ok',
          ),
        ],
      );

      expect(economics.validateSharedAssetAllocations([rCloseA, rCloseB]).isValid, isTrue);
      expect(economics.validateSharedAssetAllocations([rCloseB, rCloseA]).isValid, isTrue);
    });

    test('10. konflik multi-atribut dalam satu grup tercatat lengkap di conflicts dan errors', () {
      final rec1 = buildRawRecord(
        id: 'f-10a',
        title: 'Blok 1',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'x1',
            name: 'Aset',
            category: SpaceInvestmentCategory.greenhouseOrShade,
            purchaseCostIdr: 10000000,
            salvageValueIdr: 500000,
            usableCycles: 10,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'multi-conf',
          ),
        ],
      );
      final rec2 = buildRawRecord(
        id: 'f-10b',
        title: 'Blok 2',
        investments: const [
          SpaceInvestmentCostItem(
            id: 'x2',
            name: 'Aset',
            category: SpaceInvestmentCategory.irrigationSystem,
            purchaseCostIdr: 12000000,
            salvageValueIdr: 1000000,
            usableCycles: 8,
            assetAllocationPercent: 50,
            sharedAssetGroupId: 'multi-conf',
          ),
        ],
      );

      final res = economics.validateSharedAssetAllocations([rec1, rec2]);
      expect(res.isValid, isFalse);
      final conflictAttrs = res.conflicts.map((c) => c.attributeName).toSet();
      expect(
        conflictAttrs,
        equals({'category', 'purchaseCostIdr', 'salvageValueIdr', 'usableCycles'}),
      );
      expect(res.errors.length, 4);
    });

    test('11. backward compatibility constructor SpaceSharedAssetValidationResult', () {
      const legacyEmpty = SpaceSharedAssetValidationResult();
      expect(legacyEmpty.isValid, isTrue);
      expect(legacyEmpty.totalAllocationPercentByGroup, isEmpty);
      expect(legacyEmpty.errors, isEmpty);
      expect(legacyEmpty.warnings, isEmpty);
      expect(legacyEmpty.conflicts, isEmpty);

      const legacyWithErrors = SpaceSharedAssetValidationResult(
        totalAllocationPercentByGroup: {'gh': 120.0},
        errors: ['Melebihi 100%'],
      );
      expect(legacyWithErrors.isValid, isFalse);
      expect(legacyWithErrors.warnings, isEmpty);
      expect(legacyWithErrors.conflicts, isEmpty);
    });
  });
}
