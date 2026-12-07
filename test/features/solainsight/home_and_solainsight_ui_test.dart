import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/pages/solaclimate_page.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solainsight/pages/solainsight_page.dart';
import 'package:solaterra/features/solainsight/services/dashboard_controller.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/plants/pages/plant_detail_page.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/pages/solasoil_page.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_page.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/main.dart';

class _FakeLocalNotificationsPlatform
    extends FlutterLocalNotificationsPlatform {}

class _ForbidHttpOverrides extends HttpOverrides {
  int requestCount = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    requestCount++;
    throw StateError('HTTP request tidak boleh dijalankan saat Beranda dibuka');
  }
}

class _TrackingDashboardController extends DashboardController {
  int activeListenerCount = 0;
  int maxObservedListeners = 0;
  int refreshCalls = 0;

  _TrackingDashboardController();

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    activeListenerCount++;
    if (activeListenerCount > maxObservedListeners) {
      maxObservedListeners = activeListenerCount;
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    activeListenerCount--;
  }

  @override
  Future<void> refresh() {
    refreshCalls++;
    return super.refresh();
  }
}

Future<void> _seedAllModulesData() async {
  final prefs = await SharedPreferences.getInstance();

  // 1. SOLAGROW: 3 tanaman dipantau, total 5 catatan pertumbuhan
  await prefs.setString(
    SolainsightAggregatorService.solagrowStorageKey,
    jsonEncode([
      {
        'name': 'Cabai Merah Blok A',
        'plantingDate': '2026-11-01T08:00:00.000',
        'height': 42.5,
        'note': 'Tumbuh subur',
        'history': [
          {
            'recordedAt': '2026-11-10T08:00:00.000',
            'previousHeight': 10.0,
            'newHeight': 20.0,
            'note': 'Awal tanam',
          },
          {
            'recordedAt': '2026-11-20T08:00:00.000',
            'previousHeight': 20.0,
            'newHeight': 32.0,
            'note': 'Vegetatif aktif',
          },
          {
            'recordedAt': '2026-12-01T08:00:00.000',
            'previousHeight': 32.0,
            'newHeight': 42.5,
            'note': 'Mulai berbunga',
          },
        ],
      },
      {
        'name': 'Tomat Ceri Teras Timur',
        'plantingDate': '2026-11-05T08:00:00.000',
        'height': 85.0,
        'note': 'Berbuah lebat',
        'history': [
          {
            'recordedAt': '2026-11-18T08:00:00.000',
            'previousHeight': 45.0,
            'newHeight': 60.0,
            'note': 'Pasang ajir',
          },
          {
            'recordedAt': '2026-12-01T10:00:00.000',
            'previousHeight': 60.0,
            'newHeight': 85.0,
            'note': 'Pembentukan buah',
          },
        ],
      },
      {
        'name': 'Terong Ungu Pot Baru',
        'plantingDate': '2026-12-01T07:00:00.000',
        'height': 14.0,
        'note': 'Baru pindah tanam',
        'history': [],
      },
    ]),
  );

  // 2. SOLAHARVEST: 3 catatan panen, total 6.75 kg
  await prefs.setString(
    SolainsightAggregatorService.solaharvestStorageKey,
    jsonEncode([
      {
        'plantName': 'Cabai Rawit Balkon',
        'harvestDate': '2026-11-29T10:00:00.000',
        'weight': 1.5,
        'note': 'Panen perdana',
      },
      {
        'plantName': 'cabai rawit balkon',
        'harvestDate': '2026-12-02T08:30:00.000',
        'weight': 2.25,
        'note': 'Panen kedua',
      },
      {
        'plantName': 'Tomat Ceri Organik',
        'harvestDate': '2026-12-01T16:00:00.000',
        'weight': 3.0,
        'note': 'Buah seragam',
      },
    ]),
  );

  // 3. SOLASOIL (timestamp terbaru ke-2: 2026-12-02 13:00)
  final soilScored = SoilAnalysisRecord(
    id: 'soil_1',
    cropId: SpaceCropId.cabaiMerahBesar,
    input: const SoilInput(
      cropId: SpaceCropId.cabaiMerahBesar,
      soilPh: 6.2,
      soilTexture: SoilTexture.lempungGembur,
    ),
    suitabilityScore: 100,
    suitabilityLevel: SoilSuitabilityLevel.sangatSesuai,
    supportingFactors: const ['pH optimal'],
    limitingFactors: const [],
    recommendations: const ['Pertahankan kondisi tanah'],
    completeness: SoilDataCompleteness.parsial,
    hasIncompleteData: true,
    analyzedAt: DateTime(2026, 12, 2, 13, 0),
  );
  await prefs.setString(
    SoilStorageService.storageKey,
    jsonEncode([soilScored.toJson()]),
  );

  // 4. SOLACARE (timestamp paling baru: 2026-12-02 14:30)
  final careDone = CareRecord(
    id: 'care_1',
    plantType: 'Tomat',
    imagePath: '/nonexistent/image_1.jpg',
    createdAt: DateTime(2026, 12, 2, 14, 30),
    analysisStatus: 'Selesai',
    analysisResult: const CareAnalysisResult(
      conditionName: 'Indikasi Bercak Daun',
      confidenceLevel: 'sedang',
      isUncertain: false,
      visibleSymptoms: ['Bercak cokelat'],
      treatments: ['Pangkas daun terdampak'],
      preventions: ['Jaga sirkulasi'],
      disclaimer: 'Bukan diagnosis laboratorium.',
    ),
  );
  await prefs.setString(
    'solacare_records',
    jsonEncode([careDone.toJson()]),
  );

  // 5. SOLASPACE Manual: 2 rencana aktif + 1 arsip (berbeda dari 3 tanaman SOLAGROW)
  final activeManual1 = SpacePlanRecord(
    id: 'space_1',
    title: 'Bedengan Cabai Barat',
    cropId: SpaceCropId.cabaiMerahBesar,
    method: SpaceCultivationMethod.bedengan,
    dimensions: const SpaceDimensions(lengthCm: 500, widthCm: 300),
    createdAt: DateTime(2026, 11, 25, 9, 0),
    lifecycleStatus: SpacePlanLifecycleStatus.active,
    result: const SpacePlanResult(estimatedPlantCapacity: 40),
  );
  final activeManual2 = SpacePlanRecord(
    id: 'space_2',
    title: 'Polibag Tomat Selatan',
    cropId: SpaceCropId.tomatDeterminate,
    method: SpaceCultivationMethod.polybag,
    dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 200),
    createdAt: DateTime(2026, 11, 28, 9, 0),
    lifecycleStatus: SpacePlanLifecycleStatus.active,
    result: const SpacePlanResult(estimatedPlantCapacity: 24),
  );
  final archivedManual = SpacePlanRecord(
    id: 'space_3',
    title: 'Bedengan Kentang Musim Lalu',
    cropId: SpaceCropId.kentangKonsumsi,
    method: SpaceCultivationMethod.bedengan,
    dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
    createdAt: DateTime(2026, 10, 15, 9, 0),
    lifecycleStatus: SpacePlanLifecycleStatus.completed,
    result: const SpacePlanResult(estimatedPlantCapacity: 15),
  );
  await prefs.setString(
    'solaspace_plan_records',
    jsonEncode([
      activeManual1.toJson(),
      activeManual2.toJson(),
      archivedManual.toJson(),
    ]),
  );

  // 6. SOLASPACE AI Garden: 1 rencana AI Garden (2026-12-02 12:30)
  final aiGardenPlan = GardenPlanRecord(
    id: 'garden_1',
    title: 'Kebun Balkon Rumah',
    imagePath: '/nonexistent/garden_photo.jpg',
    createdAt: DateTime(2026, 12, 2, 12, 30),
    input: const GardenPlannerInput(),
    analysisStatus: GardenAnalysisStatus.completed,
    result: GardenAnalysisResult.fromJson(const {}),
  );
  await prefs.setString(
    GardenStorageService.storageKey,
    jsonEncode([aiGardenPlan.toJson()]),
  );

  // 7. SOLACLIMATE: 1 observasi cuaca aktual (2026-12-02 12:00)
  final climateEntry = WeatherHistoryEntry(
    dateKey: '2026-12-02',
    date: DateTime(2026, 12, 2),
    locationLabel: 'Sleman, DIY',
    temperatureC: 29.4,
    humidityPercent: 74,
    precipitationMm: 0.4,
    precipitationProbabilityPercent: 20,
    windSpeedKmh: 11.0,
    weatherCode: 2,
    conditionLabel: 'Cerah Berawan',
    recordedAt: DateTime(2026, 12, 2, 12, 0),
    dataSource: 'Open-Meteo (Data Aktual)',
  );
  await prefs.setString(
    ClimateHistoryService.storageKey,
    jsonEncode([climateEntry.toJson()]),
  );
}

