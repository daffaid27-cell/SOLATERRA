import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';

void main() {
  const storage = SpaceStorageService();
  const planner = SpacePlannerService();
  const economics = SpaceEconomicsService();
  const storageKey = 'solaspace_plan_records';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  SpacePlanResult buildBedenganPlan({
    double lengthCm = 400,
    double widthCm = 280,
  }) {
    // Hamdani (2016) Kentang Atlantik: 400x280 cm, furrow 40 cm -> 2 bedengan, 40 tanaman.
    // Yield: min 450.8 g, ref 608.0 g, max 702.1 g (isFullCycle: true, tervalidasiLangsung).
    return planner.calculatePlan(
      SpacePlanRequest(
        title: 'Kentang Atlantik Hamdani',
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: SpaceDimensions(lengthCm: lengthCm, widthCm: widthCm),
        specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
        furrowWidthCm: 40,
      ),
    );
  }

  SpaceEconomicsInput buildEconomicsInput({
    double seedCostPerPlant = 1500,
    double sellingPricePerKg = 18000,
    String? sharedAssetGroupId,
    double? assetAllocationPercent,
    double assetPurchaseCostIdr = 2000000,
    int assetUsableCycles = 10,
  }) {
    return SpaceEconomicsInput(
      operationalCosts: [
        SpaceOperationalCostItem(
          id: 'op-seed',
          name: 'Benih Kentang',
          category: SpaceOperationalCostCategory.seedOrSeedling,
          basisUnit: SpaceCostBasisUnit.perPlant,
          unitCostIdr: seedCostPerPlant,
          quantityPerBasis: 1,
        ),
        const SpaceOperationalCostItem(
          id: 'op-fert',
          name: 'Pupuk Dasar & Susulan',
          category: SpaceOperationalCostCategory.fertilizer,
          basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
          unitCostIdr: 40000,
          quantityPerBasis: 1,
        ),
        const SpaceOperationalCostItem(
          id: 'op-pest',
          name: 'Pengendalian Hama',
          category: SpaceOperationalCostCategory.pestControl,
          basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
          unitCostIdr: 20000,
          quantityPerBasis: 1,
        ),
        const SpaceOperationalCostItem(
          id: 'op-labor',
          name: 'Tenaga Kerja',
          category: SpaceOperationalCostCategory.labor,
          basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
          unitCostIdr: 80000,
          quantityPerBasis: 1,
        ),
        const SpaceOperationalCostItem(
          id: 'op-pack',
          name: 'Kemasan Karung',
          category: SpaceOperationalCostCategory.packaging,
          basisUnit: SpaceCostBasisUnit.perKgSellable,
          unitCostIdr: 500,
          quantityPerBasis: 1,
        ),
      ],
      investmentCosts: sharedAssetGroupId == null
          ? const []
          : [
              SpaceInvestmentCostItem(
                id: 'inv-sprayer',
                name: 'Sprayer & Irigasi Bersama',
                category: SpaceInvestmentCategory.irrigationSystem,
                purchaseCostIdr: assetPurchaseCostIdr,
                salvageValueIdr: 0,
                depreciationBasis: SpaceDepreciationBasis.byTotalCycles,
                usableCycles: assetUsableCycles,
                sharedAssetGroupId: sharedAssetGroupId,
                assetAllocationPercent: assetAllocationPercent,
              ),
            ],
      marketableConfig: const SpaceMarketableYieldConfig(
        marketablePercent: 90,
        postHarvestLossPercent: 5,
      ),
      sellingPrice: SpaceSellingPriceSpec(
        pricePerUnitIdr: sellingPricePerKg,
        unit: SpacePriceUnit.perKilogram,
        origin: SpacePriceOrigin.userInput,
        location: 'Pasar Induk Bandung',
      ),
    );
  }

  SpacePlanRecord buildRecordWithEconomics({
    required String id,
    String title = 'Rencana Kentang Bedengan',
    DateTime? createdAt,
    SpacePlanLifecycleStatus lifecycleStatus = SpacePlanLifecycleStatus.active,
    DateTime? updatedAt,
    DateTime? archivedAt,
    SpaceEconomicsInput? input,
    String note = 'Catatan awal',
  }) {
    final planResult = buildBedenganPlan();
    final econInput = input ??
        buildEconomicsInput(
          sharedAssetGroupId: 'sprayer-blok-a',
          assetAllocationPercent: 50,
        );
    final baseRecord = SpacePlanRecord(
      id: id,
      title: title,
      cropId: SpaceCropId.kentangKonsumsi,
      method: SpaceCultivationMethod.bedengan,
      dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
      createdAt: createdAt ?? DateTime(2026, 3, 1, 8, 30),
      updatedAt: updatedAt,
      archivedAt: archivedAt,
      lifecycleStatus: lifecycleStatus,
      result: planResult,
      specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
      note: note,
    );
    return economics.attachEconomicsToRecord(baseRecord, econInput);
  }

  group('1. Penyimpanan & round-trip record biasa dan data ekonomi', () {
    test('menyimpan, memuat, dan menghapus record biasa dengan field lengkap',
        () async {
      final planResult = buildBedenganPlan();
      final createdAt = DateTime(2026, 4, 10, 9, 15);
      final record = SpacePlanRecord(
        id: 'plan-basic-1',
        title: 'Lahan Kentang Utara',
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
        createdAt: createdAt,
        result: planResult,
        specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
        note: 'Bedengan musim kemarau',
      );

      final afterAdd = await storage.addRecord(record);
      expect(afterAdd, hasLength(1));

      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(1));

      final item = loaded.first;
      expect(item.id, 'plan-basic-1');
      expect(item.title, 'Lahan Kentang Utara');
      expect(item.cropId, SpaceCropId.kentangKonsumsi);
      expect(item.method, SpaceCultivationMethod.bedengan);
      expect(item.dimensions.lengthCm, 400);
      expect(item.dimensions.widthCm, 280);
      expect(item.createdAt, createdAt);
      expect(item.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(item.isActivePlan, isTrue);
      expect(item.updatedAt, isNull);
      expect(item.archivedAt, isNull);
      expect(item.specId, 'kentang_konsumsi_bedengan_atlantik_hamdani_2016');
      expect(item.result, isNotNull);
      expect(item.result!.estimatedPlantCapacity, 40);
      expect(item.result!.bedCount, 2);
      expect(item.economicsInput, isNull);
      expect(item.economicsResult, isNull);
      expect(item.note, 'Bedengan musim kemarau');

      final afterDelete = await storage.deleteRecord('plan-basic-1');
      expect(afterDelete, isEmpty);
      expect(await storage.loadRecords(), isEmpty);
    });

    test(
        'round-trip penuh economicsInput dan economicsResult lewat SpaceStorageService',
        () async {
      final record = buildRecordWithEconomics(id: 'plan-econ-rt');
      final expectedResult = record.economicsResult!;

      await storage.upsertRecord(record);
      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(1));

      final saved = loaded.first;
      expect(saved.id, 'plan-econ-rt');
      expect(saved.economicsInput, isNotNull);
      expect(saved.economicsResult, isNotNull);

      // Verifikasi field economicsInput
      final savedInput = saved.economicsInput!;
      expect(savedInput.operationalCosts, hasLength(5));
      expect(savedInput.operationalCosts.first.id, 'op-seed');
      expect(savedInput.operationalCosts.first.unitCostIdr, 1500);
      expect(savedInput.investmentCosts, hasLength(1));
      expect(savedInput.investmentCosts.first.sharedAssetGroupId, 'sprayer-blok-a');
      expect(savedInput.investmentCosts.first.assetAllocationPercent, 50);
      expect(savedInput.investmentCosts.first.purchaseCostIdr, 2000000);
      expect(savedInput.marketableConfig.marketablePercent, 90);
      expect(savedInput.marketableConfig.postHarvestLossPercent, 5);
      expect(savedInput.sellingPrice?.pricePerUnitIdr, 18000);
      expect(savedInput.sellingPrice?.location, 'Pasar Induk Bandung');

      // Verifikasi field economicsResult
      final savedRes = saved.economicsResult!;
      expect(savedRes.method, expectedResult.method);
      expect(savedRes.costCompleteness, SpaceCostCompleteness.complete);
      expect(savedRes.reliabilityStatus, expectedResult.reliabilityStatus);
      expect(
        savedRes.baseOperationalCostPerCycleIdr,
        closeTo(expectedResult.baseOperationalCostPerCycleIdr, 1e-6),
      );
      expect(
        savedRes.variableCostPerSellableKgIdr,
        closeTo(expectedResult.variableCostPerSellableKgIdr, 1e-6),
      );
      expect(
        savedRes.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(100000.0, 1e-6), // (2.000.000 / 10) * 50% = 100.000
      );
      expect(savedRes.operationalBreakdowns, hasLength(5));
      expect(savedRes.scenarios, hasLength(3));

      final refBefore = expectedResult.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );
      final refAfter = savedRes.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );
      expect(
        refAfter.netSellableKg,
        closeTo(refBefore.netSellableKg, 1e-6),
      );
      expect(
        refAfter.grossRevenueIdr,
        closeTo(refBefore.grossRevenueIdr!, 1e-6),
      );
      expect(
        refAfter.netProfitIdr,
        closeTo(refBefore.netProfitIdr!, 1e-6),
      );
      expect(
        refAfter.breakEvenSellableKg,
        closeTo(refBefore.breakEvenSellableKg!, 1e-6),
      );
      expect(refAfter.outcomeStatus, refBefore.outcomeStatus);
      expect(savedRes.priceSnapshot?.pricePerUnitIdr, 18000);
    });
  });

  group('2. Kompatibilitas JSON lama & parsing defensif', () {
    test(
        'membaca JSON lama tanpa field ekonomi & lifecycle dengan default active',
        () async {
      final legacyPlanResult = buildBedenganPlan().toJson();
      final legacyPayload = [
        {
          'id': 'legacy-001',
          'title': 'Rencana Lama 2025',
          'cropId': 'kentangKonsumsi',
          'method': 'bedengan',
          'dimensions': {'lengthCm': 400.0, 'widthCm': 280.0},
          'createdAt': '2025-11-15T10:00:00.000',
          'result': legacyPlanResult,
          'specId': 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          'note': 'Disimpan sebelum Tahap 3B-3.5',
        },
        {
          'id': 'legacy-unknown-status',
          'title': 'Status Tidak Dikenal',
          'cropId': 'tomat',
          'method': 'polybag',
          'dimensions': {'lengthCm': 200.0, 'widthCm': 200.0},
          'createdAt': '2025-12-01T08:00:00.000',
          'lifecycleStatus': 'status_asing_di_masa_depan',
          'note': '',
        },
      ];

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode(legacyPayload),
      });

      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(2));

      final first = loaded[0];
      expect(first.id, 'legacy-001');
      expect(first.title, 'Rencana Lama 2025');
      expect(first.cropId, SpaceCropId.kentangKonsumsi);
      expect(first.method, SpaceCultivationMethod.bedengan);
      expect(first.dimensions.lengthCm, 400);
      expect(first.dimensions.widthCm, 280);
      expect(first.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(first.isActivePlan, isTrue);
      expect(first.updatedAt, isNull);
      expect(first.archivedAt, isNull);
      expect(first.economicsInput, isNull);
      expect(first.economicsResult, isNull);
      expect(first.result, isNotNull);
      expect(first.result!.estimatedPlantCapacity, 40);
      expect(first.note, 'Disimpan sebelum Tahap 3B-3.5');

      final second = loaded[1];
      expect(second.id, 'legacy-unknown-status');
      expect(second.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(second.isActivePlan, isTrue);
      expect(
        SpacePlanLifecycleStatus.fromKey(null),
        SpacePlanLifecycleStatus.active,
      );
      expect(
        SpacePlanLifecycleStatus.fromKey('invalid_key'),
        SpacePlanLifecycleStatus.active,
      );
    });

    test(
        'parsing defensif per item melewati item rusak tanpa menghapus record valid',
        () async {
      final validA = buildRecordWithEconomics(
        id: 'valid-a',
        title: 'Rencana Valid A',
      );
      final validB = SpacePlanRecord(
        id: 'valid-b',
        title: 'Rencana Valid B',
        cropId: SpaceCropId.cabaiMerahBesar,
        method: SpaceCultivationMethod.polybag,
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        createdAt: DateTime(2026, 4, 2),
        lifecycleStatus: SpacePlanLifecycleStatus.completed,
        note: 'Tetap selamat',
      );

      final mixedPayload = [
        validA.toJson(),
        'string-korup',
        12345,
        null,
        {'title': 'Tanpa ID'},
        {'id': '   ', 'title': 'ID Spasi Kosong'},
        {
          // Memicu TypeError pada SpacePlanRecord.fromJson karena createdAt bukan String
          'id': 'corrupt-type',
          'title': 'Tanggal Salah Tipe',
          'createdAt': 999999,
        },
        validB.toJson(),
      ];

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode(mixedPayload),
      });

      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(2));
      expect(loaded.map((r) => r.id).toList(), ['valid-a', 'valid-b']);
      expect(loaded[0].economicsResult, isNotNull);
      expect(
        loaded[0].economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(validA.economicsResult!.baseOperationalCostPerCycleIdr, 1e-6),
      );
      expect(loaded[1].title, 'Rencana Valid B');
      expect(loaded[1].lifecycleStatus, SpacePlanLifecycleStatus.completed);
      expect(loaded[1].note, 'Tetap selamat');
    });
  });

  group('3. Perlindungan anti-stale & clear pada SpacePlanRecord.copyWith()', () {
    test(
        'mempertahankan economicsInput & economicsResult saat hanya metadata berubah',
        () {
      final original = buildRecordWithEconomics(id: 'copy-meta');
      final tsUpdated = DateTime(2026, 5, 1, 12, 0);
      final tsArchived = DateTime(2026, 5, 2, 18, 0);

      final updated = original.copyWith(
        title: 'Judul Diperbarui',
        note: 'Catatan diperbarui',
        lifecycleStatus: SpacePlanLifecycleStatus.archived,
        updatedAt: tsUpdated,
        archivedAt: tsArchived,
      );

      expect(updated.title, 'Judul Diperbarui');
      expect(updated.note, 'Catatan diperbarui');
      expect(updated.lifecycleStatus, SpacePlanLifecycleStatus.archived);
      expect(updated.updatedAt, tsUpdated);
      expect(updated.archivedAt, tsArchived);
      expect(updated.economicsInput, same(original.economicsInput));
      expect(updated.economicsResult, same(original.economicsResult));
    });

    test(
        'menghapus economicsResult lama jika economicsInput berubah tanpa result baru',
        () {
      final original = buildRecordWithEconomics(id: 'copy-econ-input');
      expect(original.economicsResult, isNotNull);

      final modifiedInput = buildEconomicsInput(
        seedCostPerPlant: 2500,
        sellingPricePerKg: 20000,
      );
      final updated = original.copyWith(economicsInput: modifiedInput);

      expect(updated.economicsInput, same(modifiedInput));
      expect(updated.economicsResult, isNull);
    });

    test(
        'menghapus economicsResult lama jika result, method, cropId, dimensions, atau specId berubah',
        () {
      final original = buildRecordWithEconomics(id: 'copy-plan-fields');
      expect(original.economicsResult, isNotNull);

      final changedResult = original.copyWith(
        result: buildBedenganPlan(lengthCm: 500, widthCm: 280),
      );
      expect(changedResult.economicsResult, isNull);
      expect(changedResult.economicsInput, same(original.economicsInput));

      final changedMethod = original.copyWith(
        method: SpaceCultivationMethod.polybag,
      );
      expect(changedMethod.economicsResult, isNull);

      final changedCrop =
          original.copyWith(cropId: SpaceCropId.tomatDeterminate);
      expect(changedCrop.economicsResult, isNull);

      final changedDimensions = original.copyWith(
        dimensions: const SpaceDimensions(lengthCm: 500, widthCm: 300),
      );
      expect(changedDimensions.economicsResult, isNull);

      final changedSpecId = original.copyWith(specId: 'spec-lain');
      expect(changedSpecId.economicsResult, isNull);

      final clearedSpecId = original.copyWith(clearSpecId: true);
      expect(clearedSpecId.specId, isNull);
      expect(clearedSpecId.economicsResult, isNull);
    });

    test(
        'menghapus economicsResult saat clearResult: true dan saat result == null',
        () {
      final original = buildRecordWithEconomics(id: 'copy-clear-result');
      final freshResult = original.economicsResult!;

      final cleared = original.copyWith(clearResult: true);
      expect(cleared.result, isNull);
      expect(cleared.economicsResult, isNull);
      expect(cleared.economicsInput, same(original.economicsInput));

      // Meski economicsResult baru diberikan bersamaan, result == null wajib memaksa economicsResult == null.
      final forcedNull = original.copyWith(
        clearResult: true,
        economicsResult: freshResult,
      );
      expect(forcedNull.result, isNull);
      expect(forcedNull.economicsResult, isNull);
    });

    test(
        'menyimpan economicsResult baru ketika diberikan bersamaan dengan economicsInput baru',
        () {
      final original = buildRecordWithEconomics(id: 'copy-both');
      final newInput = buildEconomicsInput(
        seedCostPerPlant: 2000,
        sellingPricePerKg: 22000,
      );
      final newResult = economics.calculateEconomics(
        method: original.method,
        planResult: original.result!,
        input: newInput,
      );

      final updated = original.copyWith(
        economicsInput: newInput,
        economicsResult: newResult,
      );
      expect(updated.economicsInput, same(newInput));
      expect(updated.economicsResult, same(newResult));
      expect(
        updated.economicsResult!.baseOperationalCostPerCycleIdr,
        isNot(equals(original.economicsResult!.baseOperationalCostPerCycleIdr)),
      );

      // Pastikan attachEconomicsToRecord() juga memperbarui keduanya secara konsisten.
      final attached = economics.attachEconomicsToRecord(original, newInput);
      expect(attached.economicsInput, same(newInput));
      expect(attached.economicsResult, isNotNull);
      expect(
        attached.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(newResult.baseOperationalCostPerCycleIdr, 1e-6),
      );
    });

    test(
        'clearEconomicsInput menghapus input & hasil lama; clearEconomicsResult hanya menghapus hasil',
        () {
      final original = buildRecordWithEconomics(id: 'copy-clears');

      final clearedInput = original.copyWith(clearEconomicsInput: true);
      expect(clearedInput.economicsInput, isNull);
      expect(clearedInput.economicsResult, isNull);

      final clearedResultOnly = original.copyWith(clearEconomicsResult: true);
      expect(clearedResultOnly.economicsInput, same(original.economicsInput));
      expect(clearedResultOnly.economicsResult, isNull);
    });
  });

  group('4. Upsert, anti-duplikasi ID, query lifecycle, & updateLifecycleStatus',
      () {
    test('upsertRecord memperbarui record berdasarkan ID tanpa menambah duplikat',
        () async {
      final rec1 = buildRecordWithEconomics(id: 'id-1', title: 'Rencana 1');
      final rec2 = buildRecordWithEconomics(id: 'id-2', title: 'Rencana 2');

      await storage.upsertRecord(rec1);
      await storage.upsertRecord(rec2);

      // Urutan setelah insert di indeks 0: [id-2, id-1]
      var loaded = await storage.loadRecords();
      expect(loaded.map((r) => r.id).toList(), ['id-2', 'id-1']);

      final updatedRec1 = rec1.copyWith(
        title: 'Rencana 1 Revisi',
        note: 'Sudah diperbarui lewat upsert',
      );
      final afterUpsert = await storage.upsertRecord(updatedRec1);

      expect(afterUpsert, hasLength(2));
      expect(afterUpsert.map((r) => r.id).toList(), ['id-2', 'id-1']);
      expect(afterUpsert[1].title, 'Rencana 1 Revisi');
      expect(afterUpsert[1].note, 'Sudah diperbarui lewat upsert');
      expect(afterUpsert[1].economicsResult, isNotNull);

      loaded = await storage.loadRecords();
      expect(loaded, hasLength(2));
      expect(loaded[1].title, 'Rencana 1 Revisi');
      expect(loaded[1].note, 'Sudah diperbarui lewat upsert');
    });

    test(
        'upsertRecord dan addRecord tidak pernah menghasilkan dua record dengan ID sama',
        () async {
      final rec = buildRecordWithEconomics(id: 'dup-id', title: 'Versi 1');
      await storage.addRecord(rec);
      await storage.addRecord(rec.copyWith(title: 'Versi 2'));
      await storage.upsertRecord(rec.copyWith(title: 'Versi 3'));

      var loaded = await storage.loadRecords();
      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'dup-id');
      expect(loaded.first.title, 'Versi 3');

      // Simulasikan data mentah historis yang terlanjur memiliki 2 entri dengan ID sama
      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode([
          rec.copyWith(title: 'Duplikat Lama 1').toJson(),
          rec.copyWith(title: 'Duplikat Lama 2').toJson(),
        ]),
      });

      final deduped = await storage.upsertRecord(rec.copyWith(title: 'Tunggal'));
      expect(deduped, hasLength(1));
      expect(deduped.first.id, 'dup-id');
      expect(deduped.first.title, 'Tunggal');
    });

    test(
        'loadActiveRecords hanya mengembalikan active; loadArchivedRecords mengembalikan completed dan archived',
        () async {
      final activeRec = buildRecordWithEconomics(
        id: 'lc-active',
        title: 'Aktif',
        lifecycleStatus: SpacePlanLifecycleStatus.active,
      );
      final completedRec = buildRecordWithEconomics(
        id: 'lc-completed',
        title: 'Selesai',
        lifecycleStatus: SpacePlanLifecycleStatus.completed,
      );
      final archivedRec = buildRecordWithEconomics(
        id: 'lc-archived',
        title: 'Arsip',
        lifecycleStatus: SpacePlanLifecycleStatus.archived,
        archivedAt: DateTime(2026, 4, 20),
      );

      await storage.saveRecords([activeRec, completedRec, archivedRec]);

      final activeList = await storage.loadActiveRecords();
      expect(activeList, hasLength(1));
      expect(activeList.first.id, 'lc-active');
      expect(activeList.first.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(activeList.first.isActivePlan, isTrue);

      final archivedList = await storage.loadArchivedRecords();
      expect(archivedList, hasLength(2));
      expect(
        archivedList.map((r) => r.id).toList(),
        ['lc-completed', 'lc-archived'],
      );
      expect(
        archivedList[0].lifecycleStatus,
        SpacePlanLifecycleStatus.completed,
      );
      expect(
        archivedList[1].lifecycleStatus,
        SpacePlanLifecycleStatus.archived,
      );
    });

    test(
        'updateLifecycleStatus mengelola updatedAt & archivedAt sambil mempertahankan data ekonomi',
        () async {
      final initial = buildRecordWithEconomics(id: 'lc-flow');
      final initialProfit = initial.economicsResult!.scenarios
          .firstWhere(
            (s) => s.scenarioType == SpaceProfitScenarioType.reference,
          )
          .netProfitIdr!;

      await storage.upsertRecord(initial);

      // 1. active -> archived
      final tArchive = DateTime(2026, 5, 10, 14, 0);
      await storage.updateLifecycleStatus(
        'lc-flow',
        SpacePlanLifecycleStatus.archived,
        changedAt: tArchive,
      );
      var loaded = (await storage.loadRecords()).first;
      expect(loaded.lifecycleStatus, SpacePlanLifecycleStatus.archived);
      expect(loaded.isActivePlan, isFalse);
      expect(loaded.updatedAt, tArchive);
      expect(loaded.archivedAt, tArchive);
      expect(loaded.economicsInput, isNotNull);
      expect(loaded.economicsResult, isNotNull);
      expect(
        loaded.economicsResult!.scenarios
            .firstWhere(
              (s) => s.scenarioType == SpaceProfitScenarioType.reference,
            )
            .netProfitIdr,
        closeTo(initialProfit, 1e-6),
      );

      // 2. archived -> completed (archivedAt harus menjadi null)
      final tComplete = DateTime(2026, 5, 12, 16, 30);
      await storage.updateLifecycleStatus(
        'lc-flow',
        SpacePlanLifecycleStatus.completed,
        changedAt: tComplete,
      );
      loaded = (await storage.loadRecords()).first;
      expect(loaded.lifecycleStatus, SpacePlanLifecycleStatus.completed);
      expect(loaded.updatedAt, tComplete);
      expect(loaded.archivedAt, isNull);
      expect(loaded.economicsInput, isNotNull);
      expect(loaded.economicsResult, isNotNull);

      // 3. completed -> active (archivedAt tetap null)
      final tReactivate = DateTime(2026, 5, 15, 9, 0);
      await storage.updateLifecycleStatus(
        'lc-flow',
        SpacePlanLifecycleStatus.active,
        changedAt: tReactivate,
      );
      loaded = (await storage.loadRecords()).first;
      expect(loaded.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(loaded.isActivePlan, isTrue);
      expect(loaded.updatedAt, tReactivate);
      expect(loaded.archivedAt, isNull);
      expect(loaded.economicsInput, isNotNull);
      expect(loaded.economicsResult, isNotNull);

      // 4. ID tidak ditemukan -> tidak mengubah record yang ada
      final untouched = await storage.updateLifecycleStatus(
        'id-tidak-ada',
        SpacePlanLifecycleStatus.archived,
      );
      expect(untouched, hasLength(1));
      expect(untouched.first.lifecycleStatus, SpacePlanLifecycleStatus.active);
    });
  });

  group('5. Helper integrasi SpaceEconomicsService', () {
    test(
        'recalculateRecordEconomics menghitung ulang hasil identik dari economicsInput tersimpan',
        () async {
      final original = buildRecordWithEconomics(id: 'recalc-1');
      final originalRes = original.economicsResult!;

      // Hapus economicsResult sementara (simulasi anti-stale) sambil simpan ke storage
      final staleRemoved = original.copyWith(clearEconomicsResult: true);
      expect(staleRemoved.economicsResult, isNull);
      expect(staleRemoved.economicsInput, isNotNull);

      await storage.upsertRecord(staleRemoved);
      final loaded = (await storage.loadRecords()).first;

      final recalculated = economics.recalculateRecordEconomics(loaded);
      expect(recalculated.economicsInput, isNotNull);
      expect(recalculated.economicsResult, isNotNull);

      final freshRes = recalculated.economicsResult!;
      expect(freshRes.costCompleteness, originalRes.costCompleteness);
      expect(freshRes.reliabilityStatus, originalRes.reliabilityStatus);
      expect(
        freshRes.baseOperationalCostPerCycleIdr,
        closeTo(originalRes.baseOperationalCostPerCycleIdr, 1e-9),
      );
      expect(
        freshRes.variableCostPerSellableKgIdr,
        closeTo(originalRes.variableCostPerSellableKgIdr, 1e-9),
      );
      expect(
        freshRes.investmentSummary.totalAllocationPerCycleIdr,
        closeTo(originalRes.investmentSummary.totalAllocationPerCycleIdr, 1e-9),
      );

      for (var i = 0; i < originalRes.scenarios.length; i++) {
        expect(
          freshRes.scenarios[i].netSellableKg,
          closeTo(originalRes.scenarios[i].netSellableKg, 1e-9),
        );
        expect(
          freshRes.scenarios[i].netProfitIdr,
          closeTo(originalRes.scenarios[i].netProfitIdr!, 1e-9),
        );
      }

      // Jika economicsInput null atau result null -> economicsResult wajib null
      final noInput = original.copyWith(clearEconomicsInput: true);
      final recalcNoInput = economics.recalculateRecordEconomics(noInput);
      expect(recalcNoInput.economicsResult, isNull);

      final noPlanResult = original.copyWith(clearResult: true);
      final recalcNoPlan = economics.recalculateRecordEconomics(noPlanResult);
      expect(recalcNoPlan.economicsInput, isNotNull);
      expect(recalcNoPlan.economicsResult, isNull);
    });

    test(
        'validateActiveSharedAssetAllocations hanya mengevaluasi rencana active dan mengecualikan completed/archived',
        () async {
      const groupId = 'GH-Utara-01';

      final activeA = buildRecordWithEconomics(
        id: 'active-a',
        title: 'Siklus Aktif A',
        lifecycleStatus: SpacePlanLifecycleStatus.active,
        input: buildEconomicsInput(
          sharedAssetGroupId: groupId,
          assetAllocationPercent: 60,
          assetPurchaseCostIdr: 10000000,
          assetUsableCycles: 10,
        ),
      );
      final activeB = buildRecordWithEconomics(
        id: 'active-b',
        title: 'Siklus Aktif B',
        lifecycleStatus: SpacePlanLifecycleStatus.active,
        input: buildEconomicsInput(
          sharedAssetGroupId: groupId,
          assetAllocationPercent: 40,
          assetPurchaseCostIdr: 10000000,
          assetUsableCycles: 10,
        ),
      );
      // Siklus historis yang sudah selesai/diarsipkan memakai aset sama 100% (wajar lintas waktu)
      // dan bahkan punya nilai aset berbeda dari siklus lama.
      final completedOld = buildRecordWithEconomics(
        id: 'completed-old',
        title: 'Siklus Tahun Lalu (Selesai)',
        lifecycleStatus: SpacePlanLifecycleStatus.completed,
        input: buildEconomicsInput(
          sharedAssetGroupId: groupId,
          assetAllocationPercent: 100,
          assetPurchaseCostIdr: 10000000,
          assetUsableCycles: 10,
        ),
      );
      final archivedOld = buildRecordWithEconomics(
        id: 'archived-old',
        title: 'Rencana Dibatalkan (Arsip)',
        lifecycleStatus: SpacePlanLifecycleStatus.archived,
        archivedAt: DateTime(2026, 1, 10),
        input: buildEconomicsInput(
          sharedAssetGroupId: groupId,
          assetAllocationPercent: 100,
          assetPurchaseCostIdr: 8500000, // berbeda dari siklus aktif
          assetUsableCycles: 8,
        ),
      );

      await storage.saveRecords([activeA, activeB, completedOld, archivedOld]);
      final allStored = await storage.loadRecords();
      expect(allStored, hasLength(4));

      // Validasi khusus rencana aktif -> hanya activeA (60%) + activeB (40%) = 100%, valid!
      final activeValidation =
          economics.validateActiveSharedAssetAllocations(allStored);
      expect(activeValidation.isValid, isTrue);
      expect(activeValidation.errors, isEmpty);
      expect(activeValidation.conflicts, isEmpty);
      expect(
        activeValidation.totalAllocationPercentByGroup['gh-utara-01'],
        closeTo(100.0, 1e-9),
      );

      // Kontras: validateSharedAssetAllocations() pada seluruh daftar mendeteksi 300% + konflik.
      final allValidation = economics.validateSharedAssetAllocations(allStored);
      expect(allValidation.isValid, isFalse);
      expect(
        allValidation.totalAllocationPercentByGroup['gh-utara-01'],
        closeTo(300.0, 1e-9),
      );
      expect(allValidation.conflicts, isNotEmpty);
    });
  });

  group('6. Tahap 3B-3.5D: Integritas record, deduplikasi menyeluruh & lifecycle',
      () {
    test(
        '1. loadRecords() menghapus ID duplikat dan mempertahankan kemunculan pertama',
        () async {
      final firstVersion = buildRecordWithEconomics(
        id: 'dup-load',
        title: 'Versi Pertama Valid',
        note: 'Harus dipertahankan',
      );
      final secondVersion = buildRecordWithEconomics(
        id: 'dup-load',
        title: 'Versi Kedua Duplikat',
        note: 'Harus dibuang',
      );
      final other = buildRecordWithEconomics(
        id: 'rec-lain',
        title: 'Rencana Lain',
        note: 'Tetap ada',
      );

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode([
          // Item korup ber-ID sama tidak boleh memblokir item valid sesudahnya
          {'id': 'dup-load', 'createdAt': 123456},
          firstVersion.toJson(),
          other.toJson(),
          secondVersion.toJson(),
        ]),
      });

      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(2));
      expect(loaded[0].id, 'dup-load');
      expect(loaded[0].title, 'Versi Pertama Valid');
      expect(loaded[0].note, 'Harus dipertahankan');
      expect(loaded[0].economicsResult, isNotNull);
      expect(loaded[1].id, 'rec-lain');
      expect(loaded[1].title, 'Rencana Lain');
      expect(loaded[1].note, 'Tetap ada');
    });

    test('2. saveRecords() tidak menyimpan ID duplikat ke SharedPreferences',
        () async {
      final first = buildRecordWithEconomics(
        id: 'save-dup',
        title: 'Simpan Pertama',
        note: 'Isi pertama',
      );
      final duplicate = buildRecordWithEconomics(
        id: 'save-dup',
        title: 'Simpan Kedua',
        note: 'Isi kedua',
      );
      final second = buildRecordWithEconomics(
        id: 'save-other',
        title: 'Rencana Kedua',
        note: 'Isi lain',
      );

      await storage.saveRecords([first, duplicate, second]);

      final prefs = await SharedPreferences.getInstance();
      final rawDecoded = jsonDecode(prefs.getString(storageKey)!) as List;
      expect(rawDecoded, hasLength(2));
      expect((rawDecoded[0] as Map)['id'], 'save-dup');
      expect((rawDecoded[0] as Map)['title'], 'Simpan Pertama');
      expect((rawDecoded[0] as Map)['note'], 'Isi pertama');
      expect((rawDecoded[1] as Map)['id'], 'save-other');
      expect((rawDecoded[1] as Map)['title'], 'Rencana Kedua');
    });

    test(
        '3. upsertRecord() membersihkan duplikat ID historis yang berbeda dari ID yang diperbarui',
        () async {
      final recA = buildRecordWithEconomics(id: 'id-a', title: 'A Lama');
      final recBFirst = buildRecordWithEconomics(
        id: 'id-b',
        title: 'B Pertama',
        note: 'Pertahankan B1',
      );
      final recBSecond = buildRecordWithEconomics(
        id: 'id-b',
        title: 'B Duplikat',
        note: 'Buang B2',
      );
      final recC = buildRecordWithEconomics(
        id: 'id-c',
        title: 'C Utuh',
        note: 'Tetap di akhir',
      );

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode([
          recA.toJson(),
          recBFirst.toJson(),
          recBSecond.toJson(),
          recC.toJson(),
        ]),
      });

      final updatedA = recA.copyWith(title: 'A Baru', note: 'Diperbarui');
      final result = await storage.upsertRecord(updatedA);

      expect(result, hasLength(3));
      expect(result.map((r) => r.id).toList(), ['id-a', 'id-b', 'id-c']);
      expect(result[0].title, 'A Baru');
      expect(result[0].note, 'Diperbarui');
      expect(result[1].title, 'B Pertama');
      expect(result[1].note, 'Pertahankan B1');
      expect(result[2].title, 'C Utuh');
      expect(result[2].note, 'Tetap di akhir');

      // Pastikan JSON mentah tersimpan juga sudah bersih dari duplikat id-b
      final prefs = await SharedPreferences.getInstance();
      final rawDecoded = jsonDecode(prefs.getString(storageKey)!) as List;
      expect(rawDecoded, hasLength(3));
      expect(
        rawDecoded.map((e) => (e as Map)['id']).toList(),
        ['id-a', 'id-b', 'id-c'],
      );
    });

    test(
        '4. loadActiveRecords() dan loadArchivedRecords() tidak mengembalikan record duplikat',
        () async {
      final activeDup1 = buildRecordWithEconomics(
        id: 'act-1',
        title: 'Aktif Pertama',
        lifecycleStatus: SpacePlanLifecycleStatus.active,
        input: buildEconomicsInput(
          sharedAssetGroupId: 'gh-shared',
          assetAllocationPercent: 60,
        ),
      );
      final activeDup2 = buildRecordWithEconomics(
        id: 'act-1',
        title: 'Aktif Duplikat',
        lifecycleStatus: SpacePlanLifecycleStatus.active,
        input: buildEconomicsInput(
          sharedAssetGroupId: 'gh-shared',
          assetAllocationPercent: 60,
        ),
      );
      final archivedDup1 = buildRecordWithEconomics(
        id: 'arc-1',
        title: 'Arsip Pertama',
        lifecycleStatus: SpacePlanLifecycleStatus.archived,
        archivedAt: DateTime(2026, 4, 1),
      );
      final archivedDup2 = buildRecordWithEconomics(
        id: 'arc-1',
        title: 'Arsip Duplikat',
        lifecycleStatus: SpacePlanLifecycleStatus.archived,
        archivedAt: DateTime(2026, 4, 2),
      );

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode([
          activeDup1.toJson(),
          activeDup2.toJson(),
          archivedDup1.toJson(),
          archivedDup2.toJson(),
        ]),
      });

      final active = await storage.loadActiveRecords();
      expect(active, hasLength(1));
      expect(active.first.id, 'act-1');
      expect(active.first.title, 'Aktif Pertama');

      // Validasi aset bersama tidak menghitung ganda alokasi 60% menjadi 120%
      final assetCheck = economics.validateActiveSharedAssetAllocations(active);
      expect(assetCheck.isValid, isTrue);
      expect(
        assetCheck.totalAllocationPercentByGroup['gh-shared'],
        closeTo(60.0, 1e-9),
      );

      final archived = await storage.loadArchivedRecords();
      expect(archived, hasLength(1));
      expect(archived.first.id, 'arc-1');
      expect(archived.first.title, 'Arsip Pertama');
    });

    test('5. upsertRecord() menolak ID kosong dan ID hanya berisi spasi',
        () async {
      final emptyIdRec = buildRecordWithEconomics(id: '');
      final spaceIdRec = buildRecordWithEconomics(id: '   \t\n  ');

      await expectLater(
        () => storage.upsertRecord(emptyIdRec),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => storage.upsertRecord(spaceIdRec),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => storage.addRecord(spaceIdRec),
        throwsA(isA<ArgumentError>()),
      );

      expect(await storage.loadRecords(), isEmpty);
    });

    test(
        '6. clearEconomicsInput: true bersama economicsResult baru tidak menghasilkan orphan result',
        () {
      final original = buildRecordWithEconomics(id: 'no-orphan');
      final freshResult = original.economicsResult!;

      final updated = original.copyWith(
        clearEconomicsInput: true,
        economicsResult: freshResult,
      );

      expect(updated.economicsInput, isNull);
      expect(updated.economicsResult, isNull);
      expect(updated.result, isNotNull);
    });

    test(
        '7. fromJson() membersihkan economicsResult jika economicsInput tidak tersedia',
        () {
      final original = buildRecordWithEconomics(id: 'json-no-input');
      final rawJson = original.toJson()..remove('economicsInput');

      final parsed = SpacePlanRecord.fromJson(rawJson);
      expect(parsed.id, 'json-no-input');
      expect(parsed.result, isNotNull);
      expect(parsed.result!.estimatedPlantCapacity, 40);
      expect(parsed.economicsInput, isNull);
      expect(parsed.economicsResult, isNull);
    });

    test(
        '8. fromJson() membersihkan economicsResult jika result tidak tersedia',
        () {
      final original = buildRecordWithEconomics(id: 'json-no-result');
      final rawJson = original.toJson()..remove('result');

      final parsed = SpacePlanRecord.fromJson(rawJson);
      expect(parsed.id, 'json-no-result');
      expect(parsed.result, isNull);
      expect(parsed.economicsInput, isNotNull);
      expect(parsed.economicsInput!.operationalCosts, hasLength(5));
      expect(parsed.economicsResult, isNull);
    });

    test(
        '9. clearSpecId: true ketika specId sudah null tidak menginvalidasi hasil ekonomi',
        () {
      final manualPlanResult = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Mode Manual Bedengan',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          bedWidthCm: 100,
          furrowWidthCm: 40,
          plantSpacingCm: 30,
          rowSpacingCm: 40,
          rowsPerBed: 2,
        ),
      );
      final manualBase = SpacePlanRecord(
        id: 'manual-no-spec',
        title: 'Manual Tanpa SpecId',
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
        createdAt: DateTime(2026, 4, 15),
        result: manualPlanResult,
        specId: null,
      );
      final enrichedManual = economics.attachEconomicsToRecord(
        manualBase,
        buildEconomicsInput(),
      );
      expect(enrichedManual.specId, isNull);
      expect(enrichedManual.economicsResult, isNotNull);

      final afterClearNoOp = enrichedManual.copyWith(clearSpecId: true);
      expect(afterClearNoOp.specId, isNull);
      expect(afterClearNoOp.economicsResult, same(enrichedManual.economicsResult));
      expect(
        afterClearNoOp.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(
          enrichedManual.economicsResult!.baseOperationalCostPerCycleIdr,
          1e-9,
        ),
      );

      // Kontras: jika specId sebelumnya terisi, clearSpecId: true wajib menginvalidasi
      final withSpec = buildRecordWithEconomics(id: 'with-spec');
      expect(withSpec.specId, isNotNull);
      final afterRealClear = withSpec.copyWith(clearSpecId: true);
      expect(afterRealClear.specId, isNull);
      expect(afterRealClear.economicsResult, isNull);
    });

    test('10. pengarsipan ulang mempertahankan archivedAt awal secara idempoten',
        () async {
      final initial = buildRecordWithEconomics(id: 'idempotent-archive');
      final initialProfit = initial.economicsResult!.scenarios
          .firstWhere(
            (s) => s.scenarioType == SpaceProfitScenarioType.reference,
          )
          .netProfitIdr!;

      await storage.upsertRecord(initial);

      final tFirstArchive = DateTime(2026, 6, 1, 10, 0);
      await storage.updateLifecycleStatus(
        'idempotent-archive',
        SpacePlanLifecycleStatus.archived,
        changedAt: tFirstArchive,
      );

      final tSecondArchive = DateTime(2026, 6, 5, 15, 30);
      await storage.updateLifecycleStatus(
        'idempotent-archive',
        SpacePlanLifecycleStatus.archived,
        changedAt: tSecondArchive,
      );

      final loaded = (await storage.loadRecords()).first;
      expect(loaded.lifecycleStatus, SpacePlanLifecycleStatus.archived);
      expect(loaded.archivedAt, tFirstArchive);
      expect(loaded.updatedAt, tSecondArchive);
      expect(loaded.economicsInput, isNotNull);
      expect(loaded.economicsResult, isNotNull);
      expect(
        loaded.economicsResult!.scenarios
            .firstWhere(
              (s) => s.scenarioType == SpaceProfitScenarioType.reference,
            )
            .netProfitIdr,
        closeTo(initialProfit, 1e-6),
      );
    });

    test('11. transisi active -> completed -> archived -> active bekerja benar',
        () async {
      final initial = buildRecordWithEconomics(
        id: 'lc-seq',
        title: 'Siklus Berurutan',
      );
      final expectedBaseCost =
          initial.economicsResult!.baseOperationalCostPerCycleIdr;
      await storage.upsertRecord(initial);

      // 1. active -> completed
      final t1 = DateTime(2026, 7, 1, 8, 0);
      await storage.updateLifecycleStatus(
        'lc-seq',
        SpacePlanLifecycleStatus.completed,
        changedAt: t1,
      );
      var current = (await storage.loadRecords()).first;
      expect(current.lifecycleStatus, SpacePlanLifecycleStatus.completed);
      expect(current.isActivePlan, isFalse);
      expect(current.updatedAt, t1);
      expect(current.archivedAt, isNull);
      expect(
        current.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(expectedBaseCost, 1e-6),
      );

      // 2. completed -> archived
      final t2 = DateTime(2026, 7, 2, 9, 0);
      await storage.updateLifecycleStatus(
        'lc-seq',
        SpacePlanLifecycleStatus.archived,
        changedAt: t2,
      );
      current = (await storage.loadRecords()).first;
      expect(current.lifecycleStatus, SpacePlanLifecycleStatus.archived);
      expect(current.isActivePlan, isFalse);
      expect(current.updatedAt, t2);
      expect(current.archivedAt, t2);
      expect(
        current.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(expectedBaseCost, 1e-6),
      );

      // 3. archived -> active
      final t3 = DateTime(2026, 7, 3, 10, 0);
      await storage.updateLifecycleStatus(
        'lc-seq',
        SpacePlanLifecycleStatus.active,
        changedAt: t3,
      );
      current = (await storage.loadRecords()).first;
      expect(current.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(current.isActivePlan, isTrue);
      expect(current.updatedAt, t3);
      expect(current.archivedAt, isNull);
      expect(current.economicsInput, isNotNull);
      expect(
        current.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(expectedBaseCost, 1e-6),
      );
    });

    test('12. deduplikasi tidak mengubah urutan record valid lainnya', () async {
      final r1 = buildRecordWithEconomics(id: 'r-1', title: 'Pertama');
      final r2First = buildRecordWithEconomics(
        id: 'r-2',
        title: 'Kedua Asli',
        note: 'Asli',
      );
      final r3 = buildRecordWithEconomics(id: 'r-3', title: 'Ketiga');
      final r2Dup = buildRecordWithEconomics(
        id: 'r-2',
        title: 'Kedua Duplikat',
        note: 'Duplikat',
      );
      final r4 = buildRecordWithEconomics(id: 'r-4', title: 'Keempat');
      final r1Dup = buildRecordWithEconomics(id: 'r-1', title: 'Pertama Duplikat');

      SharedPreferences.setMockInitialValues({
        storageKey: jsonEncode([
          r1.toJson(),
          r2First.toJson(),
          r3.toJson(),
          r2Dup.toJson(),
          r4.toJson(),
          r1Dup.toJson(),
        ]),
      });

      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(4));
      expect(loaded.map((r) => r.id).toList(), ['r-1', 'r-2', 'r-3', 'r-4']);
      expect(loaded[0].title, 'Pertama');
      expect(loaded[1].title, 'Kedua Asli');
      expect(loaded[1].note, 'Asli');
      expect(loaded[2].title, 'Ketiga');
      expect(loaded[3].title, 'Keempat');
    });
  });
}
