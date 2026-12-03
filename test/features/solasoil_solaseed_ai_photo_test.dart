import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/pages/solaseed_page.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_service.dart';
import 'package:solaterra/features/solaseed/services/seed_controller.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solasoil/models/soil_photo_analysis_result.dart';
import 'package:solaterra/features/solasoil/pages/solasoil_page.dart';
import 'package:solaterra/features/solasoil/services/soil_ai_service.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';

final Uint8List _valid1x1Png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1-5. SOLASOIL — AI Soil Photo Detection', () {
    testWidgets('Kamera & Galeri berfungsi, tidak ada pilihan komoditas/form manual, analisis berhasil & tersimpan tanpa base64', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pickedSources = <ImageSource>[];
      final mockClient = MockClient((req) async {
        expect(req.url.path, '/soil-analyze');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['mimeType'], 'image/png');
        expect((body['imageBase64'] as String).isNotEmpty, isTrue);
        // Tidak mengirim plantType / pH / parameter manual
        expect(body.containsKey('plantType'), isFalse);

        return http.Response(
          jsonEncode({
            'isPhotoSufficient': true,
            'visualCategory': 'Tanah Gelap Gembur (Indikasi Visual)',
            'colorDescription': 'Cokelat kehitaman merata',
            'estimatedTexture': 'Tampak lempung gembur berbutir halus',
            'structureAndAggregates': 'Agregat remah terlihat baik',
            'surfaceCondition': 'Tampak agak lembap tanpa genangan',
            'organicMatterIndication': 'Terlihat serpihan kompos dan humus halus',
            'foreignMaterials': 'Sedikit kerikil halus alami',
            'visualObservations': ['Permukaan remah dan tidak retak'],
            'potentialStrengths': ['Aerasi permukaan tampak cukup baik'],
            'potentialWeaknesses': ['Kondisi kimia belum dapat diukur dari foto'],
            'recommendations': ['Tambahkan mulsa organik tipis untuk menjaga kelembapan'],
            'confidenceLevel': 'sedang',
            'unmeasurableParametersNotice':
                SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            'limitations': [
              SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            ],
            'disclaimer': SoilPhotoAnalysisResult.defaultDisclaimer,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final controller = SoilController(
        aiService: SoilAiService(
          endpointUrl: 'http://127.0.0.1:8787/soil-analyze',
          client: mockClient,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolasoilPage(
            controller: controller,
            onPickPhoto: (source) async {
              pickedSources.add(source);
              return PickedSoilPhoto(
                bytes: _valid1x1Png,
                fileName: 'tanah_kebun.png',
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 5. Pastikan TIDAK ada form manual pH/kelembapan/tekstur maupun pilihan komoditas
      expect(find.byKey(const Key('soil_ph_field')), findsNothing);
      expect(find.byKey(const Key('soil_moisture_field')), findsNothing);
      expect(find.byKey(const Key('soil_texture_dropdown')), findsNothing);
      expect(find.text('Cabai Merah Besar'), findsNothing);

      // 1. Uji tombol Kamera
      final soilList = find.byKey(const Key('solasoil_scroll_view'));
      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_camera_button')),
        soilList,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solasoil_camera_button')));
      await tester.pumpAndSettle();
      expect(pickedSources, [ImageSource.camera]);
      expect(find.byKey(const Key('solasoil_photo_preview')), findsOneWidget);

      // 2. Uji tombol Galeri
      await tester.tap(find.byKey(const Key('solasoil_gallery_button')));
      await tester.pumpAndSettle();
      expect(pickedSources, [ImageSource.camera, ImageSource.gallery]);

      // 3. Jalankan Analisis Tanah
      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_analyze_button')),
        soilList,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solasoil_analyze_button')));
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_result_card')),
        soilList,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solasoil_result_card')), findsOneWidget);
      expect(find.text('Tanah Gelap Gembur (Indikasi Visual)'), findsWidgets);
      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_unmeasurable_notice')),
        soilList,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Belum dapat dipastikan melalui foto'),
        findsOneWidget,
      );

      // 11. Verifikasi tersimpan di SharedPreferences TANPA base64 & terbaca oleh SOLAINSIGHT/SOLALY
      final prefs = await SharedPreferences.getInstance();
      final rawSaved = prefs.getString(SoilStorageService.storageKey) ?? '';
      expect(rawSaved.isNotEmpty, isTrue);
      expect(rawSaved.contains('iVBORw0KGgo'), isFalse);

      final snapshot = await SolainsightAggregatorService().loadSnapshot();
      expect(snapshot.soilAnalyses.length, 1);
      expect(snapshot.soilAnalyses.first.isPhotoAnalysis, isTrue);

      final solalyCtx = await SolalyContextBuilder().buildContext();
      expect(solalyCtx.solasoil.recordCount, 1);
      expect(solalyCtx.solasoil.latestPh, isNull);
      expect(solalyCtx.solasoil.latestScore, isNull);

      controller.dispose();
    });

    test('4. Foto tanah tidak jelas ditolak dengan pesan tepat & keyakinan rendah', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'isPhotoSufficient': false,
            'visualCategory': 'Foto Tidak Memadai',
            'colorDescription': 'Tidak dapat diamati',
            'estimatedTexture': 'Tidak dapat ditentukan',
            'structureAndAggregates': 'Tidak terlihat',
            'surfaceCondition': 'Tidak terlihat',
            'organicMatterIndication': 'Tidak terlihat',
            'foreignMaterials': 'Tidak terlihat',
            'visualObservations': ['Objek foto bukan permukaan tanah'],
            'potentialStrengths': [],
            'potentialWeaknesses': ['Foto buram atau bukan tanah'],
            'recommendations': ['Ambil ulang foto permukaan tanah yang jelas'],
            'confidenceLevel': 'rendah',
            'unmeasurableParametersNotice':
                SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            'limitations': [
              SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            ],
            'disclaimer': SoilPhotoAnalysisResult.defaultDisclaimer,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final controller = SoilController(
        aiService: SoilAiService(
          endpointUrl: 'http://127.0.0.1:8787/soil-analyze',
          client: mockClient,
        ),
      );
      final rec = await controller.analyzeSoilPhoto(
        bytes: _valid1x1Png,
        fileName: 'blur.png',
      );
      expect(rec, isNotNull);
      expect(rec!.analysisStatus, 'Foto Kurang Jelas');
      expect(rec.photoResult!.isPhotoSufficient, isFalse);
      expect(rec.photoResult!.visualCategory, 'Foto Tidak Memadai');
      expect(rec.photoResult!.confidenceLevel, 'rendah');
      controller.dispose();
    });
  });

  group('6-11. SOLASEED — Automatic Seed Identification & Quality Analysis', () {
    testWidgets('Kamera & Galeri berfungsi, tanpa pilihan komoditas/tipe sampel manual, identifikasi otomatis benih kering & bibit semai', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pickedSources = <ImageSource>[];
      var callCount = 0;
      final mockClient = MockClient((req) async {
        callCount++;
        expect(req.url.path, '/seed-analyze');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        // Mode otomatis: tidak mengirim plantType atau sampleType manual
        expect(body.containsKey('plantType'), isFalse);
        expect(body.containsKey('sampleType'), isFalse);

        if (callCount == 1) {
          return http.Response(
            jsonEncode({
              'isPhotoSufficient': true,
              'identifiedPlant': 'Cabai Merah Besar',
              'plantType': 'Cabai Merah Besar',
              'isPlantUncertain': false,
              'detectedSampleType': 'benih_kering',
              'sampleType': 'benih_kering',
              'visualConditionSummary':
                  'Biji tampak pipih krem seragam, bersih, tanpa bercak jamur.',
              'qualityCategory': 'Kondisi Visual Baik',
              'visualGrade': 'Kondisi Visual Baik',
              'confidenceLevel': 'sedang',
              'visualObservations': ['Warna biji krem cerah dan seragam'],
              'visibleIssues': [],
              'recommendations': ['Lakukan uji perkecambahan pada kertas lembap'],
              'limitations': [
                'Analisis visual foto tidak dapat mengukur persentase daya kecambah.',
              ],
              'disclaimer': SeedAnalysisResult.defaultDisclaimer,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        // Panggilan ke-2: bibit semai
        return http.Response(
          jsonEncode({
            'isPhotoSufficient': true,
            'identifiedPlant': 'Tomat Determinate',
            'plantType': 'Tomat Determinate',
            'isPlantUncertain': false,
            'detectedSampleType': 'bibit_semai',
            'sampleType': 'bibit_semai',
            'visualConditionSummary': 'Batang tegak kokoh dengan daun hijau segar.',
            'qualityCategory': 'Kondisi Visual Baik',
            'visualGrade': 'Kondisi Visual Baik',
            'confidenceLevel': 'tinggi',
            'visualObservations': ['Batang kokoh dan daun hijau merata'],
            'visibleIssues': [],
            'recommendations': ['Jaga penyiraman halus di pagi hari'],
            'limitations': [
              'Evaluasi visual tidak menggantikan pemeriksaan akar langsung.',
            ],
            'disclaimer': SeedAnalysisResult.defaultDisclaimer,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final controller = SeedController(
        aiService: SeedAiService(
          endpointUrl: 'http://127.0.0.1:8787/seed-analyze',
          client: mockClient,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaseedPage(
            controller: controller,
            onPickPhoto: (source) async {
              pickedSources.add(source);
              return PickedSeedPhoto(
                bytes: _valid1x1Png,
                fileName: 'benih.png',
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pastikan TIDAK ada chip pilihan komoditas maupun tipe sampel manual
      expect(find.byKey(const Key('solaseed_sample_benih_kering')), findsNothing);
      expect(find.byKey(const Key('solaseed_sample_bibit_semai')), findsNothing);
      expect(find.byKey(const Key('solaseed_crop_cabaiMerahBesar')), findsNothing);

      // 6 & 7. Kamera & Galeri berfungsi
      final seedList = find.byKey(const Key('solaseed_scroll_view'));
      await tester.dragUntilVisible(
        find.byKey(const Key('solaseed_camera_button')),
        seedList,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaseed_camera_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaseed_gallery_button')));
      await tester.pumpAndSettle();
      expect(pickedSources, [ImageSource.camera, ImageSource.gallery]);

      // 8 & 9. Analisis otomatis benih kering
      await tester.dragUntilVisible(
        find.byKey(const Key('solaseed_analyze_button')),
        seedList,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaseed_analyze_button')));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('solaseed_result_card')),
        seedList,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solaseed_result_card')), findsOneWidget);
      expect(find.text('Cabai Merah Besar'), findsOneWidget);
      expect(find.text('Benih Kering'), findsOneWidget);
      expect(find.text('Kondisi Visual Baik'), findsWidgets);

      // 9. Analisis otomatis ke-2: bibit semai
      await tester.dragUntilVisible(
        find.byKey(const Key('solaseed_analyze_button')),
        seedList,
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaseed_analyze_button')));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('solaseed_result_card')),
        seedList,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tomat Determinate'), findsOneWidget);
      expect(find.text('Bibit Semai'), findsOneWidget);

      // 11. Verifikasi tersimpan di SharedPreferences tanpa base64
      final prefs = await SharedPreferences.getInstance();
      final rawSaved = prefs.getString(SeedStorageService.storageKey) ?? '';
      expect(rawSaved.contains('iVBORw0KGgo'), isFalse);

      final reloaded = await const SeedStorageService().loadRecords();
      expect(reloaded.length, 2);

      controller.dispose();
    });

    test('10. Foto tidak dapat diidentifikasi tidak menghasilkan klasifikasi palsu', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'isPhotoSufficient': false,
            'identifiedPlant': SeedAnalysisResult.uncertainPlantLabel,
            'isPlantUncertain': true,
            'detectedSampleType': 'tidak_pasti',
            'visualConditionSummary': 'Objek tidak tampak jelas sebagai benih/bibit.',
            'qualityCategory': 'Identifikasi Belum Pasti',
            'confidenceLevel': 'rendah',
            'visualObservations': ['Foto terlalu gelap dan buram'],
            'visibleIssues': ['Tidak dapat dikenali'],
            'recommendations': ['Ambil ulang foto dengan pencahayaan terang'],
            'limitations': [
              'Analisis visual foto tidak dapat mengukur persentase daya kecambah.',
            ],
            'disclaimer': SeedAnalysisResult.defaultDisclaimer,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final controller = SeedController(
        aiService: SeedAiService(
          endpointUrl: 'http://127.0.0.1:8787/seed-analyze',
          client: mockClient,
        ),
      );
      final rec = await controller.analyzeSeedBytes(
        bytes: _valid1x1Png,
        fileName: 'unclear.png',
      );
      expect(rec, isNotNull);
      expect(rec!.plantType, 'Jenis tanaman belum dapat dipastikan');
      expect(rec.sampleType, SeedSampleType.tidakPasti);
      expect(rec.result!.visualGrade, SeedVisualGrade.fotoTidakMemadai);
      expect(rec.result!.visualGrade.label, 'Identifikasi Belum Pasti');
      expect(rec.result!.confidenceLevel, 'rendah');
      controller.dispose();
    });
  });
}
