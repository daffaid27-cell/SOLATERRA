// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/profile/pages/profile_page.dart';
import 'package:solaterra/features/profile/services/user_profile_service.dart';
import 'package:solaterra/features/solaclimate/pages/solaclimate_page.dart';
import 'package:solaterra/features/solaclimate/services/climate_controller.dart';
import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/pages/solafarm_page.dart';
import 'package:solaterra/features/solafarm/services/solafarm_controller.dart';
import 'package:solaterra/features/solafarm/widgets/solafarm_scene_widget.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_realistic_plant_widget.dart';
import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_service.dart';
import 'package:solaterra/features/solaly/services/solaly_controller.dart';
import 'package:solaterra/features/solaly/services/solaly_local_responder.dart';
import 'package:solaterra/features/solaly/services/solaly_topic_guard.dart';
import 'package:solaterra/features/solaly/services/solaly_voice_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

class _FakeSolalyVoiceService implements SolalyVoiceService {
  bool _listening = false;
  void Function(String transcript, bool isFinal)? _onResult;
  VoidCallback? _onDone;

  @override
  bool get isListening => _listening;

  @override
  Future<SolalyVoiceResult> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(String errorMessage) onError,
    required VoidCallback onStatusDone,
  }) async {
    _listening = true;
    _onResult = onResult;
    _onDone = onStatusDone;
    return const SolalyVoiceResult(available: true);
  }

  void emitTranscript(String text, {bool isFinal = false}) {
    _onResult?.call(text, isFinal);
    if (isFinal) {
      _listening = false;
    }
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
    _onDone?.call();
  }

  @override
  Future<void> cancelListening() async {
    _listening = false;
  }
}

class _FakeGeminiAiService extends SolalyAiService {
  final List<String> receivedMessages = [];

  _FakeGeminiAiService() : super(endpointUrl: 'http://127.0.0.1:8787/solaly-chat');

  @override
  Future<SolalyAiReply> sendQuestion({
    required String message,
    List<SolalyMessage> history = const [],
    required SolalyContext context,
  }) async {
    receivedMessages.add(message);
    return SolalyAiReply(
      reply:
          'Panduan perawatan cabai dari Gemini: jaga drainase dan pemupukan seimbang.',
      model: 'gemini-3.5-flash-lite',
      usedFallback: false,
      hasModuleContext: false,
      processedHistoryCount: history.length,
      historyTruncated: false,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1-4. SOLAFARM: Auto-read, Quiz Retry Anti-Farming, & 6 Animations', () {
    testWidgets('1. Materi otomatis Sudah Dibaca setelah selesai dibaca & persisten', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: SolaFarmPage()));
      await tester.pumpAndSettle();

      // Buka tab Learn
      await tester.tap(find.byKey(const Key('solafarm_tab_1')));
      await tester.pumpAndSettle();

      final topic = SolaFarmCatalog.educationTopics.first;
      expect(find.text('Belum Dibaca'), findsWidgets);

      // Buka materi lalu langsung tutup -> TIDAK boleh otomatis menjadi Sudah Dibaca
      await tester.tap(find.byKey(Key('solafarm_read_${topic.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solafarm_reader_close')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(Key('solafarm_read_status_${topic.id}')),
          matching: find.text('Belum Dibaca'),
        ),
        findsOneWidget,
      );

      // Buka lagi dan baca seluruh poin kunci -> otomatis berubah jadi Sudah Dibaca
      await tester.tap(find.byKey(Key('solafarm_read_${topic.id}')));
      await tester.pumpAndSettle();
      final readerList = find.byKey(Key('solafarm_reader_scroll_${topic.id}'));
      for (var i = 0; i < topic.keyPoints.length; i++) {
        final pointFinder = find.byKey(Key('solafarm_reader_point_${topic.id}_$i'));
        await tester.dragUntilVisible(
          pointFinder,
          readerList,
          const Offset(0, -120),
        );
        await tester.pumpAndSettle();
        await tester.tap(pointFinder);
        await tester.pumpAndSettle();
      }
      expect(
        find.descendant(
          of: find.byKey(Key('solafarm_reader_status_${topic.id}')),
          matching: find.text('Sudah Dibaca'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('solafarm_reader_close')));
      await tester.pumpAndSettle();

      // Verifikasi persistensi setelah membuka ulang controller baru
      final reloaded = SolaFarmController();
      await reloaded.initialize();
      expect(reloaded.state.readTopicIds.contains(topic.id), isTrue);
      reloaded.dispose();
    });