Future<void> _scrollHomeTo(
  WidgetTester tester,
  Finder target, {
  double delta = 240,
}) async {
  final homeScrollable = find.descendant(
    of: find.byKey(const Key('home_scroll_view')),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: homeScrollable.first,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterLocalNotificationsPlatform.instance =
        _FakeLocalNotificationsPlatform();
  });

  testWidgets('1. Beranda tampil bersih dengan data kosong tanpa data dummy', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    expect(find.text('SOLATERRA'), findsOneWidget);
    expect(find.byKey(const Key('home_solaly_fab')), findsOneWidget);

    // Empty state cuaca mengarahkan ke SOLACLIMATE
    expect(
      find.text('Belum ada riwayat observasi cuaca tersimpan.'),
      findsOneWidget,
    );
    expect(find.text('Buka SOLACLIMATE'), findsOneWidget);

    // KPI kosong sesuai snapshot
    await _scrollHomeTo(tester, find.byKey(const Key('home_kpi_active_land_plans')));
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_monitored_plants')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_monitored_plants')),
        matching: find.text('0 catatan pertumbuhan'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_total_harvest')),
        matching: find.text('0.0 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_total_harvest')),
        matching: find.text('0 catatan panen'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_active_land_plans')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );

    // Aktivitas kosong informatif
    await _scrollHomeTo(tester, find.byKey(const Key('home_recent_activity_empty')));
    expect(find.byKey(const Key('home_recent_activity_empty')), findsOneWidget);

    // Banner kontekstual untuk state kosong
    await _scrollHomeTo(tester, find.byKey(const Key('home_info_banner')));
    expect(find.text('Mulai Dokumentasi Budidaya'), findsOneWidget);
  });

  testWidgets(
    '2 & 3. Beranda tampil dengan data aktual, KPI sesuai snapshot, dan banner adaptif',
    (tester) async {
      await _seedAllModulesData();

      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      // KPI menampilkan nilai aktual terpisah (3 tanaman != 2 rencana lahan aktif)
      await _scrollHomeTo(tester, find.byKey(const Key('home_kpi_active_land_plans')));
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_monitored_plants')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_monitored_plants')),
          matching: find.text('5 catatan pertumbuhan'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_total_harvest')),
          matching: find.text('6.75 kg'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_total_harvest')),
          matching: find.text('3 catatan panen'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_active_land_plans')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );

      // Banner kontekstual menampilkan aktivitas terbaru dari snapshot
      await _scrollHomeTo(tester, find.byKey(const Key('home_info_banner')));
      expect(find.text('Aktivitas Budidaya Terpantau'), findsOneWidget);
      expect(find.textContaining('SOLACARE'), findsWidgets);
    },
  );

  testWidgets(
    '2b. Banner informasi berubah saat ada tanaman dipantau tetapi belum ada catatan pertumbuhan',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SolainsightAggregatorService.solagrowStorageKey,
        jsonEncode([
          {
            'name': 'Cabai Baru',
            'plantingDate': '2026-12-01T08:00:00.000',
            'height': 12.0,
            'note': 'Bibit',
            'history': [],
          },
        ]),
      );

      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      await _scrollHomeTo(tester, find.byKey(const Key('home_info_banner')));
      expect(find.text('Catat Pertumbuhan Secara Berkala'), findsOneWidget);
      expect(
        find.textContaining('belum ada catatan pengukuran pertumbuhan'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    '4. Cuaca terakhir dari SOLACLIMATE tampil di Beranda tanpa request jaringan',
    (tester) async {
      await _seedAllModulesData();
      final httpGuard = _ForbidHttpOverrides();

      await HttpOverrides.runWithHttpOverrides(() async {
        await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
        await tester.pumpAndSettle();

        final weatherCard = find.byKey(const Key('home_weather_card'));
        expect(weatherCard, findsOneWidget);
        expect(
          find.descendant(of: weatherCard, matching: find.text('Sleman, DIY')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: weatherCard, matching: find.text('29.4°C')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: weatherCard,
            matching: find.text('Cerah Berawan'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: weatherCard,
            matching: find.text('Kelembapan 74%'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: weatherCard,
            matching: find.text('02/12/2026 • 12:00'),
          ),
          findsOneWidget,
        );
      }, httpGuard);

      expect(httpGuard.requestCount, 0);
    },
  );

  testWidgets(
    '5. Shortcut seluruh 6 modul aktif, tombol Semua Modul, dan SOLALY AI berfungsi',
    (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      // Scroll agar seluruh 2 baris kartu shortcut berada di area terlihat layar
      await _scrollHomeTo(tester, find.byKey(const Key('home_shortcut_solaclimate')));

      // 1. SOLAGROW
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solagrow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solagrow')));
      await tester.pumpAndSettle();
      expect(find.byType(SolagrowPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. SOLAHARVEST dihapus dari Beranda; digantikan SOLAINSIGHT
      expect(find.byKey(const Key('home_shortcut_solaharvest')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solainsight')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solainsight')));
      await tester.pumpAndSettle();
      expect(find.byType(SolainsightPage), findsOneWidget);
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();

      // 3. SOLASPACE
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solaspace')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solaspace')));
      await tester.pumpAndSettle();
      expect(find.byType(SolaspacePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. SOLACLIMATE
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solaclimate')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solaclimate')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SolaclimatePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 5. SOLASOIL
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solasoil')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solasoil')));
      await tester.pumpAndSettle();
      expect(find.byType(SolasoilPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 6. SOLACARE
      await tester.ensureVisible(find.byKey(const Key('home_shortcut_solacare')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_shortcut_solacare')));
      await tester.pumpAndSettle();
      expect(find.byType(SolacarePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // SOLALY AI FAB tetap berfungsi
      await tester.tap(find.byKey(const Key('home_solaly_fab')));
      await tester.pumpAndSettle();
      expect(find.byType(SolalyPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Akses ke tab Budidaya melalui tombol Semua Modul
      await tester.ensureVisible(find.byKey(const Key('home_open_cultivation_tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_open_cultivation_tab')));
      await tester.pumpAndSettle();
      expect(find.text('Pusat Budidaya'), findsOneWidget);
    },
  );

  testWidgets('6. Komoditas unggulan dapat dibuka dan tautan katalog berfungsi', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    await _scrollHomeTo(
      tester,
      find.byKey(const Key('home_commodity_Cabai Merah Besar')),
    );
    await tester.tap(
      find.byKey(const Key('home_commodity_Cabai Merah Besar')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SolaterraPlantDetailPage), findsOneWidget);
    expect(find.text('Cabai Merah Besar'), findsWidgets);
    expect(find.text('Capsicum annuum L.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SolaterraPlantDetailPage), findsNothing);

    await _scrollHomeTo(
      tester,
      find.byKey(const Key('home_open_plants_tab')),
      delta: -240,
    );
    await tester.tap(find.byKey(const Key('home_open_plants_tab')));
    await tester.pumpAndSettle();
    expect(find.text('Katalog Tanaman'), findsOneWidget);
  });

  testWidgets(
    '7. Aktivitas terbaru terurut dari waktu terbaru, menampilkan nama modul, maksimal 5 entri',
    (tester) async {
      await _seedAllModulesData();

      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      await _scrollHomeTo(tester, find.byKey(const Key('home_recent_activity_list')));

      // Maksimal 5 entri di Beranda meskipun snapshot punya > 5 aktivitas
      expect(find.byKey(const Key('home_activity_item_0')), findsOneWidget);
      expect(find.byKey(const Key('home_activity_item_4')), findsOneWidget);
      expect(find.byKey(const Key('home_activity_item_5')), findsNothing);

      // Urutan 3 teratas sesuai timestamp terbaru:
      // 0: SOLACARE (2026-12-02 14:30)
      // 1: SOLASOIL (2026-12-02 13:00)
      // 2: SOLASPACE AI (2026-12-02 12:30)
      expect(
        find.descendant(
          of: find.byKey(const Key('home_activity_item_0')),
          matching: find.text('SOLACARE'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_activity_item_1')),
          matching: find.text('SOLASOIL'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_activity_item_2')),
          matching: find.text('SOLASPACE AI'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('8. Refresh Beranda memperbarui data terbaru dari storage', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    expect(
      find.text('Belum ada riwayat observasi cuaca tersimpan.'),
      findsOneWidget,
    );

    await _seedAllModulesData();
    await tester.tap(find.byKey(const Key('home_refresh_button')));
    await tester.pumpAndSettle();

    expect(find.text('Sleman, DIY'), findsOneWidget);
    expect(find.text('29.4°C'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_monitored_plants')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('9. Data Beranda dan SOLAINSIGHT konsisten dari snapshot yang sama', (
    tester,
  ) async {
    await _seedAllModulesData();

    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    // Cek angka di Beranda
    await _scrollHomeTo(tester, find.byKey(const Key('home_kpi_active_land_plans')));
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_monitored_plants')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_total_harvest')),
        matching: find.text('6.75 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_kpi_active_land_plans')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    // Pindah ke tab Insight dan pastikan angka identik
    await tester.tap(find.text('Insight'));
    await tester.pumpAndSettle();

    expect(find.byType(SolainsightPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_monitored_plants')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_total_harvest')),
        matching: find.text('6.75 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_active_land_plans')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    '10. Perpindahan tab berulang tidak membuat controller ganda atau listener bocor',
    (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final controller = _TrackingDashboardController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(home: MainNavigation(dashboardController: controller)),
      );
      await tester.pumpAndSettle();

      // Hanya 1 load awal (tidak duplikat antara MainNavigation, HomePage, dan SolainsightPage)
      expect(controller.refreshCalls, 1);
      // 2 listener tetap: AnimatedBuilder milik HomePage dan SolainsightPage
      expect(controller.activeListenerCount, 2);

      // Pindah tab berulang kali
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Tanaman'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Budidaya'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Insight'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Beranda'));
        await tester.pumpAndSettle();
      }

      // Tidak ada kebocoran listener selama perpindahan tab
      expect(controller.activeListenerCount, 2);
      expect(controller.maxObservedListeners, 2);

      // Saat widget tree dibongkar, semua listener dilepas bersih
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(controller.activeListenerCount, 0);
    },
  );

  testWidgets(
    '11. Kembali dari halaman modul yang dibuka lewat Beranda otomatis memuat ulang data',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      // Awalnya kosong
      await _scrollHomeTo(tester, find.byKey(const Key('home_kpi_monitored_plants')));
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_monitored_plants')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );

      // Buka modul SOLASOIL dari Beranda
      await _scrollHomeTo(tester, find.byKey(const Key('home_shortcut_solasoil')));
      await tester.tap(find.byKey(const Key('home_shortcut_solasoil')));
      await tester.pumpAndSettle();
      expect(find.byType(SolasoilPage), findsOneWidget);

      // Simulasikan data baru tersimpan selama pengguna berada di halaman modul
      await _seedAllModulesData();

      // Kembali ke Beranda -> harus otomatis refresh
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SolasoilPage), findsNothing);
      await _scrollHomeTo(
        tester,
        find.byKey(const Key('home_kpi_monitored_plants')),
        delta: -240,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_monitored_plants')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_kpi_total_harvest')),
          matching: find.text('6.75 kg'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('12. Layout Beranda tidak overflow pada layar sempit 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await _seedAllModulesData();

    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Scroll penuh sampai banner paling bawah di layar 360x640
    await _scrollHomeTo(tester, find.byKey(const Key('home_info_banner')));
    expect(find.byKey(const Key('home_info_banner')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('13. Navigasi utama 5 tab tetap berfungsi normal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    expect(find.text('SOLATERRA'), findsOneWidget);

    await tester.tap(find.text('Tanaman'));
    await tester.pumpAndSettle();
    expect(find.text('Katalog Tanaman'), findsOneWidget);

    await tester.tap(find.text('Budidaya'));
    await tester.pumpAndSettle();
    expect(find.text('Pusat Budidaya'), findsOneWidget);

    await tester.tap(find.text('Insight'));
    await tester.pumpAndSettle();
    expect(find.byType(SolainsightPage), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);

    await tester.tap(find.text('Beranda'));
    await tester.pumpAndSettle();
    expect(find.text('SOLATERRA'), findsOneWidget);
  });
}
