import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_config.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_analysis_runner.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

Map<String, dynamic> _validWorkerJson({bool isPhotoSufficient = true}) {
  return {
    'isPhotoSufficient': isPhotoSufficient,
    'photoQualityNotes':
        isPhotoSufficient ? <String>[] : <String>['Foto terlalu gelap dan sempit.'],
    'locationSummary': 'Area balkon dengan pencahayaan parsial.',
    'locationPotentials': ['Sirkulasi udara alami baik'],
    'locationConstraints': ['Ruang gerak sempit'],
    'recommendedSystem': {
      'name': 'Rak Pot Bertingkat',
      'category': 'rak_pot',
      'suitabilityReason': 'Praktis dan tidak wajib listrik.',
      'difficultyLevel': 'pemula',
      'spaceUsageNote': 'Susun merapat ke dinding.',
    },
    'alternativeSystems': [
      {
        'name': 'Wick System',
        'reason': 'Minim penyiraman.',
        'tradeOff': 'Perlu wadah cukup besar untuk akar Cabai Rawit.',
      },
    ],
    'suitablePlants': [
      {
        'name': 'Cabai Rawit',
        'reason': 'Adaptif di planter bag.',
        'careNote': 'Letakkan di sisi paling terang.',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Rak galvanis 2 tingkat + planter bag.',
      'items': ['Rak 2 tingkat', 'Planter bag 15L'],
    },
    'growLightNeeds': {
      'isRequired': false,
      'summary': 'Opsional bila cahaya alami cukup.',
      'specifications': <String>[],
      'placementNote': '',
    },
    'electricalNeeds': {
      'isElectricityRequired': false,
      'summary': 'Tidak memerlukan listrik.',
      'requirements': <String>[],
      'safetyNotes': ['Gunakan RCD/ELCB bila menambah listrik.'],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': false,
      'irrigationType': 'Manual',
      'summary': 'Siram manual dengan gembor.',
      'items': ['Gembor 5L'],
    },
    'supportingEquipment': ['Meteran', 'Tatakan drainase'],
    'safetyNotes': [
      'Pastikan kapasitas beban struktur balkon sebelum memasang rak berat.',
    ],
    'installationSteps': ['Ukur ulang area dengan meteran.', 'Pasang rak.'],
    'assumptions': ['Perkiraan ukuran sesuai input pengguna.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

void main() {
  late Directory tempDir;
  late File samplePhoto;

  const sampleInput = GardenPlannerInput(
    locationType: GardenLocationType.balkon,
    estimatedLengthM: 2.5,
    estimatedWidthM: 1.2,
    estimatedHeightM: 2.4,
    lightCondition: GardenLightCondition.parsial,
    powerAvailability: GardenPowerAvailability.tersediaDekat,
    waterAvailability: GardenWaterAvailability.manual,
    desiredPlants: ['Cabai Rawit'],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_garden_ai_test_');
    samplePhoto = File('${tempDir.path}${Platform.pathSeparator}lokasi.jpg');
    await samplePhoto.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 10, 20, 30, 40]);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('GardenAiConfig endpoint resolution', () {
    test('memprioritaskan SOLASPACE_AI_ENDPOINT lalu BASE_URL lalu derivasi /analyze', () {
      expect(
        GardenAiConfig.resolveEndpointUrl(
          explicitEndpoint: 'https://worker.example.dev/garden-analyze',
          sharedBaseUrl: 'https://other.example.dev',
          solacareEndpoint: 'https://care.example.dev/analyze',
        ),
        'https://worker.example.dev/garden-analyze',
      );
      expect(
        GardenAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          sharedBaseUrl: 'https://worker.example.dev/',
        ),
        'https://worker.example.dev/garden-analyze',
      );
      expect(
        GardenAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          solacareEndpoint: 'http://10.0.2.2:8787/analyze',
        ),
        'http://10.0.2.2:8787/garden-analyze',
      );
      expect(GardenAiConfig.requestTimeout, const Duration(seconds: 65));
    });
  });

  group('GardenAiService request, parsing, error, dan timeout', () {
    test('mengirim payload foto Base64 + konteks lokasi ke /garden-analyze dan mem-parse hasil', () async {
      Map<String, dynamic>? capturedPayload;

      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'https://worker.test/garden-analyze');
        capturedPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(_validWorkerJson()),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: client,
      );

      final result = await service.analyzeGardenLocation(
        imagePath: samplePhoto.path,
        input: sampleInput,
      );

      expect(capturedPayload, isNotNull);
      expect(capturedPayload!['mimeType'], 'image/jpeg');
      expect(capturedPayload!['imageBase64'], isNotEmpty);
      expect(capturedPayload!['locationType'], 'balkon');
      expect(capturedPayload!['estimatedLengthM'], 2.5);
      expect(capturedPayload!['estimatedWidthM'], 1.2);
      expect(capturedPayload!['estimatedHeightM'], 2.4);
      expect(capturedPayload!['desiredPlants'], ['Cabai Rawit']);

      expect(result.isPhotoSufficient, isTrue);
      expect(result.recommendedSystem.name, 'Rak Pot Bertingkat');
      expect(result.dimensionDisclaimer, kGardenDimensionDisclaimer);
    });

    test('menolak ukuran foto melebihi batas 4 MB sebelum request dikirim', () async {
      final largeFile = File('${tempDir.path}${Platform.pathSeparator}large.jpg');
      await largeFile.writeAsBytes(
        List<int>.filled(GardenAiConfig.maxImageBytes + 1, 1),
      );

      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      });

      final service = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: client,
      );

      await expectLater(
        () => service.analyzeGardenLocation(
          imagePath: largeFile.path,
          input: sampleInput,
        ),
        throwsA(
          isA<GardenAiException>().having(
            (e) => e.message,
            'message',
            contains('4 MB'),
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('menangani HTTP error (400, 429, 503, 504), JSON rusak, dan timeout', () async {
      for (final status in [400, 429, 503, 504]) {
        final service = GardenAiService(
          endpointUrl: 'https://worker.test/garden-analyze',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'error': 'Server error $status'}),
              status,
            ),
          ),
        );
        await expectLater(
          () => service.analyzeGardenLocation(
            imagePath: samplePhoto.path,
            input: sampleInput,
          ),
          throwsA(
            isA<GardenAiException>().having(
              (e) => e.message,
              'message',
              contains('Server error $status'),
            ),
          ),
        );
      }

      // JSON tidak valid
      final badJsonService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: MockClient((_) async => http.Response('not-json', 200)),
      );
      await expectLater(
        () => badJsonService.analyzeGardenLocation(
          imagePath: samplePhoto.path,
          input: sampleInput,
        ),
        throwsA(isA<GardenAiException>()),
      );

      // Timeout
      final timeoutService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        requestTimeout: const Duration(milliseconds: 30),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        () => timeoutService.analyzeGardenLocation(
          imagePath: samplePhoto.path,
          input: sampleInput,
        ),
        throwsA(
          isA<GardenAiException>().having(
            (e) => e.message,
            'message',
            contains('Waktu tunggu'),
          ),
        ),
      );
    });

    test('membatalkan HTTP request aktif saat timeout tanpa menutup client eksternal', () async {
      final spyClient = _AbortSpyClient();
      final service = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        requestTimeout: const Duration(milliseconds: 30),
        client: spyClient,
      );

      await expectLater(
        () => service.analyzeGardenLocation(
          imagePath: samplePhoto.path,
          input: sampleInput,
        ),
        throwsA(
          isA<GardenAiException>().having(
            (e) => e.message,
            'message',
            contains('Waktu tunggu'),
          ),
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(spyClient.sawAbortableRequest, isTrue);
      expect(spyClient.abortTriggered, isTrue);
      expect(spyClient.clientClosed, isFalse);
    });
  });

  group('GardenAnalysisRunner recovery & retry', () {
    test('memulihkan record Sedang Dianalisis yang terhenti saat startup', () async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final interrupted = GardenPlanRecord(
        id: 'interrupted-1',
        title: 'Kebun Terhenti',
        imagePath: samplePhoto.path,
        createdAt: DateTime(2026, 12, 1),
        input: sampleInput,
        analysisStatus: GardenAnalysisStatus.analyzing,
      );
      await storage.addRecord(interrupted);

      final runner = GardenAnalysisRunner(
        aiService: GardenAiService(
          endpointUrl: 'https://worker.test/garden-analyze',
          client: MockClient((_) async => http.Response('{}', 200)),
        ),
        storageService: storage,
      );

      final recovered = await runner.loadRecords(recoverInterrupted: true);
      expect(recovered.first.analysisStatus, GardenAnalysisStatus.failed);
      expect(recovered.first.errorMessage, GardenAnalysisRunner.interruptedMessage);
    });

    test('menyimpan status Foto Kurang Jelas ketika isPhotoSufficient=false', () async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final draft = GardenPlanRecord(
        id: 'photo-low',
        title: 'Kebun Gelap',
        imagePath: samplePhoto.path,
        createdAt: DateTime(2026, 12, 1),
        input: sampleInput,
        analysisStatus: GardenAnalysisStatus.analyzing,
      );
      await storage.addRecord(draft);

      final runner = GardenAnalysisRunner(
        aiService: GardenAiService(
          endpointUrl: 'https://worker.test/garden-analyze',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode(_validWorkerJson(isPhotoSufficient: false)),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        ),
        storageService: storage,
      );

      final outcome = await runner.runOnExistingRecord(draft);
      expect(outcome.isSuccess, isTrue);
      expect(
        outcome.record.analysisStatus,
        GardenAnalysisStatus.photoInsufficient,
      );
      expect(outcome.record.result!.isPhotoSufficient, isFalse);
    });
  });
}

class _AbortSpyClient extends http.BaseClient {
  bool sawAbortableRequest = false;
  bool abortTriggered = false;
  bool clientClosed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request case final http.Abortable abortable) {
      sawAbortableRequest = true;
      abortable.abortTrigger?.then((_) {
        abortTriggered = true;
      });
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return http.StreamedResponse(const Stream.empty(), 200);
  }

  @override
  void close() {
    clientClosed = true;
    super.close();
  }
}
