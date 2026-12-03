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
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_equipment_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

const String _validPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

Map<String, dynamic> _indoorAiResponseJson() {
  return {
    'isPhotoSufficient': true,
    'photoQualityNotes': <String>[],
    'detectedLocationType': 'indoor',
    'detectedLocationConfidence': 'tinggi',
    'isLocationUncertain': false,
    'detectedLocationReason':
        'Tampak dinding interior, plafon, lantai keramik dalam ruangan, dan jendela kaca.',
    'locationSummary':
        'Ruangan indoor dengan pencahayaan alami terbatas dari satu sisi jendela.',
    'locationPotentials': ['Suhu ruangan relatif stabil dan terlindung dari hujan'],
    'locationConstraints': [
      'Cahaya matahari langsung terbatas sehingga komoditas Solanaceae membutuhkan grow light',
    ],
    'dimensionEstimation': {
      'lengthRange': {'minM': 1.8, 'maxM': 2.4},
      'widthRange': {'minM': 1.0, 'maxM': 1.5},
      'confidence': 'perkiraan_kasar',
      'isRoughEstimateOnly': true,
      'isSuitableForFinalInstallation': false,
      'limitationReasons': ['Tanpa referensi skala terkalibrasi.'],
      'assumptions': <Map<String, dynamic>>[],
    },
    'recommendedSystem': {
      'name': 'Rak Pot Indoor dengan Grow Light Full-Spectrum',
      'category': 'rak_pot',
      'suitabilityReason':
          'Sesuai kondisi ruangan indoor dengan tatakan kedap air dan tambahan cahaya buatan.',
      'difficultyLevel': 'pemula',
      'spaceUsageNote': 'Letakkan merapat ke dinding dekat ventilasi.',
    },
    'alternativeSystems': <Map<String, dynamic>>[],
    'suitablePlants': [
      {
        'name': 'Cabai Rawit',
        'reason': 'Relatif adaptif pada pot 10-15L dengan bantuan grow light.',
        'careNote': 'Pastikan sirkulasi udara ruangan baik.',
      },
      {
        'name': 'Sirih Gading', // harus disaring keluar oleh validasi Solanaceae!
        'reason': 'Tanaman hias indoor.',
        'careNote': '',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Rak 2 tingkat dengan tatakan drainase kedap air.',
      'items': ['Rak besi 2 tingkat', 'Planter bag 10-15L', 'Tatakan drainase'],
    },
    'growLightNeeds': {
      'isRequired': true,
      'summary': 'Wajib untuk komoditas Solanaceae di ruangan indoor.',
      'specifications': ['LED grow light full-spectrum tahan percikan'],
      'placementNote': 'Gantung di atas tajuk tanaman.',
    },
    'electricalNeeds': {
      'isElectricityRequired': true,
      'summary': 'Memerlukan suplai listrik untuk grow light dan timer.',
      'requirements': ['Stopkontak dengan proteksi RCD/ELCB'],
      'safetyNotes': ['Pisahkan kabel listrik dari area penyiraman.'],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': false,
      'irrigationType': 'Manual',
      'summary': 'Penyiraman manual terukur dengan tatakan penampung.',
      'items': ['Gembor berujung halus'],
    },
    'supportingEquipment': ['Meteran', 'Tatakan drainase'],
    'safetyNotes': [
      // Contoh catatan beban balkon yang menyusup -> HARUS tersaring untuk indoor!
      'Khusus rooftop/balkon: pastikan kapasitas beban struktur sebelum memasang rak.',
      'Gunakan tatakan drainase kedap air agar lantai ruangan tetap kering dan pisahkan listrik dari air dengan RCD/ELCB.',
    ],
    'installationSteps': ['Ukur ulang ruang dengan meteran.', 'Pasang rak indoor.'],
    'assumptions': ['Dimensi diperkirakan kasar dari foto.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

Map<String, dynamic> _balkonAiResponseJson() {
  return {
    'isPhotoSufficient': true,
    'photoQualityNotes': <String>[],
    'detectedLocationType': 'balkon',
    'detectedLocationConfidence': 'tinggi',
    'isLocationUncertain': false,
    'detectedLocationReason':
        'Tampak pagar railing balkon semi-terbuka menghadap luar bangunan.',
    'locationSummary':
        'Balkon semi-terbuka dengan akses angin alami dan cahaya parsial.',
    'locationPotentials': ['Sirkulasi udara alami baik'],
    'locationConstraints': ['Lebar area terbatas'],
    'dimensionEstimation': {
      'lengthRange': {'minM': 2.0, 'maxM': 2.6},
      'widthRange': {'minM': 1.0, 'maxM': 1.3},
      'confidence': 'perkiraan_kasar',
      'isRoughEstimateOnly': true,
      'isSuitableForFinalInstallation': false,
      'limitationReasons': ['Tanpa referensi skala terkalibrasi.'],
      'assumptions': <Map<String, dynamic>>[],
    },
    'recommendedSystem': {
      'name': 'Rak Pot Balkon Ramping',
      'category': 'rak_pot',
      'suitabilityReason': 'Hemat ruang balkon tanpa pompa.',
      'difficultyLevel': 'pemula',
      'spaceUsageNote': 'Susun sepanjang satu sisi dinding.',
    },
    'alternativeSystems': <Map<String, dynamic>>[],
    'suitablePlants': [
      {
        'name': 'Tomat Determinate',
        'reason': 'Tajuk kompak cocok untuk planter bag di balkon terang.',
        'careNote': 'Beri ajir ringan dan siram teratur.',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Rak ramping dan planter bag 15L.',
      'items': ['Rak ramping', 'Planter bag 15L'],
    },
    'growLightNeeds': {
      'isRequired': false,
      'summary': 'Cahaya alami balkon memadai bila >4 jam.',
      'specifications': <String>[],
      'placementNote': '',
    },
    'electricalNeeds': {
      'isElectricityRequired': false,
      'summary': 'Tidak wajib listrik.',
      'requirements': <String>[],
      'safetyNotes': <String>[],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': false,
      'irrigationType': 'Manual',
      'summary': 'Penyiraman manual.',
      'items': ['Gembor 5L'],
    },
    'supportingEquipment': ['Meteran', 'Gembor'],
    'safetyNotes': [
      'Khusus rooftop/balkon: pastikan kapasitas beban struktur lantai balkon sebelum memasang rak berat atau wadah media basah.',
    ],
    'installationSteps': ['Ukur ulang balkon dengan meteran.'],
    'assumptions': ['Dimensi diperkirakan kasar dari foto.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

void main() {
  late Directory tempDir;
  late File samplePhoto;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_autoloc_test_');
    samplePhoto = File('${tempDir.path}${Platform.pathSeparator}room.png');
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

  group('Auto-Detection Lokasi, Tanpa Default Balkon & Keselamatan Kontekstual', () {
    test('GardenPlannerInput kosong valid dan tidak mengirim locationType buatan ke payload API', () {
      const emptyInput = GardenPlannerInput();
      expect(emptyInput.locationType, isNull);
      expect(emptyInput.lightCondition, isNull);
      expect(emptyInput.powerAvailability, isNull);
      expect(emptyInput.waterAvailability, isNull);
      expect(emptyInput.estimatedLengthM, isNull);
      expect(emptyInput.estimatedWidthM, isNull);
      expect(emptyInput.validate(), isEmpty);

      final apiPayload = emptyInput.toApiPayload();
      expect(apiPayload.containsKey('locationType'), isFalse);
      expect(apiPayload.containsKey('lightCondition'), isFalse);
      expect(apiPayload.containsKey('powerAvailability'), isFalse);
      expect(apiPayload.containsKey('waterAvailability'), isFalse);
      expect(apiPayload.containsKey('estimatedLengthM'), isFalse);
      expect(apiPayload.containsKey('estimatedWidthM'), isFalse);
    });

    test('klasifikasi indoor menyaring peringatan struktur balkon/rooftop dan non-Solanaceae; balkon mempertahankannya', () {
      final indoorResult = GardenAnalysisResult.fromJson(_indoorAiResponseJson());
      expect(
        indoorResult.detectedLocationType,
        DetectedGardenLocationType.indoor,
      );
      expect(indoorResult.isLocationUncertain, isFalse);
      // Sirih Gading wajib tersaring -> hanya Cabai Rawit yang tersisa!
      expect(
        indoorResult.suitablePlants.map((p) => p.name).toList(),
        ['Cabai Rawit'],
      );
      // Peringatan beban struktur balkon/rooftop wajib TIDAK muncul pada indoor!
      expect(
        indoorResult.safetyNotes.any(
          (n) => RegExp(r'balkon|rooftop', caseSensitive: false).hasMatch(n),
        ),
        isFalse,
      );

      // Peralatan indoor juga tidak mencantumkan peringatan balkon/rooftop
      const equipService = GardenEquipmentService();
      final indoorGear = equipService.buildRecommendations(
        input: const GardenPlannerInput(),
        aiResult: indoorResult,
      );
      final safetyGearIndoor = indoorGear.firstWhere(
        (e) => e.id == 'eq_safety_gear',
      );
      expect(safetyGearIndoor.minimumSpec.toLowerCase(), isNot(contains('balkon')));
      expect(safetyGearIndoor.minimumSpec.toLowerCase(), isNot(contains('rooftop')));

      // Balkon tetap terdeteksi sebagai balkon & mempertahankan peringatan beban struktur balkon
      final balkonResult = GardenAnalysisResult.fromJson(_balkonAiResponseJson());
      expect(
        balkonResult.detectedLocationType,
        DetectedGardenLocationType.balkon,
      );
      expect(
        balkonResult.safetyNotes.any((n) => n.toLowerCase().contains('beban struktur')),
        isTrue,
      );
      final balkonGear = equipService.buildRecommendations(
        input: const GardenPlannerInput(),
        aiResult: balkonResult,
      );
      final safetyGearBalkon = balkonGear.firstWhere(
        (e) => e.id == 'eq_safety_gear',
      );
      expect(safetyGearBalkon.minimumSpec.toLowerCase(), contains('balkon'));

      // Lokasi tidak yakin -> tetap jujur belum_dapat_dipastikan
      final uncertain = GardenAnalysisResult.fromJson({
        'isPhotoSufficient': false,
        'detectedLocationType': 'belum_dapat_dipastikan',
        'detectedLocationConfidence': 'rendah',
        'isLocationUncertain': true,
        'locationSummary': 'Foto terlalu dekat sehingga jenis lokasi tidak dapat dipastikan.',
        'recommendedSystem': {'name': 'Rak Pot Modular'},
      });
      expect(
        uncertain.detectedLocationType,
        DetectedGardenLocationType.belumDapatDipastikan,
      );
      expect(uncertain.isLocationUncertain, isTrue);
    });

    testWidgets(
        'halaman pertama kali dibuka TIDAK memilih Balkon; analisis berjalan cukup dengan foto saja dan mendeteksi ruangan indoor',
        (tester) async {
      Map<String, dynamic>? capturedPayload;
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final aiService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: MockClient((request) async {
          capturedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_indoorAiResponseJson()),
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

      // 1. Cek bahwa TIDAK ada chip lokasi (termasuk Balkon) maupun input teknis di halaman AI!
      for (final loc in GardenLocationType.values) {
        expect(
          find.byKey(Key('garden_form_location_${loc.apiValue}')),
          findsNothing,
          reason:
              'Halaman AI tidak boleh menampilkan chip lokasi ${loc.displayName}',
        );
      }
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(TextField), findsNothing);

      // 2. Pilih foto langsung tanpa memilih lokasi / dimensi / teknis apa pun!
      await tester.ensureVisible(
        find.byKey(const Key('garden_form_gallery_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_form_gallery_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // 3. Langsung tekan tombol Analisis Lokasi dengan AI!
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

      // Verifikasi payload TIDAK mengirim locationType buatan (bukan balkon!)
      expect(capturedPayload, isNotNull);
      expect(capturedPayload!.containsKey('locationType'), isFalse);
      expect(capturedPayload!.containsKey('estimatedLengthM'), isFalse);
      expect(capturedPayload!.containsKey('estimatedWidthM'), isFalse);

      // Verifikasi halaman hasil menampilkan Ruangan Indoor & tidak ada peringatan struktur balkon
      expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
      expect(find.textContaining('Ruangan Indoor'), findsAtLeastNWidgets(1));

      final resultListScroll = find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_safety_card')),
        220,
        scrollable: resultListScroll,
      );
      expect(find.textContaining('kapasitas beban struktur'), findsNothing);
    });
  });
}
