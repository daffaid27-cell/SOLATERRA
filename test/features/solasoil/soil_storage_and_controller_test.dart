import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_analyzer_service.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

SoilAnalysisRecord _makeRecord({
  required String id,
  required DateTime analyzedAt,
  SpaceCropId cropId = SpaceCropId.cabaiMerahBesar,
  double? ph = 6.2,
  SoilTexture? texture = SoilTexture.lempungGembur,
  int? score = 100,
  SoilSuitabilityLevel level = SoilSuitabilityLevel.sangatSesuai,
}) {
  final input = SoilInput(
    cropId: cropId,
    soilPh: ph,
    soilTexture: texture,
  );
  return SoilAnalysisRecord(
    id: id,
    cropId: cropId,
    input: input,
    suitabilityScore: score,
    suitabilityLevel: level,
    supportingFactors: const ['pH tanah optimal'],
    limitingFactors: const [],
    recommendations: const ['Pertahankan kondisi tanah'],
    completeness: input.completeness,
    hasIncompleteData: input.hasIncompleteData,
    analyzedAt: analyzedAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SoilStorageService', () {
    test(
      'saves, loads sorted newest-first, deletes single record, and clearHistory does not touch other module keys',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('solagrow_records', '[{"name":"Cabai"}]');
        await prefs.setString('solacare_records', '[{"id":"care_1"}]');
        await prefs.setString(
          'solaclimate_weather_history_v1',
          '[{"dateKey":"2026-12-01"}]',
        );

        const storage = SoilStorageService();
        expect(await storage.loadRecords(), isEmpty);

        final older = _makeRecord(
          id: 'soil_1',
          analyzedAt: DateTime(2026, 12, 1, 9, 0),
          cropId: SpaceCropId.cabaiMerahBesar,
        );
        final newer = _makeRecord(
          id: 'soil_2',
          analyzedAt: DateTime(2026, 12, 2, 10, 0),
          cropId: SpaceCropId.kentangKonsumsi,
          ph: 5.5,
          texture: SoilTexture.andosolHumus,
        );
        final unscored = _makeRecord(
          id: 'soil_3',
          analyzedAt: DateTime(2026, 12, 2, 12, 0),
          cropId: SpaceCropId.paprika,
          ph: null,
          texture: null,
          score: null,
          level: SoilSuitabilityLevel.belumDapatDinilai,
        );

        await storage.saveRecord(older);
        await storage.saveRecord(newer);
        final afterSave = await storage.saveRecord(unscored);

        expect(afterSave.map((e) => e.id).toList(), [
          'soil_3',
          'soil_2',
          'soil_1',
        ]);
        expect(afterSave.first.suitabilityScore, isNull);
        expect(
          afterSave.first.suitabilityLevel,
          SoilSuitabilityLevel.belumDapatDinilai,
        );

        final afterDelete = await storage.deleteRecord('soil_2');
        expect(afterDelete.map((e) => e.id).toList(), ['soil_3', 'soil_1']);

        await storage.clearHistory();
        expect(await storage.loadRecords(), isEmpty);

        // Pastikan data modul lain tidak pernah terhapus.
        expect(prefs.getString('solagrow_records'), '[{"name":"Cabai"}]');
        expect(prefs.getString('solacare_records'), '[{"id":"care_1"}]');
        expect(
          prefs.getString('solaclimate_weather_history_v1'),
          '[{"dateKey":"2026-12-01"}]',
        );
      },
    );

    test(
      'handles corrupt JSON and mixed corrupt/valid entries defensively',
      () async {
        final prefs = await SharedPreferences.getInstance();
        const storage = SoilStorageService();

        await prefs.setString(SoilStorageService.storageKey, '{not_valid_json');
        expect(await storage.loadRecords(), isEmpty);

        await prefs.setString(SoilStorageService.storageKey, '{"not":"a_list"}');
        expect(await storage.loadRecords(), isEmpty);

        final validRecord = _makeRecord(
          id: 'soil_valid',
          analyzedAt: DateTime(2026, 12, 2, 11, 0),
        );
        await prefs.setString(
          SoilStorageService.storageKey,
          jsonEncode([
            {'id': '', 'broken': true},
            'unexpected_string',
            validRecord.toJson(),
          ]),
        );

        final loaded = await storage.loadRecords();
        expect(loaded.length, 1);
        expect(loaded.first.id, 'soil_valid');
      },
    );

    test(
      'serializes concurrent saveRecord calls without overwriting each other',
      () async {
        const storage = SoilStorageService();

        await Future.wait([
          for (var i = 1; i <= 5; i++)
            storage.saveRecord(
              _makeRecord(
                id: 'soil_concurrent_$i',
                analyzedAt: DateTime(2026, 12, 2, 8, i),
              ),
            ),
        ]);

        final loaded = await storage.loadRecords();
        expect(loaded.length, 5);
        expect(
          loaded.map((e) => e.id).toList(),
          [
            'soil_concurrent_5',
            'soil_concurrent_4',
            'soil_concurrent_3',
            'soil_concurrent_2',
            'soil_concurrent_1',
          ],
        );
      },
    );
  });

  group('SoilController', () {
    test(
      'manages form input, validation, analysis, save, deduplicated save, and delete cleanly',
      () async {
        var seq = 0;
        final controller = SoilController(
          analyzerService: SoilAnalyzerService(
            clock: () => DateTime(2026, 12, 2, 14, seq),
            idGenerator: () => 'soil_ctrl_${++seq}',
          ),
        );

        await controller.initialize();
        expect(controller.history, isEmpty);

        // Validasi gagal untuk form kosong.
        expect(controller.analyzeCurrentInput(), isNull);
        expect(controller.validationError, isNotNull);
        expect(controller.currentResult, isNull);

        // Isi form valid & analisis.
        controller.selectCrop(SpaceCropId.kentangKonsumsi);
        controller.setSoilPh(5.6);
        controller.setSoilTexture(SoilTexture.andosolHumus);
        controller.setNutrientNote('Diberi kompos dasar');

        final result = controller.analyzeCurrentInput();
        expect(result, isNotNull);
        expect(controller.validationErrors, isEmpty);
        expect(result!.suitabilityScore, 100);
        expect(result.suitabilityLevel, SoilSuitabilityLevel.sangatSesuai);
        expect(controller.canSaveCurrentResult, isTrue);

        // Simpan hasil analisis.
        expect(await controller.saveCurrentAnalysis(), isTrue);
        expect(controller.isCurrentResultSaved, isTrue);
        expect(controller.canSaveCurrentResult, isFalse);
        expect(controller.history.length, 1);

        // Simpan ulang hasil yang sama tidak boleh menggandakan.
        expect(await controller.saveCurrentAnalysis(), isFalse);
        expect(controller.history.length, 1);

        // Hapus riwayat dan pastikan status tersimpan di-reset.
        expect(await controller.deleteHistoryRecord(result.id), isTrue);
        expect(controller.history, isEmpty);
        expect(controller.isCurrentResultSaved, isFalse);

        // Mengubah input membersihkan hasil aktif lama.
        controller.setSoilPh(6.0);
        expect(controller.currentResult, isNull);

        controller.dispose();
      },
    );

    test(
      'disposing controller while async initialize or save is in flight does not throw use-after-dispose',
      () async {
        final prefsCompleter = Completer<SharedPreferences>();
        final slowStorage = SoilStorageService(
          prefsProvider: () => prefsCompleter.future,
        );
        final controller = SoilController(storageService: slowStorage);

        var listenerCalls = 0;
        controller.addListener(() => listenerCalls++);

        final initFuture = controller.initialize();
        expect(controller.isInitializing, isTrue);

        // Dispose controller sebelum future penyimpanan selesai.
        controller.dispose();
        final callsAtDispose = listenerCalls;

        final realPrefs = await SharedPreferences.getInstance();
        prefsCompleter.complete(realPrefs);
        await initFuture;

        // Tidak ada pemanggilan listener setelah dispose dan tidak ada FlutterError.
        expect(listenerCalls, callsAtDispose);

        // Uji juga dispose saat saveCurrentAnalysis sedang berjalan.
        final saveCompleter = Completer<SharedPreferences>();
        final saveController = SoilController(
          storageService: SoilStorageService(
            prefsProvider: () => saveCompleter.future,
          ),
        );
        saveController.setSoilPh(6.2);
        saveController.setSoilTexture(SoilTexture.lempungGembur);
        expect(saveController.analyzeCurrentInput(), isNotNull);

        var saveListenerCalls = 0;
        saveController.addListener(() => saveListenerCalls++);

        final saveFuture = saveController.saveCurrentAnalysis();
        expect(saveController.isSaving, isTrue);

        saveController.dispose();
        final saveCallsAtDispose = saveListenerCalls;

        saveCompleter.complete(realPrefs);
        expect(await saveFuture, isFalse);
        expect(saveListenerCalls, saveCallsAtDispose);
      },
    );

    test(
      'handles storage failures gracefully without crashing',
      () async {
        final failingStorage = SoilStorageService(
          prefsProvider: () async => throw Exception('Disk full'),
        );
        final controller = SoilController(storageService: failingStorage);
        controller.setSoilPh(6.2);
        controller.setSoilTexture(SoilTexture.lempungGembur);

        expect(controller.analyzeCurrentInput(), isNotNull);
        expect(await controller.saveCurrentAnalysis(), isFalse);
        expect(controller.storageError, isNotNull);
        expect(controller.isSaving, isFalse);

        controller.dispose();
      },
    );
  });
}
