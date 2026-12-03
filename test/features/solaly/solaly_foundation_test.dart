import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_config.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_service.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaly/services/solaly_controller.dart';
import 'package:solaterra/features/solaly/services/solaly_local_responder.dart';
import 'package:solaterra/features/solaly/services/solaly_storage_service.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

Future<void> _seedRichModuleData(SharedPreferences prefs) async {
  // 1. SOLAGROW
  await prefs.setString(
    SolainsightAggregatorService.solagrowStorageKey,
    jsonEncode([
      {
        'name': 'Cabai Merah A',
        'plantingDate': '2026-11-01T08:00:00.000',
        'height': 42.5,
        'note': 'Subur',
        'history': [
          {
            'recordedAt': '2026-11-15T08:00:00.000',
            'previousHeight': 28.0,
            'newHeight': 42.5,
            'note': 'Tumbuh baik',
          },
        ],
      },
    ]),
  );

  // 2. SOLAHARVEST
  await prefs.setString(
    SolainsightAggregatorService.solaharvestStorageKey,
    jsonEncode([
      {
        'plantName': 'Cabai Merah A',
        'weight': 2.5,
        'harvestDate': '2026-12-01T09:00:00.000',
      },
    ]),
  );

  // 3. SOLASOIL
  final soil = SoilAnalysisRecord(
    id: 'soil_1',
    cropId: SpaceCropId.cabaiMerahBesar,
    input: const SoilInput(
      cropId: SpaceCropId.cabaiMerahBesar,
      soilPh: 6.3,
      soilMoisturePercent: 68.0,
      soilTexture: SoilTexture.lempungGembur,
    ),
    suitabilityScore: 86,
    suitabilityLevel: SoilSuitabilityLevel.sangatSesuai,
    supportingFactors: const ['pH 6.3 ideal'],
    limitingFactors: const ['Drainase perlu dijaga saat hujan lebat'],
    recommendations: const ['Pertahankan mulsa organik'],
    completeness: SoilDataCompleteness.lengkap,
    hasIncompleteData: false,
    analyzedAt: DateTime(2026, 12, 1, 10, 0),
  );
  await prefs.setString(
    SoilStorageService.storageKey,
    jsonEncode([soil.toJson()]),
  );

  // 4. SOLACARE (memiliki imagePath sensitif yang wajib tidak bocor)
  final care = CareRecord(
    id: 'care_1',
    plantType: 'Tomat',
    imagePath: '/storage/emulated/0/DCIM/secret_leaf_photo.jpg',
    createdAt: DateTime(2026, 12, 1, 11, 0),
    analysisStatus: 'Selesai',
    analysisResult: const CareAnalysisResult(
      conditionName: 'Bercak Daun Awal',
      confidenceLevel: 'sedang',
      isUncertain: false,
      visibleSymptoms: ['Bercak coklat pada daun bawah'],
      treatments: ['Pangkas daun terinfeksi'],
      preventions: ['Hindari siram daun sore hari'],
      disclaimer: 'Indikatif awal',
    ),
  );
  await prefs.setString('solacare_records', jsonEncode([care.toJson()]));

  // 5. SOLACLIMATE
  final weather = WeatherHistoryEntry(
    dateKey: '2026-12-02',
    date: DateTime(2026, 12, 2),
    locationLabel: 'Kota Bandung, Jawa Barat',
    temperatureC: 25.4,
    humidityPercent: 78,
    precipitationMm: 0.0,
    precipitationProbabilityPercent: 20,
    windSpeedKmh: 9.2,
    weatherCode: 2,
    conditionLabel: 'Berawan Sebagian',
    recordedAt: DateTime(2026, 12, 2, 10, 0),
    dataSource: 'Open-Meteo (Data Aktual)',
  );
  await prefs.setString(
    ClimateHistoryService.storageKey,
    jsonEncode([weather.toJson()]),
  );

  // 6. SOLASPACE Manual
  final manualPlan = SpacePlanRecord(
    id: 'space_1',
    title: 'Bedengan Cabai Timur',
    cropId: SpaceCropId.cabaiMerahBesar,
    method: SpaceCultivationMethod.bedengan,
    dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 200),
    createdAt: DateTime(2026, 12, 1, 8, 0),
    lifecycleStatus: SpacePlanLifecycleStatus.active,
    result: const SpacePlanResult(
      totalAreaSqm: 8.0,
      effectiveAreaSqm: 6.4,
      effectiveLengthCm: 400,
      effectiveWidthCm: 160,
      estimatedPlantCapacity: 24,
    ),
  );
  await prefs.setString(
    'solaspace_plan_records',
    jsonEncode([manualPlan.toJson()]),
  );

  // 7. SOLASPACE AI Garden (1 berhasil + 3 gagal, memiliki imagePath sensitif)
  final aiOk = GardenPlanRecord(
    id: 'g_ok',
    title: 'Teras Depan AI',
    imagePath: '/data/user/0/app_flutter/private_garden_base64_path.jpg',
    createdAt: DateTime(2026, 12, 2, 9, 4),
    input: const GardenPlannerInput(),
    analysisStatus: GardenAnalysisStatus.completed,
    result: GardenAnalysisResult.fromJson({
      'recommendedSystem': {
        'name': 'Rak Vertikal Polibag',
        'category': 'Vertical',
        'suitabilityReason': 'Hemat tempat',
        'difficultyLevel': 'Mudah',
        'spaceUsageNote': 'Optimal di teras',
      },
      'suitablePlants': [
        {'name': 'Cabai Rawit', 'reason': 'Cocok', 'careNote': 'Cukup sinar'},
      ],
    }),
  );
  final aiFailed = [
    for (var i = 1; i <= 3; i++)
      GardenPlanRecord(
        id: 'g_fail_$i',
        title: 'Gagal $i',
        imagePath: '/private/fail_$i.jpg',
        createdAt: DateTime(2026, 12, 2, 9, i),
        input: const GardenPlannerInput(),
        analysisStatus: GardenAnalysisStatus.failed,
      ),
  ];
  await prefs.setString(
    GardenStorageService.storageKey,
    jsonEncode([aiOk.toJson(), ...aiFailed.map((e) => e.toJson())]),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('1. Model pesan dan parsing JSON defensif terhadap entri rusak', () {
    final now = DateTime(2026, 12, 2, 12, 30);
    final msg = SolalyMessage(
      id: 'm1',
      role: SolalyMessageRole.assistant,
      text: 'Gunakan mulsa organik untuk menjaga kelembapan.',
      timestamp: now,
      source: SolalyAnswerSource.gemini,
    );

    final roundTrip = SolalyMessage.fromJson(msg.toJson());
    expect(roundTrip, isNotNull);
    expect(roundTrip!.id, 'm1');
    expect(roundTrip.role, SolalyMessageRole.assistant);
    expect(roundTrip.source, SolalyAnswerSource.gemini);
    expect(roundTrip.text, msg.text);

    expect(SolalyMessage.fromJson(null), isNull);
    expect(SolalyMessage.fromJson({'role': 'unknown', 'text': 'hi'}), isNull);
    expect(
      SolalyMessage.fromJson({
        'role': 'user',
        'text': '   ',
        'timestamp': now.toIso8601String(),
      }),
      isNull,
    );
  });

  test(
    '2. Penyimpanan, pemuatan, pembatasan kapasitas, dan penghapusan riwayat',
    () async {
      const storage = SolalyStorageService();
      expect(await storage.loadMessages(), isEmpty);

      final many = List.generate(
        60,
        (i) => SolalyMessage(
          id: 'id_$i',
          role: i.isEven
              ? SolalyMessageRole.user
              : SolalyMessageRole.assistant,
          text: 'Pesan ke-$i',
          timestamp: DateTime(2026, 12, 2, 10, i % 60),
          source: i.isEven
              ? SolalyAnswerSource.userInput
              : SolalyAnswerSource.localAssistant,
        ),
      );

      final saved = await storage.saveMessages(many);
      expect(saved.length, SolalyStorageService.maxStoredMessages);
      expect(saved.first.id, 'id_10');

      final loaded = await storage.loadMessages();
      expect(loaded.length, SolalyStorageService.maxStoredMessages);
      expect(loaded.last.id, 'id_59');

      // Uji ketahanan terhadap JSON korup.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(SolalyStorageService.storageKey, '{rusak');
      expect(await storage.loadMessages(), isEmpty);

      await storage.saveMessages([many.first]);
      expect((await storage.loadMessages()).length, 1);
      await storage.clearMessages();
      expect(await storage.loadMessages(), isEmpty);
    },
  );

  test(
    '3. Context builder saat data seluruh modul kosong dan SOLASEED belum tersedia',
    () async {
      final builder = SolalyContextBuilder(
        aggregatorService: SolainsightAggregatorService(
          clock: () => DateTime(2026, 12, 2, 12, 0),
        ),
      );
      final ctx = await builder.buildContext();

      expect(ctx.isCompletelyEmpty, isTrue);
      expect(ctx.toModuleContextJson(), isNull);
      expect(ctx.solaseed.isAvailable, isTrue);
      expect(ctx.solaseed.hasData, isFalse);
      expect(ctx.solaspaceAiGarden.successfulCount, 0);
    },
  );

  test(
    '4, 5, 6. Context builder saat modul terisi, sanitasi privasi, dan konsistensi AI Garden',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await _seedRichModuleData(prefs);

      final builder = SolalyContextBuilder(
        aggregatorService: SolainsightAggregatorService(
          clock: () => DateTime(2026, 12, 2, 12, 0),
        ),
      );
      final ctx = await builder.buildContext();

      expect(ctx.isCompletelyEmpty, isFalse);
      expect(ctx.solagrow.monitoredPlantCount, 1);
      expect(ctx.solaharvest.totalHarvestKg, 2.5);
      expect(ctx.solasoil.latestScore, 86);
      expect(ctx.solasoil.latestPh, 6.3);
      expect(ctx.solacare.latestConditionName, 'Bercak Daun Awal');
      expect(ctx.solaclimate.latestLocationLabel, 'Kota Bandung, Jawa Barat');
      expect(ctx.solaspaceManual.activeCount, 1);

      // Konsistensi hitungan AI Garden dengan DashboardSnapshot (1 berhasil, 3 gagal, 4 total)
      expect(ctx.solaspaceAiGarden.successfulCount, 1);
      expect(ctx.solaspaceAiGarden.failedCount, 3);
      expect(ctx.solaspaceAiGarden.totalRecordCount, 4);

      // Sanitasi privasi: tidak ada imagePath, latitude/longitude, atau base64
      final serialized = jsonEncode(ctx.toModuleContextJson());
      expect(serialized.contains('secret_leaf_photo.jpg'), isFalse);
      expect(serialized.contains('private_garden_base64_path.jpg'), isFalse);
      expect(serialized.contains('imagePath'), isFalse);
      expect(serialized.contains('latitude'), isFalse);
      expect(serialized.contains('longitude'), isFalse);
    },
  );

  test(
    '7. Local responder jujur saat data kosong dan memanfaatkan data aktual saat terisi',
    () async {
      const responder = SolalyLocalResponder();

      final emptyReply = responder.respond(
        'Jelaskan hasil SOLASOIL saya',
        SolalyContext.empty(),
      );
      expect(emptyReply, contains('Belum ada catatan analisis'));

      final seedReply = responder.respond(
        'Cek hasil SOLASEED saya',
        SolalyContext.empty(),
      );
      expect(seedReply, contains('Belum ada riwayat analisis'));
      expect(seedReply, contains('daya kecambah'));

      final prefs = await SharedPreferences.getInstance();
      await _seedRichModuleData(prefs);
      final ctx = await SolalyContextBuilder().buildContext();

      final soilReply = responder.respond('Bagaimana hasil SOLASOIL?', ctx);
      expect(soilReply, contains('86/100'));
      expect(soilReply, contains('6.3'));

      final careReply = responder.respond('Cek hasil SOLACARE terbaru', ctx);
      expect(careReply, contains('Bercak Daun Awal'));
      expect(careReply, contains('bukan diagnosis pasti'));

      final spaceReply = responder.respond('Ringkasan kebun AI Garden', ctx);
      expect(spaceReply, contains('1** rencana berhasil (3 gagal analisis)'));

      final cropReply = responder.respond('Panduan perawatan Kentang', ctx);
      expect(cropReply, contains('Kentang Konsumsi'));
    },
  );

  test(
    '8. AI service dengan mock HTTP sukses mengirim payload sesuai kontrak Tahap 1',
    () async {
      late Map<String, dynamic> sentBody;
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'https://worker.test/solaly-chat');
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'reply': 'Kondisi tanah pH 6.3 sudah sesuai untuk Cabai.',
            'model': 'gemini-3.8-flash',
            'usedFallback': false,
            'hasModuleContext': true,
            'processedHistoryCount': 2,
            'historyTruncated': false,
          }),
          200,
        );
      });

      final service = SolalyAiService(
        endpointUrl: 'https://worker.test/solaly-chat',
        client: client,
      );

      final prefs = await SharedPreferences.getInstance();
      await _seedRichModuleData(prefs);
      final ctx = await SolalyContextBuilder().buildContext();

      final history = List.generate(
        12,
        (i) => SolalyMessage(
          id: 'h$i',
          role: i.isEven
              ? SolalyMessageRole.user
              : SolalyMessageRole.assistant,
          text: 'Turn $i',
          timestamp: DateTime(2026, 12, 2, 9, i),
          source: SolalyAnswerSource.userInput,
        ),
      );

      final res = await service.sendQuestion(
        message: 'Apakah pH tanah saya bagus?',
        history: history,
        context: ctx,
      );

      expect(res.reply, contains('pH 6.3'));
      expect(res.model, 'gemini-3.8-flash');
      expect((sentBody['history'] as List).length, SolalyAiConfig.maxHistoryItems);
      expect(sentBody['moduleContext'], isA<Map>());
    },
  );

  test(
    '9. AI service menangani timeout, jaringan gagal, dan HTTP error dengan aman',
    () async {
      final timeoutClient = MockClient((_) async {
        throw TimeoutException('timeout');
      });
      final timeoutService = SolalyAiService(
        endpointUrl: 'https://worker.test/solaly-chat',
        client: timeoutClient,
      );
      await expectLater(
        timeoutService.sendQuestion(
          message: 'Halo',
          context: SolalyContext.empty(),
        ),
        throwsA(isA<SolalyAiException>()),
      );

      final socketClient = MockClient((_) async {
        throw const SocketException('No internet');
      });
      final socketService = SolalyAiService(
        endpointUrl: 'https://worker.test/solaly-chat',
        client: socketClient,
      );
      await expectLater(
        socketService.sendQuestion(
          message: 'Halo',
          context: SolalyContext.empty(),
        ),
        throwsA(isA<SolalyAiException>()),
      );

      final errClient = MockClient(
        (_) async => http.Response(
          jsonEncode({'error': 'Layanan AI sedang sibuk.'}),
          503,
        ),
      );
      final errService = SolalyAiService(
        endpointUrl: 'https://worker.test/solaly-chat',
        client: errClient,
      );
      await expectLater(
        errService.sendQuestion(
          message: 'Halo',
          context: SolalyContext.empty(),
        ),
        throwsA(
          predicate<SolalyAiException>(
            (e) => e.message == 'Layanan AI sedang sibuk.',
          ),
        ),
      );
    },
  );

  test(
    '10 & 11. Controller memakai AI lalu fallback lokal saat gagal, dan hapus riwayat tidak menghapus data modul lain',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await _seedRichModuleData(prefs);

      final keysBefore = prefs.getKeys().toList()..sort();
      final valuesBefore = {for (final k in keysBefore) k: prefs.get(k)};

      // Skenario A: AI sukses
      final okClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'reply': 'Jawaban Gemini sesuai data Anda.',
            'model': 'gemini-3.8-flash',
            'usedFallback': false,
            'hasModuleContext': true,
            'processedHistoryCount': 0,
            'historyTruncated': false,
          }),
          200,
        ),
      );
      final okController = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: okClient,
        ),
        clock: () => DateTime(2026, 12, 2, 14, 0),
      );

      await okController.initialize();
      await okController.sendMessage('Ringkasan SOLASOIL saya');

      expect(okController.messages.length, 2);
      expect(okController.messages.last.source, SolalyAnswerSource.gemini);
      expect(okController.messages.last.isFallbackFromError, isFalse);
      expect(okController.errorMessage, isNull);

      // Skenario B: AI gagal -> Controller otomatis fallback ke Asisten Lokal
      final failClient = MockClient(
        (_) async => throw const SocketException('Offline'),
      );
      final failController = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: failClient,
        ),
        clock: () => DateTime(2026, 12, 2, 14, 5),
      );

      await failController.initialize();
      await failController.sendMessage('Bagaimana hasil panen saya?');

      expect(failController.messages.length, 4);
      expect(
        failController.messages.last.source,
        SolalyAnswerSource.localAssistant,
      );
      expect(failController.messages.last.isFallbackFromError, isTrue);
      expect(failController.messages.last.text, contains('2.50 kg'));
      expect(failController.errorMessage, isNotNull);

      // Hapus riwayat hanya menghapus key SOLALY; data modul lain tetap utuh persis
      await failController.clearHistory();
      expect(failController.messages, isEmpty);

      for (final k in keysBefore) {
        expect(prefs.get(k), valuesBefore[k]);
      }

      okController.dispose();
      failController.dispose();
    },
  );

  test(
    'SolalyAiConfig resolves endpoint priority & SolalyController ignores late async after dispose',
    () async {
      expect(
        SolalyAiConfig.resolveEndpointUrl(
          explicitEndpoint: 'https://custom.worker/solaly-chat',
          sharedBaseUrl: 'https://base.worker',
        ),
        'https://custom.worker/solaly-chat',
      );
      expect(
        SolalyAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          sharedBaseUrl: 'https://base.worker/',
        ),
        'https://base.worker/solaly-chat',
      );
      expect(
        SolalyAiConfig.resolveEndpointUrl(
          explicitEndpoint: '',
          solacareEndpoint: 'https://worker.dev/analyze',
        ),
        'https://worker.dev/solaly-chat',
      );

      final completer = Completer<http.Response>();
      final controller = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: MockClient((_) => completer.future),
        ),
      );
      await controller.initialize();
      var notifyAfterDispose = 0;
      controller.addListener(() {
        notifyAfterDispose++;
      });

      final future = controller.sendMessage('Halo');
      controller.dispose();
      final countAtDispose = notifyAfterDispose;

      completer.complete(
        http.Response(
          jsonEncode({'reply': 'Terlambat'}),
          200,
        ),
      );
      await future;
      expect(notifyAfterDispose, countAtDispose);
    },
  );
}
