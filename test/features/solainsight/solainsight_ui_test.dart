import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solainsight/pages/solainsight_page.dart';
import 'package:solaterra/features/solainsight/services/dashboard_controller.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solainsight/widgets/insight_growth_chart_card.dart';
import 'package:solaterra/features/solainsight/widgets/insight_module_history_cards.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/main.dart';

Future<void> _seedRichAllModulesData() async {
  final prefs = await SharedPreferences.getInstance();

  // 1. SOLAGROW: 3 tanaman dipantau dengan data berbeda (2 punya >=2 titik, 1 hanya 0 titik)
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
        'name': 'Tomat Ceri Teras Timur Super Panjang',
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

  // 2. SOLAHARVEST: 3 catatan panen across 2 tanaman bebas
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

  // 3. SOLASOIL: 1 skor valid + 1 skor null (Belum Dapat Dinilai)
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
    analyzedAt: DateTime(2026, 12, 2, 11, 0),
  );
  final soilUnscored = SoilAnalysisRecord(
    id: 'soil_2',
    cropId: SpaceCropId.kentangKonsumsi,
    input: const SoilInput(
      cropId: SpaceCropId.kentangKonsumsi,
      soilMoisturePercent: 60.0,
    ),
    suitabilityScore: null,
    suitabilityLevel: SoilSuitabilityLevel.belumDapatDinilai,
    supportingFactors: const [],
    limitingFactors: const ['Belum ada pH atau tekstur'],
    recommendations: const ['Ukur pH tanah terlebih dahulu'],
    completeness: SoilDataCompleteness.parsial,
    hasIncompleteData: true,
    analyzedAt: DateTime(2026, 12, 2, 13, 0),
  );
  await prefs.setString(
    SoilStorageService.storageKey,
    jsonEncode([soilScored.toJson(), soilUnscored.toJson()]),
  );

  // 4. SOLACARE: 1 dengan confidence kualitatif + 1 menunggu analisis
  final careDone = CareRecord(
    id: 'care_1',
    plantType: 'Tomat',
    imagePath: '/nonexistent/image_1.jpg',
    createdAt: DateTime(2026, 12, 2, 10, 0),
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
  final carePending = CareRecord(
    id: 'care_2',
    plantType: 'Cabai',
    imagePath: '/nonexistent/image_2.jpg',
    createdAt: DateTime(2026, 12, 2, 14, 0),
    analysisStatus: 'Menunggu Analisis',
  );
  await prefs.setString(
    'solacare_records',
    jsonEncode([careDone.toJson(), carePending.toJson()]),
  );

  // 5. SOLASPACE Manual: 2 aktif + 1 arsip (sengaja berbeda dari 3 tanaman SOLAGROW)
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

  // 6. SOLASPACE AI Garden: 1 rencana AI Garden
  final aiGardenPlan = GardenPlanRecord(
    id: 'garden_1',
    title: 'Kebun Balkon Rumah',
    imagePath: '/nonexistent/garden_photo.jpg',
    createdAt: DateTime(2026, 12, 1, 14, 0),
    input: const GardenPlannerInput(),
    analysisStatus: GardenAnalysisStatus.completed,
    result: GardenAnalysisResult.fromJson(const {}),
  );
  await prefs.setString(
    GardenStorageService.storageKey,
    jsonEncode([aiGardenPlan.toJson()]),
  );

  // 7. SOLACLIMATE: 1 entri riwayat cuaca aktual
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

Future<void> _scrollToWidget(WidgetTester tester, Finder target) async {
  final scrollable = find.descendant(
    of: find.byType(ListView).first,
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    target,
    240,
    scrollable: scrollable.first,
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('1. Halaman SOLAINSIGHT berhasil dibuka melalui tab Insight', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Insight'));
    await tester.pumpAndSettle();

    expect(find.byType(SolainsightPage), findsOneWidget);
    expect(find.text('SOLAINSIGHT'), findsOneWidget);
    expect(find.text('Laporan & Analitik Budidaya'), findsOneWidget);
  });

  testWidgets('2. State data kosong tampil jujur tanpa data dummy', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SolainsightPage()));
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan KPI'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_monitored_plants')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_total_harvest')),
        matching: find.text('0.0 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_active_land_plans')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Belum ada data budidaya yang tercatat'),
      findsOneWidget,
    );

    await _scrollToWidget(
      tester,
      find.textContaining('Belum ada tanaman yang dipantau di SOLAGROW'),
    );
    expect(find.byType(LineChart), findsNothing);

    await _scrollToWidget(
      tester,
      find.textContaining('Belum ada aktivitas budidaya yang tercatat'),
    );
    expect(
      find.textContaining('Belum ada aktivitas budidaya yang tercatat'),
      findsOneWidget,
    );
  });

  testWidgets(
    '3 & 4. State data terisi menampilkan seluruh modul dan KPI sesuai snapshot secara terpisah',
    (tester) async {
      await _seedRichAllModulesData();

      await tester.pumpWidget(const MaterialApp(home: SolainsightPage()));
      await tester.pumpAndSettle();

      // Header cuaca terbaru dari SOLACLIMATE
      expect(find.textContaining('Sleman, DIY'), findsOneWidget);
      expect(find.textContaining('29.4°C'), findsOneWidget);

      // KPI sesuai snapshot: 3 tanaman SOLAGROW != 2 rencana lahan aktif SOLASPACE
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
      expect(
        find.descendant(
          of: find.byKey(const Key('kpi_soil_checks')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('kpi_care_checks')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );

      // Hasil panen per tanaman (nama bebas yang di-group case-insensitive)
      await _scrollToWidget(
        tester,
        find.text('Hasil Panen per Tanaman (kg)'),
      );
      expect(find.text('Cabai Rawit Balkon'), findsOneWidget);
      expect(find.text('3.75 kg (2x)'), findsOneWidget);
      expect(find.text('Tomat Ceri Organik'), findsOneWidget);
      expect(find.text('3.0 kg (1x)'), findsOneWidget);

      // Ringkasan SOLASPACE memisahkan Manual Aktif (2), Manual Arsip (1), AI Garden (1)
      await _scrollToWidget(tester, find.byType(InsightSpaceSummaryCard));
      expect(
        find.descendant(
          of: find.byKey(const Key('space_summary_manual_active')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('space_summary_manual_archived')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('space_summary_ai_garden')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // Aktivitas terbaru lintas modul tampil
      await _scrollToWidget(tester, find.textContaining('Riwayat Aktivitas ('));
      expect(find.textContaining('Riwayat Aktivitas ('), findsOneWidget);
    },
  );

  testWidgets(
    '5 & 6. Pemilih tanaman pada grafik bekerja dan tidak mencampur data tanaman berbeda',
    (tester) async {
      await _seedRichAllModulesData();

      await tester.pumpWidget(const MaterialApp(home: SolainsightPage()));
      await tester.pumpAndSettle();

      await _scrollToWidget(tester, find.byType(InsightGrowthChartCard));

      // Urutan dari terbaru (latestActivityAt):
      // index 0: Tomat Ceri Teras Timur Super Panjang (2026-12-01 10:00) -> spots [60.0, 85.0]
      final chartFinder0 = find.byKey(
        const Key('growth_line_chart_Tomat Ceri Teras Timur Super Panjang'),
      );
      expect(chartFinder0, findsOneWidget);
      final chart0 = tester.widget<LineChart>(chartFinder0);
      expect(
        chart0.data.lineBarsData.single.spots.map((s) => s.y).toList(),
        [60.0, 85.0],
      );

      // Pilih tanaman ke-1: Cabai Merah Blok A (2026-12-01 08:00) -> spots [20.0, 32.0, 42.5]
      await tester.ensureVisible(find.byKey(const Key('growth_plant_chip_1')));
      await tester.tap(find.byKey(const Key('growth_plant_chip_1')));
      await tester.pumpAndSettle();

      expect(chartFinder0, findsNothing);
      final chartFinder1 = find.byKey(
        const Key('growth_line_chart_Cabai Merah Blok A'),
      );
      expect(chartFinder1, findsOneWidget);
      final chart1 = tester.widget<LineChart>(chartFinder1);
      expect(
        chart1.data.lineBarsData.single.spots.map((s) => s.y).toList(),
        [20.0, 32.0, 42.5],
      );

      // Pilih tanaman ke-2: Terong Ungu Pot Baru (0 catatan pengukuran -> tidak ada LineChart buatan)
      await tester.ensureVisible(find.byKey(const Key('growth_plant_chip_2')));
      await tester.tap(find.byKey(const Key('growth_plant_chip_2')));
      await tester.pumpAndSettle();

      expect(find.byType(LineChart), findsNothing);
      expect(
        find.textContaining('membutuhkan minimal 2 titik pengukuran nyata'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    '7 & 8. SOLASOIL skor null tampil Belum Dapat Dinilai & SOLACARE tanpa persentase buatan',
    (tester) async {
      await _seedRichAllModulesData();

      await tester.pumpWidget(const MaterialApp(home: SolainsightPage()));
      await tester.pumpAndSettle();

      // Verifikasi kartu Riwayat SOLASOIL
      await _scrollToWidget(tester, find.byType(InsightSoilHistoryCard));
      expect(
        find.descendant(
          of: find.byType(InsightSoilHistoryCard),
          matching: find.text('Belum Dapat Dinilai'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InsightSoilHistoryCard),
          matching: find.text('Sangat Sesuai (100/100)'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InsightSoilHistoryCard),
          matching: find.textContaining('null/100'),
        ),
        findsNothing,
      );

      // Verifikasi kartu Riwayat SOLACARE: kualitatif, tanpa '%'
      await _scrollToWidget(tester, find.byType(InsightCareHistoryCard));
      expect(
        find.descendant(
          of: find.byType(InsightCareHistoryCard),
          matching: find.text('Keyakinan Sedang'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InsightCareHistoryCard),
          matching: find.text('Menunggu Analisis'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InsightCareHistoryCard),
          matching: find.textContaining('%'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('9. Tombol refresh memuat ulang data terbaru dari storage', (
    tester,
  ) async {
    final controller = DashboardController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: SolainsightPage(controller: controller)),
    );
    await tester.pumpAndSettle();

    // Awalnya kosong
    expect(
      find.descendant(
        of: find.byKey(const Key('kpi_monitored_plants')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );

    // Tambah data baru di SharedPreferences lalu klik tombol refresh
    await _seedRichAllModulesData();
    await tester.tap(find.byKey(const Key('solainsight_refresh_button')));
    await tester.pumpAndSettle();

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
  });

  testWidgets('10. Layout tidak overflow pada layar sempit 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await _seedRichAllModulesData();

    await tester.pumpWidget(const MaterialApp(home: SolainsightPage()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    // Scroll dari atas sampai bagian terbawah (Riwayat Aktivitas)
    await _scrollToWidget(tester, find.textContaining('Riwayat Aktivitas ('));
    expect(tester.takeException(), isNull);
  });

  testWidgets('11. Navigasi kembali dari SOLAINSIGHT tetap berfungsi normal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SolainsightPage(),
                    ),
                  );
                },
                child: const Text('Buka SOLAINSIGHT'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buka SOLAINSIGHT'));
    await tester.pumpAndSettle();
    expect(find.byType(SolainsightPage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(SolainsightPage), findsNothing);
    expect(find.text('Buka SOLAINSIGHT'), findsOneWidget);
  });
}
