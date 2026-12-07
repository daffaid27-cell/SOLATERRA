import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_garden_before_after_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_config.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';

const String _validPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

GardenPlanRecord _sampleRecord(String imagePath) {
  return GardenPlanRecord(
    id: 'garden-viz-rec-1',
    title: 'Kebun Balkon (Estimasi Foto)',
    imagePath: imagePath,
    createdAt: DateTime(2026, 12, 1, 10, 0),
    input: const GardenPlannerInput(
      locationType: GardenLocationType.balkon,
      lightCondition: GardenLightCondition.parsial,
      powerAvailability: GardenPowerAvailability.tersediaDekat,
      waterAvailability: GardenWaterAvailability.manual,
      desiredPlants: ['Cabai Rawit', 'Tomat Determinate'],
    ),
    analysisStatus: GardenAnalysisStatus.completed,
    result: const GardenAnalysisResult(
      isPhotoSufficient: true,
      locationSummary: 'Balkon semi-terbuka dengan lantai keramik.',
      recommendedSystem: GardenRecommendedSystem(
        name: 'Rak Pot Bertingkat dengan Tatakan Drainase',
        category: 'rak_pot',
        suitabilityReason: 'Hemat ruang lantai dan perawatan mudah.',
        difficultyLevel: 'pemula',
        spaceUsageNote: 'Letakkan di sisi dinding kanan.',
      ),
      suitablePlants: [
        GardenSuitablePlant(
          name: 'Cabai Rawit',
          reason: 'Adaptif di planter bag.',
          careNote: 'Taruh di sisi terang.',
        ),
      ],
      rackAndContainerNeeds: GardenRackAndContainerNeeds(
        summary: 'Rak besi galvanis 2 tingkat dan planter bag 15L.',
        items: ['Rak 2 tingkat', 'Planter bag 15L'],
      ),
      growLightNeeds: GardenGrowLightNeeds(
        isRequired: false,
        summary: 'Cahaya alami cukup.',
      ),
      electricalNeeds: GardenElectricalNeeds(
        isElectricityRequired: false,
        summary: 'Tidak wajib listrik.',
      ),
      waterAndPumpNeeds: GardenWaterAndPumpNeeds(
        isPumpRequired: false,
        irrigationType: 'Manual',
        summary: 'Siram manual.',
      ),
      safetyNotes: ['Pastikan kapasitas beban struktur balkon.'],
      installationSteps: ['Ukur ulang area dengan meteran.'],
    ),
  );
}