    testWidgets('2-3. Kuis dapat diulang setelah salah & reward tidak bisa di-farming', (
      tester,
    ) async {
      final controller = SolaFarmController();
      await controller.initialize();
      final topic = SolaFarmCatalog.educationTopics.first;
      final quiz = topic.quiz;
      final wrongIdx = (quiz.correctIndex + 1) % quiz.options.length;

      final startXp = controller.state.xp;
      final startWater = controller.state.waterPoints;
      final startCoins = controller.state.solaCoins;

      // Jawaban salah: 0 reward, riwayat percobaan bertambah, jawaban benar ditampilkan
      final wrongFb = await controller.submitQuizAnswer(
        quiz: quiz,
        selectedIndex: wrongIdx,
      );
      expect(wrongFb.success, isFalse);
      expect(wrongFb.rewardGranted, isFalse);
      expect(wrongFb.correctOptionText, quiz.options[quiz.correctIndex]);
      expect(controller.state.xp, startXp);
      expect(controller.state.waterPoints, startWater);
      expect(controller.state.solaCoins, startCoins);
      expect(controller.state.quizAttemptCounts[quiz.id], 1);

      // Ulangi dengan jawaban benar -> reward diberikan 1x
      final rightFb = await controller.submitQuizAnswer(
        quiz: quiz,
        selectedIndex: quiz.correctIndex,
      );
      expect(rightFb.success, isTrue);
      expect(rightFb.rewardGranted, isTrue);
      expect(controller.state.xp, startXp + quiz.rewardXp);
      expect(controller.state.quizAttemptCounts[quiz.id], 2);

      // Jawab benar lagi -> anti-farming: tidak ada reward tambahan
      final xpAfterFirstWin = controller.state.xp;
      final repeatFb = await controller.submitQuizAnswer(
        quiz: quiz,
        selectedIndex: quiz.correctIndex,
      );
      expect(repeatFb.success, isTrue);
      expect(repeatFb.rewardGranted, isFalse);
      expect(controller.state.xp, xpAfterFirstWin);
      expect(controller.state.quizAttemptCounts[quiz.id], 3);

      controller.dispose();
    });

