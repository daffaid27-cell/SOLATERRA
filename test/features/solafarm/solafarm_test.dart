// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cultivation_flow/pages/cultivation_flow_page.dart';
import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/services/solafarm_controller.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    '1–6. Alur penuh SOLAFARM: benih, 4 tahap pertumbuhan, perawatan, kuis, misi anti-klaim-ganda, level, badge, panen anti-duplikat & persistensi',
    () async {
      expect(SolaFarmCatalog.seeds.length, 5);
      expect(SolaFarmCatalog.educationTopics.length, 8);

      final ctrl = SolaFarmController(clock: () => DateTime(2026, 12, 3, 9, 0));
      await ctrl.initialize();

      // 1. Buka benih Bayam dengan SOLA Coins (awal 25 coins, Bayam 25 coins)
      final unlockBayam = await ctrl.unlockSeed(FarmSeedId.bayam);
      expect(unlockBayam.success, isTrue);
      expect(ctrl.state.unlockedSeeds.contains(FarmSeedId.bayam), isTrue);

      // 2. Tanam Cabai -> tahap Seed + badge firstPlant
      final planted = await ctrl.plantSeed(FarmSeedId.cabai);
      expect(planted.success, isTrue);
      expect(ctrl.state.activePlant!.stage, FarmGrowthStage.seed);
      expect(ctrl.state.earnedBadges.contains(FarmBadgeId.firstPlant), isTrue);

      // Tidak boleh naik tahap sebelum syarat siram & kuis terpenuhi
      expect(ctrl.canAdvanceStage, isFalse);
      final blockedAdvance = await ctrl.advanceStage();
      expect(blockedAdvance.success, isFalse);

      // 3. Aktivitas Siram + Baca Materi + Kuis #1 -> buka tahap Sprout
      final water1 = await ctrl.performCare(FarmCareActionType.water);
      expect(water1.success, isTrue);

      final read1 = await ctrl.markTopicRead(
        SolaFarmCatalog.educationTopics[0].id,
      );
      expect(read1.success, isTrue);

      final quiz1 = await ctrl.submitQuizAnswer(
        quiz: SolaFarmCatalog.educationTopics[0].quiz,
        selectedIndex: SolaFarmCatalog.educationTopics[0].quiz.correctIndex,
      );
      expect(quiz1.success, isTrue);

      // Anti-farming: menjawab kuis yang sama tidak menambah XP lagi
      final xpAfterQuiz1 = ctrl.state.xp;
      await ctrl.submitQuizAnswer(
        quiz: SolaFarmCatalog.educationTopics[0].quiz,
        selectedIndex: SolaFarmCatalog.educationTopics[0].quiz.correctIndex,
      );
      expect(ctrl.state.xp, xpAfterQuiz1);

      expect(ctrl.canAdvanceStage, isTrue);
      final toSprout = await ctrl.advanceStage();
      expect(toSprout.success, isTrue);
      expect(ctrl.state.activePlant!.stage, FarmGrowthStage.sprout);

      // 4. Syarat Sprout -> Mature: water 2x, fertilize 1x, weed 1x, quiz 2x
      await ctrl.performCare(FarmCareActionType.water);
      await ctrl.performCare(FarmCareActionType.fertilize);
      await ctrl.performCare(FarmCareActionType.weed);
      await ctrl.submitQuizAnswer(
        quiz: SolaFarmCatalog.educationTopics[1].quiz,
        selectedIndex: SolaFarmCatalog.educationTopics[1].quiz.correctIndex,
      );
      final toMature = await ctrl.advanceStage();
      expect(toMature.success, isTrue);
      expect(ctrl.state.activePlant!.stage, FarmGrowthStage.mature);

      // 5. Syarat Mature -> Harvest: water 3x, inspect 1x, quiz 3x
      await ctrl.performCare(FarmCareActionType.water);
      await ctrl.performCare(FarmCareActionType.inspect);
      await ctrl.submitQuizAnswer(
        quiz: SolaFarmCatalog.educationTopics[2].quiz,
        selectedIndex: SolaFarmCatalog.educationTopics[2].quiz.correctIndex,
      );
      expect(
        ctrl.state.earnedBadges.contains(FarmBadgeId.quizScholar),
        isTrue,
      );
      expect(
        ctrl.state.earnedBadges.contains(FarmBadgeId.diligentCaretaker),
        isTrue,
      );

      final toHarvest = await ctrl.advanceStage();
      expect(toHarvest.success, isTrue);
      expect(ctrl.state.activePlant!.stage, FarmGrowthStage.harvest);

      // 6. Misi harian & pencegahan klaim berulang
      final claim1 = await ctrl.claimMission('daily_water_plant');
      expect(claim1.success, isTrue);
      final xpAfterClaim = ctrl.state.xp;
      final claimAgain = await ctrl.claimMission('daily_water_plant');
      expect(claimAgain.success, isFalse);
      expect(ctrl.state.xp, xpAfterClaim);

      // 7. Panen & pencegahan panen berulang
      final harvest1 = await ctrl.harvestActivePlant();
      expect(harvest1.success, isTrue);
      expect(
        ctrl.state.earnedBadges.contains(FarmBadgeId.firstHarvest),
        isTrue,
      );
      expect(ctrl.state.level, greaterThanOrEqualTo(2));

      final coinsAfterHarvest = ctrl.state.solaCoins;
      final harvestAgain = await ctrl.harvestActivePlant();
      expect(harvestAgain.success, isFalse);
      expect(ctrl.state.solaCoins, coinsAfterHarvest);

      // 8. Data permainan terisolasi dari data nyata SOLAGROW & SOLAHARVEST
      expect(await const SolagrowStorageService().loadPlants(), isEmpty);
      expect(await const SolagrowStorageService().loadHarvests(), isEmpty);

      // 9. Persistensi setelah tutup & buka ulang
      final expectedXp = ctrl.state.xp;
      final expectedCoins = ctrl.state.solaCoins;
      final expectedHarvests = ctrl.state.harvestHistory.length;
      ctrl.dispose();

      final reopened = SolaFarmController(
        clock: () => DateTime(2026, 12, 3, 10, 0),
      );
      await reopened.initialize();
      expect(reopened.state.xp, expectedXp);
      expect(reopened.state.solaCoins, expectedCoins);
      expect(reopened.state.harvestHistory.length, expectedHarvests);
      expect(
        reopened.state.claimedMissionIds.contains('daily_water_plant'),
        isTrue,
      );
      reopened.dispose();
    },
  );

  testWidgets(
    '7. UI SolaFarmPage (5 tab, tanam, perawatan, responsif 360x640) & akses dari Beranda (bukan Budidaya)',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Pastikan Pusat Budidaya tidak menampilkan banner KOMODITAS AKTIF maupun SOLAFARM
      await tester.pumpWidget(
        MaterialApp(
          home: CultivationFlowPage(
            pageBuilder: (stage) => Scaffold(body: Text(stage.moduleName)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KOMODITAS AKTIF'), findsNothing);
      expect(find.text('0 / 7 Tahap Selesai'), findsNothing);
      expect(find.text('SOLAFARM'), findsNothing);
      expect(find.text('SOLA FARM'), findsNothing);

      // Buka SOLAFARM dari Beranda (HomePage)
      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      final homeSolaFarm = find.byKey(const Key('home_open_solafarm'));
      await tester.scrollUntilVisible(
        homeSolaFarm,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('home_scroll_view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(homeSolaFarm);
      await tester.pump();
      expect(find.text('SOLAFARM'), findsOneWidget);
      expect(find.text('SOLA FARM'), findsNothing);
      await tester.tap(homeSolaFarm);
      await tester.pumpAndSettle();

      expect(find.text('SOLAFARM'), findsOneWidget);
      expect(find.text('SOLA FARM'), findsNothing);
      expect(find.text('Your Virtual Farming Journey'), findsOneWidget);
      expect(find.byKey(const Key('solafarm_virtual_scene')), findsOneWidget);

      // Tanam Cabai dari UI
      final plantCabaiBtn = find.byKey(const Key('solafarm_plant_seed_cabai'));
      await tester.scrollUntilVisible(
        plantCabaiBtn,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(plantCabaiBtn);
      await tester.pump();
      await tester.tap(plantCabaiBtn);
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const Key('solafarm_myfarm_list')),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Cabai • Seed'), findsOneWidget);

      // Cek 4 tab lainnya (Learn, Missions, Achievements, Community)
      await tester.tap(find.byKey(const Key('solafarm_tab_1')));
      await tester.pumpAndSettle();
      expect(find.text('Memilih Benih Sehat & Seragam'), findsOneWidget);

      await tester.tap(find.byKey(const Key('solafarm_tab_2')));
      await tester.pumpAndSettle();
      expect(find.text('Baca 1 Materi Edukasi'), findsOneWidget);

      final horizontalScrollable = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.horizontal,
          )
          .first;

      final tab3 = find.byKey(const Key('solafarm_tab_3'));
      await tester.scrollUntilVisible(
        tab3,
        150,
        scrollable: horizontalScrollable,
      );
      await tester.ensureVisible(tab3);
      await tester.pump();
      await tester.tap(tab3);
      await tester.pumpAndSettle();
      expect(find.text('Koleksi Badges'), findsOneWidget);

      final tab4 = find.byKey(const Key('solafarm_tab_4'));
      await tester.scrollUntilVisible(
        tab4,
        150,
        scrollable: horizontalScrollable,
      );
      await tester.ensureVisible(tab4);
      await tester.pump();
      await tester.tap(tab4);
      await tester.pumpAndSettle();
      expect(find.text('Community — Coming Soon'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