void main() {
  late Directory tempDir;
  late File beforePhoto;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_viz_test_');
    beforePhoto = File('${tempDir.path}${Platform.pathSeparator}before.png');
    await beforePhoto.writeAsBytes(base64Decode(_validPngBase64));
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

  group('Endpoint Resolution & GardenVisualizationService', () {
    test('menyelesaikan URL /garden-visualize dari explicit, base URL, atau derivasi endpoint lain', () {
      expect(
        GardenAiConfig.resolveVisualizeEndpointUrl(
          explicitVisualizeEndpoint: 'https://w.dev/garden-visualize',
          sharedBaseUrl: 'https://other.dev',
        ),
        'https://w.dev/garden-visualize',
      );
      expect(
        GardenAiConfig.resolveVisualizeEndpointUrl(
          explicitVisualizeEndpoint: '',
          gardenAnalyzeEndpoint: 'http://10.0.2.2:8787/garden-analyze',
        ),
        'http://10.0.2.2:8787/garden-visualize',
      );
      expect(
        GardenAiConfig.resolveVisualizeEndpointUrl(
          explicitVisualizeEndpoint: '',
          solacareEndpoint: 'http://10.0.2.2:8787/analyze',
        ),
        'http://10.0.2.2:8787/garden-visualize',
      );
    });

    test('mengirim foto asli + konteks desain ke /garden-visualize dan mendekode gambar hasil edit', () async {
      Map<String, dynamic>? captured;
      final service = GardenVisualizationService(
        endpointUrl: 'https://worker.test/garden-visualize',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'imageBase64': _validPngBase64,
              'mimeType': 'image/png',
              'changeDescription':
                  'Menambahkan rak pot bertingkat di sisi dinding kanan sambil mempertahankan lantai dan railing asli.',
              'modelUsed': 'gemini-3.1-flash-image',
              'conceptLabel': kGardenVisualizationConceptLabel,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final res = await service.generateBeforeAfterVisualization(
        record: _sampleRecord(beforePhoto.path),
      );

      expect(captured, isNotNull);
      expect(captured!['mimeType'], 'image/png');
      expect(captured!['imageBase64'], isNotEmpty);
      expect(
        captured!['recommendedSystemName'],
        'Rak Pot Bertingkat dengan Tatakan Drainase',
      );
      expect(res.imageBytes, isNotEmpty);
      expect(res.mimeType, 'image/png');
      expect(res.conceptLabel, kGardenVisualizationConceptLabel);
    });

    test('menangani error HTTP (404, 429, 503, 504), respons tanpa gambar, dan timeout tanpa membuat gambar palsu', () async {
      for (final status in [404, 429, 503, 504]) {
        final service = GardenVisualizationService(
          endpointUrl: 'https://worker.test/garden-visualize',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'error': 'Gagal $status'}),
              status,
            ),
          ),
        );
        await expectLater(
          () => service.generateBeforeAfterVisualization(
            record: _sampleRecord(beforePhoto.path),
          ),
          throwsA(
            isA<GardenVisualizationException>().having(
              (e) => e.message,
              'message',
              contains('Gagal $status'),
            ),
          ),
        );
      }

      // Respons 200 tetapi tanpa imageBase64 -> wajib ditolak!
      final noImageService = GardenVisualizationService(
        endpointUrl: 'https://worker.test/garden-visualize',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'changeDescription': 'Tanpa gambar'}),
            200,
          ),
        ),
      );
      await expectLater(
        () => noImageService.generateBeforeAfterVisualization(
          record: _sampleRecord(beforePhoto.path),
        ),
        throwsA(isA<GardenVisualizationException>()),
      );

      // Timeout
      final timeoutService = GardenVisualizationService(
        endpointUrl: 'https://worker.test/garden-visualize',
        requestTimeout: const Duration(milliseconds: 30),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        () => timeoutService.generateBeforeAfterVisualization(
          record: _sampleRecord(beforePhoto.path),
        ),
        throwsA(
          isA<GardenVisualizationException>().having(
            (e) => e.message,
            'message',
            contains('Waktu tunggu'),
          ),
        ),
      );
    });
  });

  group('GardenVisualizationStorageService (Isolasi & Persistensi)', () {
    test('menyimpan gambar ke solaspace_garden_visualizations, terhubung dengan record ID, tanpa Base64 di SharedPreferences, dan tetap ada saat dimuat ulang', () async {
      final storage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      final bytes = base64Decode(_validPngBase64);
      final savedPath = await storage.saveVisualizationImageBytes(
        gardenRecordId: 'garden-viz-rec-1',
        bytes: bytes,
        mimeType: 'image/png',
      );

      expect(
        savedPath,
        contains(GardenVisualizationStorageService.visualizationDirName),
      );
      expect(await File(savedPath).exists(), isTrue);

      final viz = GardenVisualizationRecord(
        id: 'v1',
        gardenRecordId: 'garden-viz-rec-1',
        beforeImagePath: beforePhoto.path,
        afterImagePath: savedPath,
        createdAt: DateTime(2026, 12, 1),
        systemName: 'Rak Pot Bertingkat',
        changeDescription: 'Perubahan konsep kebun.',
        modelUsed: 'gemini-3.1-flash-image',
      );
      await storage.upsertVisualization(viz);

      final prefs = await SharedPreferences.getInstance();
      final rawPrefs = prefs.getString(
        GardenVisualizationStorageService.storageKey,
      );
      expect(rawPrefs, isNotNull);
      expect(rawPrefs, isNot(contains(_validPngBase64)));
      expect(prefs.getString('solaspace_plan_records'), isNull);
      expect(prefs.getString('solacare_records'), isNull);

      // Simulasi buka ulang aplikasi -> muat berdasarkan gardenRecordId
      final reloaded = await storage.loadByGardenRecordId('garden-viz-rec-1');
      expect(reloaded, isNotNull);
      expect(reloaded!.afterImagePath, savedPath);
      expect(await File(reloaded.afterImagePath).exists(), isTrue);

      // Uji ekspor "Simpan Gambar"
      final exported = await storage.saveUserExportCopy(
        sourceImagePath: savedPath,
        gardenRecordId: 'garden-viz-rec-1',
      );
      expect(
        exported,
        contains(GardenVisualizationStorageService.exportDirName),
      );
      expect(await File(exported).exists(), isTrue);
    });
  });

  group('UI Before–After & Integrasi Tombol di SolaspaceAiGardenResultPage', () {
    testWidgets(
        'tombol Buat Visualisasi Kebun membuka halaman Before-After, menampilkan slider perbandingan, label konsep, simpan gambar, dan memuat ulang dari storage',
        (tester) async {
      final storage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      final vizService = GardenVisualizationService(
        endpointUrl: 'https://worker.test/garden-visualize',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'imageBase64': _validPngBase64,
              'mimeType': 'image/png',
              'changeDescription':
                  'Rak pot bertingkat ditambahkan di sisi balkon.',
              'modelUsed': 'gemini-3.1-flash-image',
              'conceptLabel': kGardenVisualizationConceptLabel,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );

      final record = _sampleRecord(beforePhoto.path);

      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceAiGardenResultPage(
            record: record,
            visualizationService: vizService,
            visualizationStorageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Entry point visualisasi Before-After dinonaktifkan dari UI SOLASPACE.
      expect(
        find.byKey(const Key('garden_result_create_visualization_button')),
        findsNothing,
      );

      // Uji halaman SolaspaceGardenBeforeAfterPage secara langsung untuk memastikan
      // komponen & layanan penyimpanan tetap teruji tanpa entry point UI di hasil.
      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceGardenBeforeAfterPage(
            record: record,
            visualizationService: vizService,
            storageService: storage,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SolaspaceGardenBeforeAfterPage), findsOneWidget);
      expect(find.text(kGardenVisualizationConceptLabel), findsOneWidget);

      // Klik Buat Visualisasi Kebun
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_viz_generate_button')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_viz_generate_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_viz_generate_button')));
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const Key('garden_viz_comparison_slider'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('garden_viz_comparison_slider')),
        findsOneWidget,
      );

      // Uji Simpan Gambar
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_viz_save_image_button')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_viz_save_image_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_viz_save_image_button')));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .textContaining('Gambar visualisasi tersimpan')
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Gambar visualisasi tersimpan'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_viz_description_card')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Rak pot bertingkat ditambahkan di sisi balkon.'),
        findsOneWidget,
      );

      // Muat ulang halaman Before-After -> harus otomatis memuat hasil tersimpan!
      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceGardenBeforeAfterPage(
            key: const ValueKey('reopened_viz'),
            record: record,
            visualizationService: vizService,
            storageService: storage,
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const Key('garden_viz_comparison_slider'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('garden_viz_comparison_slider')),
        findsOneWidget,
      );
    });

    testWidgets('saat provider gagal mengembalikan error jujur tanpa menampilkan gambar sesudah palsu', (tester) async {
      final storage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      final failingService = GardenVisualizationService(
        endpointUrl: 'https://worker.test/garden-visualize',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'error': 'Kuota image generation habis (429).'}),
            429,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceGardenBeforeAfterPage(
            record: _sampleRecord(beforePhoto.path),
            visualizationService: failingService,
            storageService: storage,
          ),
        ),
      );
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 40));
        if (find
            .byKey(const Key('garden_viz_generate_button'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_viz_generate_button')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_viz_generate_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_viz_generate_button')));
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const Key('garden_viz_error_card'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('garden_viz_error_card')), findsOneWidget);
      expect(
        find.textContaining('Kuota image generation habis (429).'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('garden_viz_comparison_slider')),
        findsNothing,
      );
    });
  });
}
