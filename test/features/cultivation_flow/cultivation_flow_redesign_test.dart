import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/pages/cultivation_flow_page.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_flow_evaluator.dart';
import 'package:solaterra/features/plants/pages/plant_detail_page.dart';
import 'package:solaterra/features/plants/pages/plants_catalog_page.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/pages/solagrow_redesign_page.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solaseed/services/seed_controller.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('1. Standar tepat 7 komoditas konsisten & migrasi nama lama bekerja', () {
    expect(SolaterraCropCatalog.all.length, 7);
    expect(
      SolaterraCropCatalog.all.map((e) => e.displayName).toList(),
      [
        'Cabai Merah Besar',
        'Cabai Rawit',
        'Tomat Determinate',
        'Tomat Indeterminate',
        'Terong Ungu',
        'Kentang Konsumsi',
        'Paprika',
      ],
    );

    // Migrasi kompatibilitas data lama (5 komoditas)
    expect(
      SolaterraCropCatalog.resolveCropId('Cabai'),
      SpaceCropId.cabaiMerahBesar,
    );
    expect(
      SolaterraCropCatalog.resolveCropId('Tomat'),
      SpaceCropId.tomatDeterminate,
    );
    expect(
      SolaterraCropCatalog.resolveCropId('Terong'),
      SpaceCropId.terongUngu,
    );
    expect(
      SolaterraCropCatalog.resolveCropId('Kentang'),
      SpaceCropId.kentangKonsumsi,
    );
    expect(
      SolaterraCropCatalog.resolveCropId('Paprika'),
      SpaceCropId.paprika,
    );

    // Setiap komoditas punya panduan perawatan spesifik (bukan identik generik)
    final uniqueFirstGuides = SolaterraCropCatalog.all
        .map((c) => c.careGuides.first)
        .toSet();
    expect(uniqueFirstGuides.length, 7);
  });

  test(
    '2. Konteks budidaya aktif diteruskan dari SOLASPACE ke SOLASEED & SOLASOIL',
    () async {
      const ctxService = CultivationContextService();
      await ctxService.setActivePlan(
        cropId: SpaceCropId.terongUngu,
        planId: 'plan_terong_1',
        planTitle: 'Bedengan Terong Utara',
      );

      final seedController = SeedController();
      await seedController.initialize();
      expect(seedController.selectedCrop, SpaceCropId.terongUngu);
      seedController.dispose();

      final soilController = SoilController();
      await soilController.initialize();
      expect(soilController.input.cropId, SpaceCropId.terongUngu);
      soilController.dispose();
    },
  );

  test(
    '3. CultivationFlowEvaluator mengevaluasi urutan 1–7 & status progres secara jujur',
    () {
      const evaluator = CultivationFlowEvaluator();
      final emptySummary = evaluator.evaluate(
        snapshot: DashboardSnapshot.empty(),
        context: const CultivationContext(),
      );

      expect(
        emptySummary.stages.map((s) => s.id).toList(),
        [
          CultivationStageId.solaspace,
          CultivationStageId.solasoil,
          CultivationStageId.solaseed,
          CultivationStageId.solagrow,
          CultivationStageId.solaclimate,
          CultivationStageId.solacare,
          CultivationStageId.solaharvest,
        ],
      );
      expect(emptySummary.completedCount, 0);
      expect(emptySummary.nextRecommendedStage.id, CultivationStageId.solaspace);

      // Tanaman dipantau tanpa catatan pertumbuhan -> SOLAGROW = inProgress
      final partialSnapshot = DashboardSnapshot(
        loadedAt: DateTime(2026, 12, 3),
        growHarvest: GrowHarvestSummary(
          monitoredPlants: [
            InsightGrowPlant(
              name: 'Cabai Merah Besar',
              plantingDate: DateTime(2026, 11, 20),
              currentHeightCm: 12.0,
              note: '',
              history: const [],
            ),
          ],
        ),
        manualSpacePlans: const [],
        aiGardenPlans: const [],
        soilAnalyses: const [],
        careRecords: const [],
        climateHistory: const [],
        activityLog: const [],
      );
      final partialSummary = evaluator.evaluate(
        snapshot: partialSnapshot,
        context: const CultivationContext(),
      );
      expect(
        partialSummary.stageById(CultivationStageId.solagrow).status,
        CultivationStageStatus.inProgress,
      );
    },
  );

  testWidgets(
    '4. PlantsCatalogPage menampilkan 7 komoditas & membuka halaman detail',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const MaterialApp(home: PlantsCatalogPage()));
      await tester.pumpAndSettle();

      expect(find.text('Katalog Tanaman'), findsOneWidget);
      expect(find.text('Cabai Merah Besar'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('plant_catalog_card_cabaiMerahBesar')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SolaterraPlantDetailPage), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Fase Pertumbuhan & Estimasi Panen'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Fase Pertumbuhan & Estimasi Panen'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Panduan Perawatan Spesifik'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Panduan Perawatan Spesifik'), findsOneWidget);
    },
  );

  testWidgets(
    '5. SolagrowRedesignPage membaca data lama (Cabai) tanpa rusak & mendukung pencatatan pertumbuhan',
    (tester) async {
      // Simulasikan data lama sebelum redesign ('Cabai' tanpa cropId)
      SharedPreferences.setMockInitialValues({
        'solagrow_records': jsonEncode([
          {
            'name': 'Cabai',
            'plantingDate': DateTime.now()
                .subtract(const Duration(days: 20))
                .toIso8601String(),
            'height': 18.5,
            'note': 'Data lama pengguna',
            'history': [],
          },
        ]),
      });

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const MaterialApp(home: SolagrowRedesignPage()));
      await tester.pumpAndSettle();

      expect(find.text('Tanaman Saya'), findsOneWidget);
      expect(find.text('Cabai'), findsOneWidget);
      expect(find.text('18.5 cm'), findsOneWidget);

      // Buka detail tanaman
      await tester.tap(find.byKey(const Key('solagrow_my_plant_0')));
      await tester.pumpAndSettle();

      expect(find.text('Kondisi & Status Tanaman'), findsOneWidget);
      // Catat pertumbuhan baru
      final logBtn = find.byKey(const Key('solagrow_detail_log_growth'));
      await tester.scrollUntilVisible(
        logBtn,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(logBtn);
      await tester.pump();
      await tester.tap(logBtn);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('solagrow_growth_height_field')),
        '24.0',
      );
      await tester.enterText(
        find.byKey(const Key('solagrow_growth_note_field')),
        'Muncul tunas baru',
      );
      await tester.tap(find.byKey(const Key('solagrow_growth_save_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Jadwal Penyiraman & Perawatan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Jadwal Penyiraman & Perawatan'), findsOneWidget);
      // Pastikan tidak ada sensor fiktif
      expect(find.textContaining('Sensor'), findsNothing);

      final savedPlants = await const SolagrowStorageService().loadPlants();
      expect(savedPlants.length, 1);
      expect(savedPlants.first.height, 24.0);
      expect(savedPlants.first.history.length, 1);
      expect(savedPlants.first.cropId, SpaceCropId.cabaiMerahBesar);
    },
  );

  testWidgets(
    '6. CultivationFlowPage tampil responsif di 360x640 tanpa mengunci modul',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      CultivationStageId? openedStage;
      await tester.pumpWidget(
        MaterialApp(
          home: CultivationFlowPage(
            pageBuilder: (stage) {
              openedStage = stage;
              return Scaffold(body: Text('Opened ${stage.moduleName}'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pusat Budidaya'), findsOneWidget);
      expect(find.text('KOMODITAS AKTIF'), findsNothing);
      expect(find.text('0 / 7 Tahap Selesai'), findsNothing);
      expect(find.text('SOLAFARM'), findsNothing);
      expect(find.text('SOLA FARM'), findsNothing);

      // Pastikan SOLAHARVEST tidak lagi tampil di menu Budidaya
      expect(find.byKey(const Key('cultivation_stage_solaharvest')), findsNothing);
      expect(find.text('SOLAHARVEST'), findsNothing);

      // Pengguna tetap bisa langsung membuka tahap SOLACARE tanpa terkunci
      final careCard = find.byKey(const Key('cultivation_stage_solacare'));
      await tester.scrollUntilVisible(
        careCard,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(careCard);
      await tester.pump();
      await tester.tap(careCard);
      await tester.pumpAndSettle();

      expect(openedStage, CultivationStageId.solacare);
      expect(find.text('Opened SOLACARE'), findsOneWidget);
    },
  );
}