    testWidgets('4. Animasi 6 aktivitas SOLAFARM merender efek visual tanpa error', (
      tester,
    ) async {
      final dummyPlant = FarmActivePlant(
        instanceId: 'plant_1',
        seedId: FarmSeedId.cabai,
        stage: FarmGrowthStage.mature,
        plantedAt: DateTime(2026, 12, 1),
        hasWeeds: true,
      );

      var rev = 0;
      for (final effect in FarmVisualEffectType.values) {
        rev++;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SolaFarmSceneWidget(
                plant: dummyPlant,
                activeEffect: effect,
                effectRevision: rev,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byKey(Key('solafarm_effect_canvas_${effect.name}')), findsOneWidget);
        expect(find.byKey(Key('solafarm_effect_pill_${effect.name}')), findsOneWidget);
        await tester.pumpAndSettle();
      }
    });
  });

  group('5-6. Profil: Edit, Validasi, Simpan, & Persistensi', () {
    testWidgets('Edit profil, validasi nama kosong, simpan, dan muat ulang', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
      await tester.pumpAndSettle();

      // Buka form edit
      await tester.tap(find.byKey(const Key('profile_edit_button')));
      await tester.pumpAndSettle();

      // Validasi gagal saat nama kosong
      final scrollFinder = find.byKey(const Key('profile_scroll_view'));
      await tester.dragUntilVisible(
        find.byKey(const Key('profile_save_button')),
        scrollFinder,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('profile_name_field')),
        scrollFinder,
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nama pengguna wajib diisi.'), findsOneWidget);

      // Isi form lengkap
      await tester.enterText(
        find.byKey(const Key('profile_name_field')),
        'Siti Rahma',
      );
      await tester.dragUntilVisible(
        find.byKey(const Key('profile_location_field')),
        scrollFinder,
        const Offset(0, -120),
      );
      await tester.enterText(
        find.byKey(const Key('profile_location_field')),
        'Lembang, Bandung Barat',
      );
      await tester.dragUntilVisible(
        find.byKey(const Key('profile_focus_field')),
        scrollFinder,
        const Offset(0, -120),
      );
      await tester.enterText(
        find.byKey(const Key('profile_focus_field')),
        'Cabai Merah & Tomat',
      );
      await tester.dragUntilVisible(
        find.byKey(const Key('profile_save_button')),
        scrollFinder,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Siti Rahma'), findsOneWidget);
      expect(find.textContaining('Lembang, Bandung Barat'), findsOneWidget);

      // Simulasi buka ulang halaman Profil (instance baru)
      await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
      await tester.pumpAndSettle();
      expect(find.text('Siti Rahma'), findsOneWidget);
      expect(find.text('Cabai Merah & Tomat'), findsOneWidget);

      // Verifikasi langsung via service
      final saved = await const UserProfileService().loadProfile();
      expect(saved.displayName, 'Siti Rahma');
      expect(saved.location, 'Lembang, Bandung Barat');
    });
  });

  group('7-8. SOLAGROW: Visualisasi 3D Proporsional & 7 Komoditas', () {
    test('7. Skala tinggi 5 cm -> 10 cm -> 20 cm meningkat proporsional & tidak mengarang tinggi kosong', () {
      final unmeasured = SolagrowGrowthVisualMetrics.compute(
        SpaceCropId.cabaiMerahBesar,
        null,
      );
      expect(unmeasured.isMeasured, isFalse);
      expect(unmeasured.stageLabel, 'Belum diukur');

      final h5 = SolagrowGrowthVisualMetrics.compute(
        SpaceCropId.cabaiMerahBesar,
        5,
      );
      final h10 = SolagrowGrowthVisualMetrics.compute(
        SpaceCropId.cabaiMerahBesar,
        10,
      );
      final h20 = SolagrowGrowthVisualMetrics.compute(
        SpaceCropId.cabaiMerahBesar,
        20,
      );

      expect(h5.stemHeightRatio, lessThan(h10.stemHeightRatio));
      expect(h10.stemHeightRatio, lessThan(h20.stemHeightRatio));
      expect(h5.leafPairs, lessThan(h10.leafPairs));
      expect(h10.leafPairs, lessThan(h20.leafPairs));
      expect(h20.branchLevel, greaterThan(h5.branchLevel));
    });

    testWidgets('8. Seluruh 7 komoditas utama merender visualisasi 3D tanpa error', (
      tester,
    ) async {
      for (final crop in SpaceCropId.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SolagrowRealisticPlantWidget(cropId: crop, heightCm: 20),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(Key('solagrow_3d_stage_${crop.name}')), findsOneWidget);
        expect(find.text('20 cm'), findsOneWidget);
      }
    });
  });

  group('9. SOLACLIMATE: Input Manual, Validasi, Analisis, & Riwayat', () {
    testWidgets('Input pengamatan manual tersimpan, menghasilkan rekomendasi, dan bedakan sumber data', (
      tester,
    ) async {
      final controller = ClimateController();
      await controller.saveManualObservation(
        locationLabel: 'Lembang, Bandung Barat',
        temperatureC: 26.5,
        humidityPercent: 84,
        rainfallMm: 8.0,
        windSpeedKmh: 12.0,
        cropId: SpaceCropId.tomatIndeterminate,
      );

      expect(controller.weatherData, isNotNull);
      expect(controller.weatherData!.dataSource, 'Input Manual Pengguna');
      expect(controller.selectedCrop, SpaceCropId.tomatIndeterminate);
      expect(controller.insights.isAvailable, isTrue);
      expect(controller.insights.recommendations, isNotEmpty);
      expect(controller.historyEntries.length, 1);

      // Tambah pengamatan manual kedua di kota lain pada hari yang sama -> tidak bertabrakan
      await controller.saveManualObservation(
        locationLabel: 'Batu, Malang',
        temperatureC: 22.0,
        humidityPercent: 75,
        rainfallMm: 0.0,
        windSpeedKmh: 10.0,
      );
      expect(controller.historyEntries.length, 2);
      final secondEntry = controller.historyEntries.last;
      controller.selectHistoryDateKey(secondEntry.uniqueKey);
      expect(controller.selectedHistoryEntry?.locationLabel, secondEntry.locationLabel);

      // Verifikasi UI SolaclimatePage dengan form manual
      await tester.pumpWidget(
        MaterialApp(home: SolaclimatePage(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('solaclimate_open_manual_observation_btn')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Input Manual Pengguna'),
        findsWidgets,
      );

      controller.dispose();
    });
  });

  group('10-13. SOLALY: Voice Note & Pembatasan Topik (Gemini & Lokal)', () {
    testWidgets('10. Voice Note dapat direkam, ditranskripsikan, diedit, dan dikirim', (
      tester,
    ) async {
      final fakeVoice = _FakeSolalyVoiceService();
      final fakeAi = _FakeGeminiAiService();
      final controller = SolalyController(aiService: fakeAi);

      await tester.pumpWidget(
        MaterialApp(
          home: SolalyPage(
            controller: controller,
            voiceService: fakeVoice,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mulai rekam suara
      await tester.tap(find.byKey(const Key('solaly_mic_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solaly_recording_indicator')), findsOneWidget);

      // Simulasi hasil transkripsi masuk
      fakeVoice.emitTranscript('Bagaimana perawatan cabai rawit', isFinal: true);
      await tester.pumpAndSettle();

      // Transkripsi TIDAK dikirim otomatis — tampil banner review agar pengguna bisa edit
      expect(fakeAi.receivedMessages, isEmpty);
      expect(find.byKey(const Key('solaly_voice_review_banner')), findsOneWidget);

      // Pengguna mengedit teks transkripsi lalu menekan Kirim
      await tester.enterText(
        find.byKey(const Key('solaly_input_field')),
        'Bagaimana perawatan cabai rawit saat hujan?',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaly_send_button')));
      await tester.pumpAndSettle();

      expect(fakeAi.receivedMessages, [
        'Bagaimana perawatan cabai rawit saat hujan?',
      ]);
      expect(find.textContaining('Panduan perawatan cabai dari Gemini'), findsOneWidget);
      controller.dispose();
    });

    test('11-13. Pembatasan topik berlaku di Mode Gemini dan Mode Asisten Lokal', () async {
      final local = const SolalyLocalResponder();
      final emptyCtx = SolalyContext.empty();

      // Pertanyaan pertanian yang relevan (tanpa harus menyebut nama modul) -> DIIZINKAN
      expect(SolalyTopicGuard.isInScope('Bagaimana cara merawat cabai saat hujan?'), isTrue);
      expect(SolalyTopicGuard.isInScope('Tips analisis tanah agar pH stabil'), isTrue);
      expect(SolalyTopicGuard.isInScope('Cara menggunakan SOLASEED untuk cek bibit'), isTrue);
      expect(SolalyTopicGuard.isInScope('Bagaimana cara main SOLAFARM?'), isTrue);
      expect(SolalyTopicGuard.isInScope('Bagaimana cara main SOLA FARM?'), isTrue);

      // Pertanyaan di luar cakupan -> DITOLAK dengan sopan
      final outOfScope = [
        'Berikan resep masakan nasi goreng spesial',
        'Siapa presiden terpilih pada pemilu kemarin?',
        'Rekomendasi film drama korea terbaik tahun ini',
        'Berapa hasil 25 * 48?',
      ];
      for (final q in outOfScope) {
        expect(SolalyTopicGuard.isInScope(q), isFalse, reason: 'Harus ditolak: $q');
        expect(local.respond(q, emptyCtx), SolalyTopicGuard.outOfScopeRefusal);
      }

      // Uji via SolalyController (Mode Gemini): pertanyaan luar cakupan ditolak tanpa melanggar batasan
      final fakeAi = _FakeGeminiAiService();
      final controller = SolalyController(aiService: fakeAi);
      await controller.initialize();
      await controller.sendMessage('Berikan resep masakan ayam goreng');
      expect(controller.messages.last.text, SolalyTopicGuard.outOfScopeRefusal);
      expect(fakeAi.receivedMessages, isEmpty);

      // Pertanyaan pertanian relevan -> diteruskan ke Gemini
      await controller.sendMessage('Bagaimana perawatan cabai di polybag?');
      expect(fakeAi.receivedMessages.length, 1);
      expect(controller.messages.last.source, SolalyAnswerSource.gemini);
      controller.dispose();
    });
  });
}
