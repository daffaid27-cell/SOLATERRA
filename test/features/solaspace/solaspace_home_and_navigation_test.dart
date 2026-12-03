// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/main.dart';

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

void main() {
  const planner = SpacePlannerService();
  const economics = SpaceEconomicsService();
  const storage = SpaceStorageService();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  SpacePlanRecord buildSamplePlan({
    required String id,
    required String title,
    SpacePlanLifecycleStatus status = SpacePlanLifecycleStatus.active,
    SpaceEconomicsInput? econInput,
    DateTime? createdAt,
  }) {
    var rec = planner.createPlanRecord(
      SpacePlanRequest(
        title: title,
        cropId: SpaceCropId.kentangKonsumsi,
        method: SpaceCultivationMethod.bedengan,
        dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 280),
        specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
        furrowWidthCm: 40,
      ),
      id: id,
      createdAt: createdAt ?? DateTime(2026, 4, 10, 9, 0),
    );
    if (econInput != null) {
      rec = economics.attachEconomicsToRecord(rec, econInput);
    }
    if (status != SpacePlanLifecycleStatus.active) {
      rec = rec.copyWith(
        lifecycleStatus: status,
        archivedAt: status == SpacePlanLifecycleStatus.archived
            ? DateTime(2026, 4, 15)
            : null,
      );
    }
    return rec;
  }

  group('1. Beranda SOLASPACE & pemisahan riwayat', () {
    testWidgets('beranda tanpa record menampilkan statistik 0 dan empty state',
        (tester) async {
      await tester.pumpWidget(_wrapApp(const SolaspacePage()));
      await tester.pumpAndSettle();

      expect(find.text('SOLASPACE'), findsOneWidget);
      expect(find.byKey(const Key('solaspace_create_plan_button')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_active')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_completed')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_archived')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(find.text('Belum ada rencana aktif tersimpan.'), findsOneWidget);
      expect(
        find.byKey(const Key('solaspace_home_shared_asset_banner')),
        findsNothing,
      );
    });

    testWidgets(
        'beranda dengan beberapa record memisahkan tab Aktif vs Selesai & Arsip dan menampilkan informasi lengkap tanpa angka dummy',
        (tester) async {
      final recActive = buildSamplePlan(
        id: 'rec-act',
        title: 'Kentang Aktif Utara',
        status: SpacePlanLifecycleStatus.active,
      );
      final recCompleted = buildSamplePlan(
        id: 'rec-comp',
        title: 'Kentang Selesai Musim Lalu',
        status: SpacePlanLifecycleStatus.completed,
        econInput: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 50000,
            ),
          ],
        ),
      );
      final recArchived = buildSamplePlan(
        id: 'rec-arc',
        title: 'Kentang Arsip Lama',
        status: SpacePlanLifecycleStatus.archived,
      );

      await storage.saveRecords([recActive, recCompleted, recArchived]);

      await tester.pumpWidget(_wrapApp(const SolaspacePage()));
      await tester.pumpAndSettle();

      // Verifikasi statistik aktual (1 aktif, 1 selesai, 1 arsip)
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_active')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_completed')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_archived')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // Tab Aktif hanya berisi rec-act (completed tidak tercampur!)
      expect(find.text('Kentang Aktif Utara'), findsOneWidget);
      expect(find.text('Kentang Selesai Musim Lalu'), findsNothing);
      expect(find.text('Kentang Arsip Lama'), findsNothing);
      expect(find.text('4 × 2,8 m (11,2 m²)'), findsOneWidget);
      expect(find.text('40 tanaman'), findsOneWidget);
      expect(find.text('10/04/2026'), findsOneWidget);
      expect(find.text('Analisis ekonomi belum diisi'), findsOneWidget);

      // Pindah ke tab Selesai & Arsip
      await tester.tap(find.byKey(const Key('solaspace_tab_archived')));
      await tester.pumpAndSettle();

      expect(find.text('Kentang Selesai Musim Lalu'), findsOneWidget);
      expect(find.text('Kentang Aktif Utara'), findsNothing);
      expect(find.text('BIAYA PARSIAL'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Kentang Arsip Lama'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Kentang Arsip Lama'), findsOneWidget);
    });
  });

  group('2. Integrasi form, detail, aksi lifecycle & konfirmasi hapus', () {
    testWidgets(
        'membuka detail dari kartu riwayat dan membuat rencana baru lalu kembali memperbarui beranda',
        (tester) async {
      final existing = buildSamplePlan(
        id: 'open-detail',
        title: 'Rencana Siap Dibuka',
      );
      await storage.saveRecords([existing]);

      await tester.pumpWidget(_wrapApp(const SolaspacePage()));
      await tester.pumpAndSettle();

      // 1. Buka detail dari kartu riwayat
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_record_card_open-detail')),
      );
      expect(find.byType(SolaspaceResultPage), findsOneWidget);
      expect(find.text('Rencana Siap Dibuka'), findsOneWidget);
      expect(find.text('40 tanaman'), findsOneWidget);

      // Kembali ke beranda
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('SOLASPACE'), findsOneWidget);

      // 2. Buat rencana baru via tombol "Buat Rencana Baru"
      await tester.scrollUntilVisible(
        find.byKey(const Key('solaspace_create_plan_button')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('solaspace_create_plan_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('space_form_title_field')),
        'Rencana Baru Dari Beranda',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_length_m_field')),
        '4',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_width_m_field')),
        '2.8',
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_form_crop_dropdown')),
      );
      await tester.tap(find.text('Kentang Konsumsi').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('space_form_furrow_width_field')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('space_form_furrow_width_field')),
        '40',
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      // Detail hasil terbuka
      expect(find.text('Hasil SOLASPACE'), findsOneWidget);
      expect(find.text('Rencana Baru Dari Beranda'), findsOneWidget);

      // Kembali dari Result -> Form -> Beranda
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Beranda diperbarui menampilkan 2 rencana aktif termasuk rencana baru
      expect(find.text('Rencana Baru Dari Beranda'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('solaspace_stat_active')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'aksi Tandai Selesai, Arsipkan, Aktifkan Kembali mempertahankan data ekonomi dan Hapus memerlukan konfirmasi',
        (tester) async {
      final withEcon = buildSamplePlan(
        id: 'lc-home',
        title: 'Rencana Lifecycle Ekonomi',
        econInput: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 60000,
            ),
          ],
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 16000),
        ),
      );
      final initialCost =
          withEcon.economicsResult!.baseOperationalCostPerCycleIdr;
      await storage.saveRecords([withEcon]);

      await tester.pumpWidget(_wrapApp(const SolaspacePage()));
      await tester.pumpAndSettle();

      // 1. Tandai Selesai (active -> completed)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_complete_lc-home')),
      );
      expect(find.text('Belum ada rencana aktif tersimpan.'), findsOneWidget);

      // Pindah ke tab Selesai & Arsip
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_tab_archived')),
      );
      expect(find.text('Rencana Lifecycle Ekonomi'), findsOneWidget);
      // Tombol Tandai Selesai tidak tampil untuk status completed
      expect(
        find.byKey(const Key('solaspace_action_complete_lc-home')),
        findsNothing,
      );

      // 2. Arsipkan (completed -> archived)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_archive_lc-home')),
      );
      var stored = (await storage.loadRecords()).first;
      expect(stored.lifecycleStatus, SpacePlanLifecycleStatus.archived);
      expect(stored.archivedAt, isNotNull);
      expect(stored.economicsInput, isNotNull);
      expect(
        stored.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(initialCost, 1e-6),
      );
      // Tombol Arsipkan tidak lagi tampil ketika sudah archived
      expect(
        find.byKey(const Key('solaspace_action_archive_lc-home')),
        findsNothing,
      );

      // 3. Aktifkan Kembali (archived -> active)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_activate_lc-home')),
      );
      stored = (await storage.loadRecords()).first;
      expect(stored.lifecycleStatus, SpacePlanLifecycleStatus.active);
      expect(stored.archivedAt, isNull);
      expect(stored.economicsInput, isNotNull);
      expect(
        stored.economicsResult!.baseOperationalCostPerCycleIdr,
        closeTo(initialCost, 1e-6),
      );

      // Kembali ke tab Aktif -> uji Hapus (Batal lalu Konfirmasi)
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_tab_active')),
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_delete_lc-home')),
      );
      expect(find.text('Hapus Rencana?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('solaspace_delete_cancel_button')));
      await tester.pumpAndSettle();
      expect(await storage.loadRecords(), hasLength(1));

      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_delete_lc-home')),
      );
      await tester.tap(find.byKey(const Key('solaspace_delete_confirm_button')));
      await tester.pumpAndSettle();
      expect(await storage.loadRecords(), isEmpty);
      expect(find.text('Belum ada rencana aktif tersimpan.'), findsOneWidget);
    });

    testWidgets(
        'banner konflik aset bersama aktif diperbarui otomatis saat lifecycle berubah',
        (tester) async {
      final planA = buildSamplePlan(
        id: 'shared-a',
        title: 'Blok Aktif A',
        econInput: const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-a',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 60,
              sharedAssetGroupId: 'gh-utama',
            ),
          ],
        ),
      );
      final planB = buildSamplePlan(
        id: 'shared-b',
        title: 'Blok Aktif B',
        econInput: const SpaceEconomicsInput(
          investmentCosts: [
            SpaceInvestmentCostItem(
              id: 'gh-b',
              name: 'Greenhouse Bersama',
              category: SpaceInvestmentCategory.greenhouseOrShade,
              purchaseCostIdr: 10000000,
              usableCycles: 10,
              assetAllocationPercent: 50,
              sharedAssetGroupId: 'gh-utama',
            ),
          ],
        ),
      );

      await storage.saveRecords([planA, planB]);

      await tester.pumpWidget(_wrapApp(const SolaspacePage()));
      await tester.pumpAndSettle();

      // Total 110% -> konflik tampil di beranda
      expect(
        find.byKey(const Key('solaspace_home_shared_asset_banner')),
        findsOneWidget,
      );
      expect(find.text('Konflik Alokasi Aset Bersama'), findsOneWidget);

      // Arsipkan planB -> hanya planA (60%) aktif -> banner konflik hilang!
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_archive_shared-b')),
      );
      expect(
        find.byKey(const Key('solaspace_home_shared_asset_banner')),
        findsNothing,
      );

      // Aktifkan kembali planB -> konflik 110% muncul lagi!
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_tab_archived')),
      );
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('solaspace_action_activate_shared-b')),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('solaspace_home_shared_asset_banner')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const Key('solaspace_home_shared_asset_banner')),
        findsOneWidget,
      );
    });
  });

  group('3. Integrasi navigasi main.dart & regresi SOLAGROW/SOLAHARVEST/SOLACARE',
      () {
    testWidgets(
        'QuickMenu SOLASPACE di beranda SolaterraApp menavigasikan ke SolaspacePage',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      await _scrollToAndTap(tester, find.text('SOLASPACE'));
      expect(find.byType(SolaspacePage), findsOneWidget);
      expect(find.byKey(const Key('solaspace_create_plan_button')), findsOneWidget);
    });

    testWidgets(
        'CultivationPage menavigasikan SOLASPACE dan tidak merusak navigasi SOLAGROW, SOLAHARVEST, dan SOLACARE',
        (tester) async {
      final pushedRoutes = <Route<dynamic>>[];
      final observer = _RecordingNavigatorObserver(pushedRoutes);

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          home: const CultivationPage(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. SOLASPACE
      await _scrollToAndTap(tester, find.text('SOLASPACE'));
      expect(find.byType(SolaspacePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Regresi SOLACARE
      await _scrollToAndTap(tester, find.text('SOLACARE'));
      expect(find.byType(SolacarePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Regresi SOLAHARVEST
      await _scrollToAndTap(tester, find.text('SOLAHARVEST'));
      expect(find.byType(SolaharvestPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. Regresi SOLAGROW (siapkan stub plugin notifikasi lokal untuk headless test)
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      const notifChannel = MethodChannel('dexterous.com/flutter/local_notifications');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(notifChannel, (call) async => true);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, null);
      });

      final routesBeforeSolagrow = pushedRoutes.length;
      await tester.scrollUntilVisible(
        find.text('SOLAGROW'),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('SOLAGROW'));
      await tester.pumpAndSettle();
      expect(pushedRoutes.length, greaterThan(routesBeforeSolagrow));
      expect(find.byType(SolagrowPage), findsOneWidget);
    });
  });
}

class _RecordingNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes;

  _RecordingNavigatorObserver(this.pushedRoutes);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoutes.add(route);
    super.didPush(route, previousRoute);
  }
}
