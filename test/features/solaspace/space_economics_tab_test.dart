import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';

Widget _wrapApp(Widget home) {
  return MaterialApp(home: home);
}

Future<void> _scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _scrollToAndEnter(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

void main() {
  const planner = SpacePlannerService();
  const economics = SpaceEconomicsService();
  const storage = SpaceStorageService();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  SpacePlanRecord buildHamdaniRecord({String id = 'plan-hamdani-econ'}) {
    // 400x280 cm, furrow 40 cm -> 2 bedengan, 40 tanaman, ref yield = 24.32 kg.
    return planner.createPlanRecord(
      const SpacePlanRequest(
        title: 'Kentang Atlantik Ekonomi',
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
        specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
        furrowWidthCm: 40,
      ),
      id: id,
    );
  }

  group('1. CRUD biaya operasional, investasi, explicit zero & penyimpanan', () {
    testWidgets(
        'CRUD biaya operasional (tambah, edit, hapus) dan explicit zero tersimpan serta tidak mengubah kapasitas',
        (tester) async {
      final record = buildHamdaniRecord(id: 'econ-op-crud');
      await storage.upsertRecord(record);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: record, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      // Awal: biaya kosong & checklist bedengan menunjukkan biaya inti belum diisi
      expect(find.text('BIAYA KOSONG'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Checklist Kelengkapan Biaya (Bedengan)'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Biaya Inti Belum Diisi'), findsWidgets);

      // 1. Tambah biaya operasional (Benih per tanaman Rp1.500 -> 40 * 1.500 = Rp60.000)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_add_op_button')),
      );
      await tester.enterText(
        find.byKey(const Key('space_op_name_field')),
        'Benih Kentang',
      );
      await tester.tap(find.byKey(const Key('space_op_basis_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Per Tanaman').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('space_op_unit_cost_field')),
        '1500',
      );
      await tester.tap(find.byKey(const Key('space_op_save_button')));
      await tester.pumpAndSettle();

      var saved = (await storage.loadRecords()).first;
      expect(saved.economicsInput!.operationalCosts, hasLength(1));
      expect(
        saved.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(60000.0, 1e-6),
      );
      expect(saved.economicsResult!.costCompleteness, SpaceCostCompleteness.partial);
      expect(find.text('Benih Kentang'), findsOneWidget);
      expect(find.text('Rp60.000/siklus'), findsOneWidget);

      // 2. Edit biaya operasional -> ubah harga menjadi Rp2.000 (40 * 2.000 = Rp80.000)
      final itemId = saved.economicsInput!.operationalCosts.first.id;
      await _scrollToAndTap(
        tester,
        find.byKey(Key('space_econ_edit_op_$itemId')),
      );
      await tester.enterText(
        find.byKey(const Key('space_op_unit_cost_field')),
        '2000',
      );
      await tester.tap(find.byKey(const Key('space_op_save_button')));
      await tester.pumpAndSettle();

      saved = (await storage.loadRecords()).first;
      expect(
        saved.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(80000.0, 1e-6),
      );
      expect(find.text('Rp80.000/siklus'), findsOneWidget);

      // 3. Tambah biaya Explicit Zero (Tenaga Kerja sendiri Rp0)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_add_op_button')),
      );
      await tester.enterText(
        find.byKey(const Key('space_op_name_field')),
        'Tenaga Kerja Sendiri',
      );
      await tester.tap(find.byKey(const Key('space_op_category_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tenaga Kerja').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('space_op_explicit_zero_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('space_op_save_button')));
      await tester.pumpAndSettle();

      saved = (await storage.loadRecords()).first;
      expect(saved.economicsInput!.operationalCosts, hasLength(2));
      expect(
        saved.economicsInput!.operationalCosts.last.isExplicitZero,
        isTrue,
      );
      expect(find.text('Eksplisit Rp0'), findsWidgets);

      // 4. Hapus item pertama
      await _scrollToAndTap(
        tester,
        find.byKey(Key('space_econ_delete_op_$itemId')),
      );

      saved = (await storage.loadRecords()).first;
      expect(saved.economicsInput!.operationalCosts, hasLength(1));
      expect(saved.economicsInput!.operationalCosts.first.name, 'Tenaga Kerja Sendiri');
      // Kapasitas tidak berubah sedikit pun
      expect(saved.result!.estimatedPlantCapacity, 40);
      expect(saved.result!.bedCount, 2);
    });

    testWidgets(
        'CRUD biaya investasi memisahkan harga beli penuh, alokasi aset, dan penyusutan per siklus',
        (tester) async {
      final record = buildHamdaniRecord(id: 'econ-inv-crud');
      await storage.upsertRecord(record);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: record, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      // Tambah investasi: Sprayer Rp2.000.000, 10 siklus, alokasi 50% -> Rp100.000/siklus
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_add_inv_button')),
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_name_field')),
        'Sprayer Listrik',
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_purchase_field')),
        '2000000',
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_usable_cycles_field')),
        '10',
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_allocation_field')),
        '50',
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_shared_group_field')),
        'sprayer-utama',
      );
      await tester.tap(find.byKey(const Key('space_inv_save_button')));
      await tester.pumpAndSettle();

      var saved = (await storage.loadRecords()).first;
      expect(saved.economicsInput!.investmentCosts, hasLength(1));
      final invSummary = saved.economicsResult!.investmentSummary;
      expect(invSummary.totalFullPurchaseCostIdr, closeTo(2000000.0, 1e-6));
      expect(invSummary.totalAllocatedInitialCapitalIdr, closeTo(1000000.0, 1e-6));
      expect(invSummary.totalAllocationPerCycleIdr, closeTo(100000.0, 1e-6));
      expect(find.text('Rp100.000/siklus'), findsOneWidget);
      expect(find.text('Grup Aset Bersama: sprayer-utama'), findsOneWidget);

      // Edit investasi -> ubah alokasi ke 25% -> Rp50.000/siklus
      final invId = saved.economicsInput!.investmentCosts.first.id;
      await _scrollToAndTap(
        tester,
        find.byKey(Key('space_econ_edit_inv_$invId')),
      );
      await tester.enterText(
        find.byKey(const Key('space_inv_allocation_field')),
        '25',
      );
      await tester.tap(find.byKey(const Key('space_inv_save_button')));
      await tester.pumpAndSettle();

      saved = (await storage.loadRecords()).first;
      expect(
        saved.economicsResult!.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(50000.0, 1e-6),
      );
      expect(find.text('Rp50.000/siklus'), findsOneWidget);

      // Hapus investasi
      await _scrollToAndTap(
        tester,
        find.byKey(Key('space_econ_delete_inv_$invId')),
      );
      saved = (await storage.loadRecords()).first;
      expect(saved.economicsInput!.investmentCosts, isEmpty);
      expect(
        saved.economicsResult!.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(0.0, 1e-6),
      );
    });
  });

  group(
      '2. Surplus sementara, keuntungan bersih, BEP, R/C, asumsi & simulasi manual',
      () {
    testWidgets(
        'biaya parsial + harga menampilkan Surplus Sementara dan asumsi sistem 100%/0%',
        (tester) async {
      final base = buildHamdaniRecord(id: 'econ-partial');
      final partialRecord = economics.attachEconomicsToRecord(
        base,
        const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed-only',
              name: 'Benih Saja',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 50000,
            ),
          ],
          // marketablePercent & postHarvestLossPercent null -> asumsi sistem 100%/0%
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 15000),
        ),
      );
      await storage.upsertRecord(partialRecord);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: partialRecord, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      expect(find.text('ESTIMASI PARSIAL'), findsOneWidget);
      expect(find.text('BIAYA PARSIAL'), findsOneWidget);
      expect(find.text('Surplus / Defisit Sementara'), findsWidgets);
      expect(
        find.text(partialRecord.economicsResult!.scenarios.first.displayOutcomeLabel),
        findsWidgets,
      );

      // Scroll ke peringatan & asumsi domain
      await tester.scrollUntilVisible(
        find.text('Asumsi Analisis Ekonomi'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Peringatan Analisis Ekonomi'), findsOneWidget);
      expect(find.text('Asumsi Analisis Ekonomi'), findsOneWidget);
    });

    testWidgets(
        'biaya lengkap + layak jual/susut + harga menampilkan keuntungan bersih, margin, R/C, BEP & persisten saat dimuat ulang',
        (tester) async {
      final base = buildHamdaniRecord(id: 'econ-complete');
      final completeInput = const SpaceEconomicsInput(
        operationalCosts: [
          SpaceOperationalCostItem(
            id: 'op-seed',
            name: 'Benih Kentang',
            category: SpaceOperationalCostCategory.seedOrSeedling,
            basisUnit: SpaceCostBasisUnit.perPlant,
            unitCostIdr: 1500, // 60.000
          ),
          SpaceOperationalCostItem(
            id: 'op-fert',
            name: 'Pupuk',
            category: SpaceOperationalCostCategory.fertilizer,
            basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
            unitCostIdr: 40000,
          ),
          SpaceOperationalCostItem(
            id: 'op-pest',
            name: 'Pestisida',
            category: SpaceOperationalCostCategory.pestControl,
            basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
            unitCostIdr: 20000,
          ),
          SpaceOperationalCostItem(
            id: 'op-labor',
            name: 'Tenaga Kerja',
            category: SpaceOperationalCostCategory.labor,
            basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
            unitCostIdr: 80000,
          ),
        ],
      );
      final withCosts = economics.attachEconomicsToRecord(base, completeInput);
      await storage.upsertRecord(withCosts);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: withCosts, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      // Isi layak jual 90%, susut 5%, harga Rp18.000/kg melalui form UI lalu simpan
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_marketable_field')),
        '90',
      );
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_postharvest_field')),
        '5',
      );
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_price_field')),
        '18000',
      );
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_price_location_field')),
        'Pasar Induk',
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_save_yield_price_button')),
      );

      // Muat ulang dari SpaceStorageService & bandingkan dengan SpaceEconomicsService
      final reloaded = (await storage.loadRecords()).first;
      expect(reloaded.economicsResult, isNotNull);
      final econRes = reloaded.economicsResult!;
      expect(econRes.costCompleteness, SpaceCostCompleteness.complete);
      // Karena furrowWidthCm diisi manual (capacityStatus = tervalidasiParsial),
      // SpaceEconomicsService secara konservatif membatasi reliability ke estimasiParsial.
      expect(
        econRes.reliabilityStatus,
        SpaceEconomicReliabilityStatus.estimasiParsial,
      );
      expect(reloaded.economicsInput!.sellingPrice?.location, 'Pasar Induk');

      final refScenario = econRes.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );

      // Muat ulang halaman dengan record dari storage untuk memastikan konsistensi
      await tester.pumpWidget(
        _wrapApp(
          SolaspaceResultPage(
            key: const Key('reloaded_result_page'),
            record: reloaded,
            initialTabIndex: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ESTIMASI PARSIAL'), findsOneWidget);
      expect(find.text('BIAYA INTI LENGKAP'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ringkasan Skenario Hasil Ekonomi'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Keuntungan Bersih'), findsWidgets);
      expect(
        find.text(SpaceUiFormatters.formatRupiah(refScenario.netProfitIdr)),
        findsWidgets,
      );
      expect(
        find.text(
          SpaceUiFormatters.formatDecimal(
            refScenario.revenueCostRatio,
            decimals: 2,
          ),
        ),
        findsWidgets,
      );
      expect(
        find.text(
          SpaceUiFormatters.formatKilograms(refScenario.breakEvenSellableKg),
        ),
        findsWidgets,
      );

      // Verifikasi tab Kapasitas & Panen tidak berubah sedikit pun
      await tester.tap(find.byKey(const Key('space_result_tab_capacity')));
      await tester.pumpAndSettle();
      expect(find.text('40 tanaman'), findsOneWidget);
      expect(find.text('2 bedengan'), findsOneWidget);
    });

    testWidgets(
        'simulasi panen manual (Maftuah ton/ha) menampilkan label SIMULASI MANUAL PENGGUNA tanpa mengubah Yield Guard tab Kapasitas',
        (tester) async {
      final maftuahRecord = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Cabai Gambut Simulasi',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 500, widthCm: 300),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
        id: 'econ-manual-sim',
      );
      final withCost = economics.attachEconomicsToRecord(
        maftuahRecord,
        const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 50000,
            ),
            SpaceOperationalCostItem(
              id: 'fert',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 50000,
            ),
            SpaceOperationalCostItem(
              id: 'pest',
              name: 'Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 25000,
            ),
            SpaceOperationalCostItem(
              id: 'labor',
              name: 'Tenaga Kerja',
              category: SpaceOperationalCostCategory.labor,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 75000,
            ),
          ],
        ),
      );
      await storage.upsertRecord(withCost);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: withCost, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      // Pilih simulasi total lahan 25 kg + harga Rp20.000/kg
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_manual_yield_mode_total')),
      );
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_manual_yield_value_field')),
        '25',
      );
      await _scrollToAndEnter(
        tester,
        find.byKey(const Key('space_econ_price_field')),
        '20000',
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_econ_save_yield_price_button')),
      );

      final saved = (await storage.loadRecords()).first;
      expect(
        saved.economicsResult!.yieldOrigin,
        SpaceYieldInputOrigin.manualUserSimulation,
      );
      expect(
        saved.economicsResult!.reliabilityStatus,
        SpaceEconomicReliabilityStatus.simulasiManual,
      );
      await tester.scrollUntilVisible(
        find.text('Status Keandalan & Ringkasan Biaya'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('SIMULASI MANUAL PENGGUNA'), findsWidgets);

      // Kembali ke tab Kapasitas & Panen -> Yield Guard tetap ton/ha tanpa konversi!
      await tester.tap(find.byKey(const Key('space_result_tab_capacity')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Data Sumber per Hektare (ton/ha)'), findsOneWidget);
      expect(find.text('4,5 ton/ha'), findsOneWidget);
      expect(find.text('9,8 ton/ha'), findsOneWidget);
    });
  });

  group('3. Validasi aset bersama aktif (validateActiveSharedAssetAllocations)',
      () {
    testWidgets(
        'mendeteksi konflik alokasi > 100% antar rencana active dan mengecualikan rencana completed/archived',
        (tester) async {
      final activeA = economics.attachEconomicsToRecord(
        buildHamdaniRecord(id: 'active-a'),
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'inv-a',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 60,
              sharedAssetGroupId: 'gh-blok-1',
            ),
          ],
        ),
      );
      final completedOld = economics
          .attachEconomicsToRecord(
            buildHamdaniRecord(id: 'completed-old'),
            const SpaceEconomicsInput(
              investmentCosts: [
                SpaceInvestmentCostItem(
                  id: 'inv-old',
                  name: 'Greenhouse Bersama',
                  category: SpaceInvestmentCategory.greenhouseOrShade,
                  purchaseCostIdr: 10000000,
                  usableCycles: 10,
                  assetAllocationPercent: 100,
                  sharedAssetGroupId: 'gh-blok-1',
                ),
              ],
            ),
          )
          .copyWith(lifecycleStatus: SpacePlanLifecycleStatus.completed);
      final archivedOld = economics
          .attachEconomicsToRecord(
            buildHamdaniRecord(id: 'archived-old'),
            const SpaceEconomicsInput(
              investmentCosts: [
                SpaceInvestmentCostItem(
                  id: 'inv-arc',
                  name: 'Greenhouse Bersama',
                  category: SpaceInvestmentCategory.greenhouseOrShade,
                  purchaseCostIdr: 9000000,
                  usableCycles: 8,
                  assetAllocationPercent: 100,
                  sharedAssetGroupId: 'gh-blok-1',
                ),
              ],
            ),
          )
          .copyWith(lifecycleStatus: SpacePlanLifecycleStatus.archived);

      // 1. Hanya activeA (60%) + completedOld (100%) + archivedOld (100%) -> valid, tidak ada konflik!
      await storage.saveRecords([activeA, completedOld, archivedOld]);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: activeA, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('space_econ_shared_asset_banner')),
        findsNothing,
      );

      // 2. Tambahkan rencana activeB (50%) di grup sama -> total aktif 110% -> konflik tampil!
      final activeB = economics.attachEconomicsToRecord(
        buildHamdaniRecord(id: 'active-b'),
        const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'inv-b',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'gh-blok-1',
            ),
          ],
        ),
      );
      await storage.saveRecords([activeA, activeB, completedOld, archivedOld]);

      await tester.pumpWidget(
        _wrapApp(SolaspaceResultPage(record: activeB, initialTabIndex: 1)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('space_econ_shared_asset_banner')),
        findsOneWidget,
      );
      expect(find.text('Konflik Alokasi Aset Bersama'), findsOneWidget);
      expect(find.textContaining('110%'), findsOneWidget);
    });
  });
}
