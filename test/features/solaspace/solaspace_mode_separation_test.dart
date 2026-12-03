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
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_site_condition.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_garden_before_after_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_plan_form_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';

const String _validPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

const List<String> _expectedSevenSolanaceae = [
  'Cabai Merah Besar',
  'Cabai Rawit',
  'Tomat Determinate',
  'Tomat Indeterminate',
  'Terong Ungu',
  'Kentang Konsumsi',
  'Paprika',
];

Map<String, dynamic> _mockAiIndoorWithNonSolanaceae() {
  return {
    'isPhotoSufficient': true,
    'photoQualityNotes': <String>[],
    'detectedLocationType': 'indoor',
    'detectedLocationConfidence': 'tinggi',
    'isLocationUncertain': false,
    'detectedLocationReason':
        'Terlihat dinding interior, plafon, dan jendela dalam ruangan.',
    'locationSummary':
        'Ruangan indoor dengan cahaya alami terbatas; keberadaan stopkontak dan keran belum diketahui dari foto.',
    'locationPotentials': ['Area terlindung dari hujan langsung'],
    'locationConstraints': [
      'Cahaya matahari langsung terbatas; stopkontak dan sumber air belum diketahui dari foto',
    ],
    'dimensionEstimation': {
      'lengthRange': {'minM': 2.0, 'maxM': 2.6},
      'widthRange': {'minM': 1.2, 'maxM': 1.6},
      'confidence': 'perkiraan_kasar',
      'isRoughEstimateOnly': true,
      'isSuitableForFinalInstallation': false,
      'limitationReasons': ['Foto tunggal tanpa referensi skala terkalibrasi.'],
      'assumptions': <Map<String, dynamic>>[],
    },
    'recommendedSystem': {
      'name': 'Rak Pot Indoor dengan Grow Light Full-Spectrum',
      'category': 'rak_pot',
      'suitabilityReason': 'Sesuai ruang indoor dengan tatakan kedap air.',
      'difficultyLevel': 'pemula',
      'spaceUsageNote': 'Tempatkan di sisi dinding berventilasi.',
    },
    'alternativeSystems': <Map<String, dynamic>>[],
    'suitablePlants': [
      {
        'name': 'Cabai Rawit',
        'reason': 'Relatif adaptif pada pot 10-15L dengan grow light.',
        'careNote': 'Jaga sirkulasi udara ruangan.',
      },
      {
        'name': 'Mint', // non-Solanaceae: wajib tersaring!
        'reason': 'Herba indoor.',
        'careNote': '',
      },
      {
        'name': 'Sirih Gading', // non-Solanaceae: wajib tersaring!
        'reason': 'Tanaman hias.',
        'careNote': '',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Rak 2 tingkat dan planter bag 10-15L.',
      'items': ['Rak besi 2 tingkat', 'Planter bag 10-15L', 'Tatakan drainase'],
    },
    'growLightNeeds': {
      'isRequired': true,
      'summary': 'Wajib untuk komoditas Solanaceae di ruangan indoor.',
      'specifications': ['LED grow light full-spectrum'],
      'placementNote': 'Gantung di atas tajuk.',
    },
    'electricalNeeds': {
      'isElectricityRequired': true,
      'summary':
          'Membutuhkan listrik untuk grow light; posisi stopkontak belum diketahui dari foto.',
      'requirements': ['Stopkontak dengan proteksi RCD/ELCB'],
      'safetyNotes': ['Pisahkan kabel listrik dari area penyiraman.'],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': false,
      'irrigationType': 'Manual',
      'summary':
          'Penyiraman manual; keberadaan keran air belum diketahui dari foto.',
      'items': ['Gembor berujung halus'],
    },
    'supportingEquipment': ['Meteran', 'Tatakan drainase'],
    'safetyNotes': [
      'Gunakan tatakan drainase kedap air agar lantai ruangan tidak basah.',
    ],
    'installationSteps': ['Ukur ulang ruang dengan meteran.', 'Pasang rak.'],
    'assumptions': ['Dimensi diperkirakan kasar dari foto.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempDir;
  late File samplePhoto;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_mode_sep_test_');
    samplePhoto = File('${tempDir.path}${Platform.pathSeparator}lokasi.png');
    await samplePhoto.writeAsBytes(base64Decode(_validPngBase64));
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

  group('Pemisahan Total Mode AI dan Perencanaan Manual SOLASPACE', () {
    test('batasan 7 komoditas Solanaceae berlaku identik pada mode AI dan Manual',
        () {
      expect(
        GardenPlantPreferences.selectablePlants,
        equals(_expectedSevenSolanaceae),
      );
      expect(
        SpaceCropId.values.map((c) => c.displayName).toList(),
        equals(_expectedSevenSolanaceae),
      );
    });

    testWidgets(
        'halaman awal AI hanya berisi kamera, galeri, preview, tombol analisis, dan riwayat — tanpa input teknis apa pun',
        (tester) async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);

      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceAiGardenPage(
            storageService: storage,
            imagePickerOverride: (_) async => XFile(samplePhoto.path),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Elemen yang WAJIB ada pada halaman AI:
      expect(find.byKey(const Key('garden_form_camera_button')), findsOneWidget);
      expect(find.byKey(const Key('garden_form_gallery_button')), findsOneWidget);
      expect(find.byKey(const Key('garden_form_submit_button')), findsOneWidget);
      expect(find.text('Riwayat Analisis AI'), findsOneWidget);

      // Elemen input teknis yang DILARANG ada pada halaman AI:
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(DropdownButton<dynamic>), findsNothing);
      expect(find.byKey(const Key('garden_form_length_field')), findsNothing);
      expect(find.byKey(const Key('garden_form_width_field')), findsNothing);
      expect(find.byKey(const Key('garden_form_height_field')), findsNothing);
      expect(find.byKey(const Key('garden_form_location_balkon')), findsNothing);
      expect(find.byKey(const Key('garden_form_light_parsial')), findsNothing);
      expect(find.byKey(const Key('garden_form_power_tersedia_dekat')), findsNothing);
      expect(find.byKey(const Key('garden_form_water_dekat_keran')), findsNothing);
      expect(find.byKey(const Key('garden_form_plant_free')), findsNothing);

      // Pilih foto -> preview tampil
      await tester.tap(find.byKey(const Key('garden_form_gallery_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('garden_form_photo_preview')), findsOneWidget);
    });

    testWidgets(
        'mode AI menganalisis foto murni tanpa input teknis, auto-detect lokasi, menyaring non-Solanaceae, dan menyediakan Before-After',
        (tester) async {
      Map<String, dynamic>? capturedPayload;
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final aiService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: MockClient((request) async {
          capturedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_mockAiIndoorWithNonSolanaceae()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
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

      await tester.tap(find.byKey(const Key('garden_form_camera_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_form_submit_button')),
        200,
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

      // Payload murni foto tanpa input teknis buatan
      expect(capturedPayload, isNotNull);
      expect(capturedPayload!['imageBase64'], isNotEmpty);
      expect(capturedPayload!.containsKey('locationType'), isFalse);
      expect(capturedPayload!.containsKey('estimatedLengthM'), isFalse);
      expect(capturedPayload!.containsKey('estimatedWidthM'), isFalse);
      expect(capturedPayload!.containsKey('lightCondition'), isFalse);
      expect(capturedPayload!.containsKey('powerAvailability'), isFalse);
      expect(capturedPayload!.containsKey('waterAvailability'), isFalse);
      expect(capturedPayload!.containsKey('desiredPlants'), isFalse);

      // Halaman hasil AI lengkap: lokasi terdeteksi, 7 Solanaceae saja, semua tab & Before-After
      expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
      expect(find.textContaining('Ruangan Indoor'), findsAtLeastNWidgets(1));
      expect(find.text('Mint'), findsNothing);
      expect(find.text('Sirih Gading'), findsNothing);

      expect(
        find.byKey(const Key('garden_result_tab_overview')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('garden_result_tab_electrical')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('garden_result_tab_water')), findsOneWidget);
      expect(
        find.byKey(const Key('garden_result_tab_economics')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('garden_result_tab_equipment')),
        findsOneWidget,
      );

      final resultScrollable = find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_create_visualization_button')),
        220,
        scrollable: resultScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const Key('garden_result_create_visualization_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('garden_result_create_visualization_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SolaspaceGardenBeforeAfterPage), findsOneWidget);
    });

    testWidgets(
        'halaman Perencanaan Manual memiliki semua input teknis (lokasi, dimensi, cahaya, listrik, air, 7 Solanaceae, metode) dan kalkulasi deterministik tidak berubah',
        (tester) async {
      const planner = SpacePlannerService();
      const storage = SpaceStorageService();

      // Baseline perhitungan deterministik tanpa siteCondition
      final baseline = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Baseline Kentang',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'baseline-id',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: SolaspacePlanFormPage(
            plannerService: planner,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Isi dimensi lahan
      await tester.enterText(
        find.byKey(const Key('space_form_title_field')),
        'Kebun Manual Kentang',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_length_m_field')),
        '4',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_width_m_field')),
        '2.8',
      );

      // 2. Pilih komoditas Solanaceae (Kentang Konsumsi)
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_crop_dropdown')),
      );
      await tester.tap(find.text('Kentang Konsumsi').last);
      await tester.pumpAndSettle();

      // 3. Lengkapi parameter teknis lebar parit manual
      await tester.scrollUntilVisible(
        find.byKey(const Key('space_form_furrow_width_field')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('space_form_furrow_width_field')),
        '40',
      );

      // 4. Pilih input kondisi lokasi & utilitas teknis di mode Manual
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_location_halaman')),
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_light_penuh')),
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_power_tersediaDekat')),
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_water_dekatKeran')),
      );

      // 5. Submit -> navigasi ke SolaspaceResultPage
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      expect(find.byType(SolaspaceResultPage), findsOneWidget);
      expect(
        find.byKey(const Key('space_result_site_condition_chips')),
        findsOneWidget,
      );
      expect(find.text('Lokasi: Halaman'), findsOneWidget);
      expect(find.text('Cahaya: Matahari Penuh (>5 jam)'), findsOneWidget);
      expect(find.text('Listrik: Stopkontak Dekat'), findsOneWidget);
      expect(find.text('Air: Dekat Keran Air'), findsOneWidget);

      // 6. Verifikasi perhitungan deterministik 100% identik & tersimpan di storage
      final saved = await storage.loadRecords();
      expect(saved, hasLength(1));
      final record = saved.first;
      expect(
        record.result?.estimatedPlantCapacity,
        baseline.result?.estimatedPlantCapacity,
      );
      expect(record.result?.bedCount, baseline.result?.bedCount);
      expect(record.result?.totalAreaSqm, baseline.result?.totalAreaSqm);
      expect(
        record.result?.estimatedYieldRefGram,
        baseline.result?.estimatedYieldRefGram,
      );
      expect(record.siteCondition?.locationType, SpaceLocationType.halaman);
      expect(record.siteCondition?.lightCondition, SpaceLightCondition.penuh);
      expect(
        record.siteCondition?.powerAvailability,
        SpacePowerAvailability.tersediaDekat,
      );
      expect(
        record.siteCondition?.waterAvailability,
        SpaceWaterAvailability.dekatKeran,
      );
    });
  });
}
