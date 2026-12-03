import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaly/services/solaly_local_responder.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/pages/solaseed_page.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_config.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_service.dart';
import 'package:solaterra/features/solaseed/services/seed_controller.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/main.dart';

File _createTempImageFileSync(
  Directory dir, {
  int bytes = 128,
  String name = 'seed_sample.jpg',
}) {
  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(List<int>.filled(bytes, 42));
  return file;
}

Future<File> _createTempImageFile(
  Directory dir, {
  int bytes = 128,
  String name = 'seed_sample.jpg',
}) async {
  return _createTempImageFileSync(dir, bytes: bytes, name: name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaseed_test_');
  });

  tearDown(() async {
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {
      // Abaikan lock file sementara di Windows setelah Image.file test.
    }
  });

  test(
    '1 & 2. Model, JSON roundtrip, defensive parsing, dan SeedStorageService',
    () async {
      const result = SeedAnalysisResult(
        isPhotoSufficient: true,
        plantType: 'Cabai Merah Besar',
        sampleType: SeedSampleType.benihKering,
        visualGrade: SeedVisualGrade.baik,
        visualObservations: ['Kulit biji cerah seragam'],
        visibleIssues: [],
        recommendations: ['Simpan kering sebelum semai'],
        limitations: ['Tidak mengukur daya kecambah'],
      );
      final record = SeedAnalysisRecord(
        id: 'seed_1',
        plantType: 'Cabai Merah Besar',
        sampleType: SeedSampleType.benihKering,
        imagePath: '/tmp/seed.jpg',
        createdAt: DateTime(2026, 12, 3, 9, 0),
        analysisStatus: SeedAnalysisStatus.completed,
        result: result,
      );

      final roundTrip = SeedAnalysisRecord.fromJson(record.toJson());
      expect(roundTrip, isNotNull);
      expect(roundTrip!.sampleType, SeedSampleType.benihKering);
      expect(roundTrip.result!.visualGrade, SeedVisualGrade.baik);

      expect(SeedAnalysisRecord.fromJson(null), isNull);
      expect(SeedAnalysisRecord.fromJson({'id': ''}), isNull);

      const storage = SeedStorageService();
      await storage.upsertRecord(record);
      final loaded = await storage.loadRecords();
      expect(loaded.length, 1);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(SeedStorageService.storageKey, '{corrupt');
      expect(await storage.loadRecords(), isEmpty);
    },
  );

  test(
    '3 & 4. SeedAiConfig dan SeedAiService menguji kedua tipe sampel, foto tidak memadai, >4MB, timeout, dan offline',
    () async {
      expect(
        SeedAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          sharedBaseUrl: 'https://worker.dev/',
        ),
        'https://worker.dev/seed-analyze',
      );
      expect(
        SeedAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          solacareEndpoint: 'https://worker.dev/analyze',
        ),
        'https://worker.dev/seed-analyze',
      );

      final validFile = _createTempImageFileSync(tempDir);
      final oversizedFile = await _createTempImageFile(
        tempDir,
        bytes: SeedAiConfig.maxImageBytes + 10,
        name: 'seed_oversized.jpg',
      );

      // Benih kering + bibit semai + foto tidak memadai
      var callCount = 0;
      final client = MockClient((request) async {
        callCount++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (callCount == 1) {
          expect(body['sampleType'], 'benih_kering');
          return http.Response(
            jsonEncode({
              'isPhotoSufficient': true,
              'plantType': 'Cabai Merah Besar',
              'sampleType': 'benih_kering',
              'visualGrade': 'Baik',
              'visualObservations': ['Biji seragam'],
              'visibleIssues': [],
              'recommendations': ['Lakukan uji perkecambahan sederhana'],
              'limitations': ['Tidak mengukur daya kecambah'],
              'disclaimer': SeedAnalysisResult.defaultDisclaimer,
            }),
            200,
          );
        }
        if (callCount == 2) {
          expect(body['sampleType'], 'bibit_semai');
          return http.Response(
            jsonEncode({
              'isPhotoSufficient': true,
              'plantType': 'Tomat Determinate',
              'sampleType': 'bibit_semai',
              'visualGrade': 'Cukup',
              'visualObservations': ['Batang tegak'],
              'visibleIssues': ['Sedikit pucat'],
              'recommendations': ['Tambah cahaya pagi'],
              'limitations': [],
              'disclaimer': SeedAnalysisResult.defaultDisclaimer,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'isPhotoSufficient': false,
            'plantType': 'Paprika',
            'sampleType': 'benih_kering',
            'visualGrade': 'Foto Tidak Memadai',
            'visualObservations': ['Buram'],
            'visibleIssues': [],
            'recommendations': ['Foto ulang lebih dekat'],
            'limitations': ['Gambar tidak fokus'],
            'disclaimer': SeedAnalysisResult.defaultDisclaimer,
          }),
          200,
        );
      });

      final service = SeedAiService(
        endpointUrl: 'https://worker.test/seed-analyze',
        client: client,
      );

      final dryRes = await service.analyzeSeedImage(
        imagePath: validFile.path,
        plantType: 'Cabai Merah Besar',
        sampleType: SeedSampleType.benihKering,
      );
      expect(dryRes.sampleType, SeedSampleType.benihKering);
      expect(dryRes.visualGrade, SeedVisualGrade.baik);

      final seedlingRes = await service.analyzeSeedImage(
        imagePath: validFile.path,
        plantType: 'Tomat Determinate',
        sampleType: SeedSampleType.bibitSemai,
      );
      expect(seedlingRes.sampleType, SeedSampleType.bibitSemai);
      expect(seedlingRes.visualGrade, SeedVisualGrade.cukup);

      final blurRes = await service.analyzeSeedImage(
        imagePath: validFile.path,
        plantType: 'Paprika',
        sampleType: SeedSampleType.benihKering,
      );
      expect(blurRes.isPhotoSufficient, isFalse);
      expect(blurRes.visualGrade, SeedVisualGrade.fotoTidakMemadai);

      // > 4 MB ditolak sebelum kirim
      await expectLater(
        service.analyzeSeedImage(
          imagePath: oversizedFile.path,
          plantType: 'Cabai',
          sampleType: SeedSampleType.benihKering,
        ),
        throwsA(isA<SeedAiException>()),
      );

      // Timeout & Offline
      final timeoutSvc = SeedAiService(
        endpointUrl: 'https://worker.test/seed-analyze',
        client: MockClient((_) async => throw TimeoutException('timeout')),
      );
      await expectLater(
        timeoutSvc.analyzeSeedImage(
          imagePath: validFile.path,
          plantType: 'Cabai',
          sampleType: SeedSampleType.benihKering,
        ),
        throwsA(isA<SeedAiException>()),
      );

      final offlineSvc = SeedAiService(
        endpointUrl: 'https://worker.test/seed-analyze',
        client: MockClient((_) async => throw const SocketException('offline')),
      );
      await expectLater(
        offlineSvc.analyzeSeedImage(
          imagePath: validFile.path,
          plantType: 'Cabai',
          sampleType: SeedSampleType.benihKering,
        ),
        throwsA(isA<SeedAiException>()),
      );
    },
  );

  test(
    '5. SeedController mengelola kegagalan dan retry serta integrasi read-only ke SOLAINSIGHT & SOLALY tanpa bocor privasi',
    () async {
      final validFile = _createTempImageFileSync(tempDir);
      var shouldFail = true;

      final controller = SeedController(
        aiService: SeedAiService(
          endpointUrl: 'https://worker.test/seed-analyze',
          client: MockClient((_) async {
            if (shouldFail) {
              throw const SocketException('Offline');
            }
            return http.Response(
              jsonEncode({
                'isPhotoSufficient': true,
                'plantType': 'Terong Ungu',
                'sampleType': 'bibit_semai',
                'visualGrade': 'Baik',
                'visualObservations': ['Daun kotiledon hijau segar'],
                'visibleIssues': [],
                'recommendations': ['Siap pindah tanam bertahap'],
                'limitations': ['Tidak menjamin bebas penyakit laten'],
                'disclaimer': SeedAnalysisResult.defaultDisclaimer,
              }),
              200,
            );
          }),
        ),
        clock: () => DateTime(2026, 12, 3, 10, 0),
      );

      await controller.initialize();
      controller.selectCrop(SpaceCropId.terongUngu);
      controller.selectSampleType(SeedSampleType.bibitSemai);

      final failed = await controller.analyzeImage(validFile.path);
      expect(failed, isNotNull);
      expect(failed!.isFailed, isTrue);
      expect(controller.errorMessage, isNotNull);

      shouldFail = false;
      final recovered = await controller.retryRecord(failed);
      expect(recovered, isNotNull);
      expect(recovered!.isCompleted, isTrue);
      expect(recovered.result!.visualGrade, SeedVisualGrade.baik);

      // Integrasi SOLAINSIGHT
      final snapshot = await SolainsightAggregatorService(
        clock: () => DateTime(2026, 12, 3, 10, 5),
      ).loadSnapshot();
      expect(snapshot.seedAnalyses.length, 1);
      expect(snapshot.isCompletelyEmpty, isFalse);
      expect(
        snapshot.activityLog.any(
          (a) => a.module == CultivationActivityModule.solaseed,
        ),
        isTrue,
      );

      // Integrasi SOLALY + Sanitasi Privasi (tidak ada imagePath, base64, EXIF, atau GPS)
      final ctx = await SolalyContextBuilder().buildContext();
      expect(ctx.solaseed.isAvailable, isTrue);
      expect(ctx.solaseed.hasData, isTrue);
      expect(ctx.solaseed.latestPlantType, 'Terong Ungu');
      expect(ctx.solaseed.latestVisualGrade, 'Kondisi Visual Baik');

      final serializedCtx = jsonEncode(ctx.toModuleContextJson());
      expect(serializedCtx.contains('seed_sample.jpg'), isFalse);
      expect(serializedCtx.contains('imagePath'), isFalse);
      expect(serializedCtx.contains('latitude'), isFalse);
      expect(serializedCtx.contains('longitude'), isFalse);

      final solalyReply = const SolalyLocalResponder().respond(
        'Jelaskan hasil SOLASEED saya',
        ctx,
      );
      expect(solalyReply, contains('Terong Ungu'));
      expect(solalyReply, contains('Baik'));
      expect(solalyReply, contains('tidak memastikan daya kecambah'));

      controller.dispose();
    },
  );

  testWidgets(
    '6. SolaseedPage UI (pilih sampel, foto, analisis, gagal+retry, riwayat) & aktivasi dari CultivationPage',
    (tester) async {
      final validFile = _createTempImageFileSync(tempDir);
      final controller = SeedController(
        aiService: SeedAiService(
          endpointUrl: 'https://worker.test/seed-analyze',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'isPhotoSufficient': true,
                'plantType': 'Cabai Merah Besar',
                'sampleType': 'bibit_semai',
                'visualGrade': 'Baik',
                'visualObservations': ['Batang kokoh dan daun segar'],
                'visibleIssues': [],
                'recommendations': ['Pertahankan penyiraman halus'],
                'limitations': ['Tidak mengukur daya kecambah'],
                'disclaimer': SeedAnalysisResult.defaultDisclaimer,
              }),
              200,
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaseedPage(
            controller: controller,
            imagePickerOverride: (_) async => XFile(validFile.path),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('SOLASEED'), findsOneWidget);
      expect(find.text('Panduan Foto Benih / Bibit'), findsOneWidget);
      expect(find.byKey(const Key('solaseed_sample_bibit_semai')), findsNothing);

      final galleryBtn = find.byKey(const Key('solaseed_gallery_button'));
      await tester.scrollUntilVisible(
        galleryBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(galleryBtn);
      await tester.pump();
      await tester.tap(galleryBtn);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }

      final analyzeBtn = find.byKey(const Key('solaseed_analyze_button'));
      await tester.scrollUntilVisible(
        analyzeBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(analyzeBtn);
      await tester.pump();
      await tester.tap(analyzeBtn);
      await tester.pump();
      for (var i = 0; i < 40 && controller.isBusy; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 100));

      expect(controller.errorMessage, isNull);
      expect(controller.activeRecord, isNotNull);
      expect(controller.activeRecord?.result, isNotNull);
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pump();
      final resultCard = find.byKey(const Key('solaseed_result_card'));
      expect(resultCard, findsOneWidget);
      expect(find.textContaining('Batang kokoh dan daun segar'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pump();
      final historyTitle = find.text('Riwayat SOLASEED');
      expect(historyTitle, findsOneWidget);

      // Navigasi dari CultivationPage ke SolaseedPage
      await tester.pumpWidget(const MaterialApp(home: CultivationPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final solaseedTile = find.byKey(const Key('cultivation_stage_solaseed'));
      await tester.scrollUntilVisible(
        solaseedTile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(solaseedTile);
      await tester.pump();
      await tester.tap(solaseedTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SolaseedPage), findsOneWidget);

      controller.dispose();
    },
  );
}
