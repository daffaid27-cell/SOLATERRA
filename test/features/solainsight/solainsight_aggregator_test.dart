import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('returns clean empty snapshot when all 7 module sources are empty', () async {
    final fixedNow = DateTime(2026, 12, 2, 15, 0);
    final aggregator = SolainsightAggregatorService(clock: () => fixedNow);

    final snapshot = await aggregator.loadSnapshot();

    expect(snapshot.loadedAt, fixedNow);
    expect(snapshot.isCompletelyEmpty, isTrue);
    expect(snapshot.monitoredPlantCount, 0);
    expect(snapshot.growthRecordCount, 0);
    expect(snapshot.totalHarvestKg, 0.0);
    expect(snapshot.harvestRecordCount, 0);
    expect(snapshot.harvestByPlant, isEmpty);
    expect(snapshot.activeManualSpacePlanCount, 0);
    expect(snapshot.totalManualSpacePlanCount, 0);
    expect(snapshot.aiGardenPlanCount, 0);
    expect(snapshot.soilAnalyses, isEmpty);
    expect(snapshot.careRecords, isEmpty);
    expect(snapshot.climateHistory, isEmpty);
    expect(snapshot.latestWeatherEntry, isNull);
    expect(snapshot.activityLog, isEmpty);
  });

  test(
    'aggregates normal data from all 7 sources, separates monitored plants vs active manual space plans vs AI garden plans, and sorts activities newest-first',
    () async {
      final prefs = await SharedPreferences.getInstance();

      // 1. SOLAGROW (2 tanaman, 3 catatan history)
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
                'recordedAt': '2026-11-15T08:00:00.000',
                'previousHeight': 15.0,
                'newHeight': 28.0,
                'note': 'Pemupukan vegetatif',
              },
              {
                'recordedAt': '2026-12-01T09:00:00.000',
                'previousHeight': 28.0,
                'newHeight': 42.5,
                'note': 'Mulai berbunga',
              },
            ],
          },
          {
            'name': 'Tomat Pot Teras',
            'plantingDate': '2026-11-20T07:30:00.000',
            'height': 18.0,
            'note': 'Bibit baru',
            'history': [],
          },
        ]),
      );

      // 2. SOLAHARVEST (termasuk nama tanaman bebas yang diulang beda huruf besar/kecil)
      await prefs.setString(
        SolainsightAggregatorService.solaharvestStorageKey,
        jsonEncode([
          {
            'plantName': 'Cabai Rawit Pot Balkon',
            'harvestDate': '2026-11-29T10:00:00.000',
            'weight': 1.5,
            'note': 'Panen perdana',
          },
          {
            'plantName': 'cabai rawit pot balkon',
            'harvestDate': '2026-12-02T08:30:00.000',
            'weight': 2.25,
            'note': 'Panen kedua',
          },
          {
            'plantName': 'Tomat Ceri Organik Blok B',
            'harvestDate': '2026-12-01T16:00:00.000',
            'weight': 3.0,
            'note': 'Buah seragam',
          },
        ]),
      );

      // 3. SOLASOIL (1 skor valid + 1 skor null Belum Dapat Dinilai)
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
        recommendations: const ['Pertahankan'],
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
        recommendations: const ['Tambahkan pH'],
        completeness: SoilDataCompleteness.parsial,
        hasIncompleteData: true,
        analyzedAt: DateTime(2026, 12, 2, 13, 0),
      );
      await prefs.setString(
        SoilStorageService.storageKey,
        jsonEncode([soilScored.toJson(), soilUnscored.toJson()]),
      );

      // 4. SOLACARE (1 dengan confidenceLevel kualitatif + 1 tanpa analysisResult / tanpa confidence)
      final careWithConfidence = CareRecord(
        id: 'care_1',
        plantType: 'Tomat',
        imagePath: '/nonexistent/path/must_not_be_opened.jpg',
        createdAt: DateTime(2026, 12, 2, 10, 0),
        analysisStatus: 'Selesai',
        analysisResult: const CareAnalysisResult(
          conditionName: 'Indikasi Bercak Daun',
          confidenceLevel: 'sedang',
          isUncertain: false,
          visibleSymptoms: ['Bercak cokelat pada daun tua'],
          treatments: ['Pangkas daun terdampak'],
          preventions: ['Jaga sirkulasi udara'],
          disclaimer: 'Bukan diagnosis laboratorium.',
        ),
      );
      final careWithoutConfidence = CareRecord(
        id: 'care_2',
        plantType: 'Cabai',
        imagePath: '/nonexistent/path/also_not_opened.jpg',
        createdAt: DateTime(2026, 12, 2, 14, 0),
        analysisStatus: 'Menunggu Analisis',
      );
      await prefs.setString(
        'solacare_records',
        jsonEncode([careWithConfidence.toJson(), careWithoutConfidence.toJson()]),
      );

      // 5. SOLASPACE Manual (1 aktif + 1 arsip)
      final activeManualPlan = SpacePlanRecord(
        id: 'space_1',
        title: 'Bedengan Cabai Barat',
        cropId: SpaceCropId.cabaiMerahBesar,
        method: SpaceCultivationMethod.bedengan,
        dimensions: const SpaceDimensions(lengthCm: 500, widthCm: 300),
        createdAt: DateTime(2026, 11, 25, 9, 0),
        lifecycleStatus: SpacePlanLifecycleStatus.active,
        result: const SpacePlanResult(estimatedPlantCapacity: 40),
      );
      final archivedManualPlan = SpacePlanRecord(
        id: 'space_2',
        title: 'Polibag Tomat Musim Lalu',
        cropId: SpaceCropId.tomatDeterminate,
        method: SpaceCultivationMethod.polybag,
        dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
        createdAt: DateTime(2026, 10, 10, 9, 0),
        lifecycleStatus: SpacePlanLifecycleStatus.completed,
      );
      await prefs.setString(
        'solaspace_plan_records',
        jsonEncode([activeManualPlan.toJson(), archivedManualPlan.toJson()]),
      );

      // 6. SOLASPACE AI Garden (1 rencana AI terpisah dari mode manual)
      final aiGardenPlan = GardenPlanRecord(
        id: 'garden_1',
        title: 'Balkon Timur AI',
        imagePath: '/nonexistent/garden_photo.jpg',
        createdAt: DateTime(2026, 12, 2, 12, 0),
        input: const GardenPlannerInput(),
        analysisStatus: GardenAnalysisStatus.completed,
        result: GardenAnalysisResult.fromJson(const {}),
      );
      await prefs.setString(
        GardenStorageService.storageKey,
        jsonEncode([aiGardenPlan.toJson()]),
      );

      // 7. SOLACLIMATE (riwayat observasi aktual)
      final climateEntry = WeatherHistoryEntry(
        dateKey: '2026-12-02',
        date: DateTime(2026, 12, 2),
        locationLabel: 'Kota Bandung, Jawa Barat',
        temperatureC: 25.4,
        humidityPercent: 78,
        precipitationMm: 0.0,
        precipitationProbabilityPercent: 25,
        windSpeedKmh: 9.5,
        weatherCode: 2,
        conditionLabel: 'Berawan Sebagian',
        recordedAt: DateTime(2026, 12, 2, 14, 30),
        dataSource: 'Open-Meteo (Data Aktual)',
      );
      await prefs.setString(
        ClimateHistoryService.storageKey,
        jsonEncode([climateEntry.toJson()]),
      );

      // Tangkap kondisi persis SharedPreferences sebelum agregasi untuk memastikan read-only.
      final keysBefore = prefs.getKeys().toList()..sort();
      final valuesBefore = <String, Object?>{
        for (final k in keysBefore) k: prefs.get(k),
      };

      final aggregator = SolainsightAggregatorService(
        clock: () => DateTime(2026, 12, 2, 15, 0),
      );
      final snapshot = await aggregator.loadSnapshot();

      expect(snapshot.isCompletelyEmpty, isFalse);

      // Pemisahan tegas antara tanaman dipantau (SOLAGROW) vs rencana lahan aktif (SOLASPACE manual) vs AI Garden.
      expect(snapshot.monitoredPlantCount, 2);
      expect(snapshot.growthRecordCount, 2);
      expect(snapshot.activeManualSpacePlanCount, 1);
      expect(snapshot.archivedManualSpacePlanCount, 1);
      expect(snapshot.totalManualSpacePlanCount, 2);
      expect(snapshot.aiGardenPlanCount, 1);

      // SOLAHARVEST agregasi nama bebas tanpa enum.
      expect(snapshot.harvestRecordCount, 3);
      expect(snapshot.totalHarvestKg, 6.75);
      expect(snapshot.harvestByPlant.length, 2);
      expect(
        snapshot.harvestByPlant.first.plantName,
        'Cabai Rawit Pot Balkon',
      );
      expect(snapshot.harvestByPlant.first.totalWeightKg, 3.75);
      expect(snapshot.harvestByPlant.first.harvestCount, 2);
      expect(
        snapshot.harvestByPlant[1].plantName,
        'Tomat Ceri Organik Blok B',
      );
      expect(snapshot.harvestByPlant[1].totalWeightKg, 3.0);

      // SOLASOIL dengan skor null tetap tampil Belum Dapat Dinilai.
      expect(snapshot.soilAnalyses.length, 2);
      expect(snapshot.latestSoilAnalysis!.id, 'soil_2');
      expect(snapshot.latestSoilAnalysis!.suitabilityScore, isNull);
      expect(
        DashboardSnapshot.formatSoilStatus(snapshot.latestSoilAnalysis!),
        'Belum Dapat Dinilai',
      );
      expect(
        DashboardSnapshot.formatSoilStatus(snapshot.soilAnalyses[1]),
        'Sangat Sesuai (100/100)',
      );

      // SOLACARE tanpa confidence menggunakan analysisStatus, dengan confidence memakai label kualitatif (bukan %).
      expect(snapshot.careRecords.length, 2);
      expect(snapshot.latestCareRecord!.id, 'care_2');
      expect(
        DashboardSnapshot.formatCareStatus(snapshot.latestCareRecord!),
        'Menunggu Analisis',
      );
      expect(
        DashboardSnapshot.formatCareStatus(snapshot.careRecords[1]),
        'Keyakinan Sedang',
      );
      expect(
        DashboardSnapshot.formatCareStatus(snapshot.careRecords[1]).contains('%'),
        isFalse,
      );

      // SOLACLIMATE hanya membaca riwayat observasi aktual terakhir.
      expect(snapshot.latestWeatherEntry?.locationLabel, 'Kota Bandung, Jawa Barat');
      expect(snapshot.latestWeatherEntry?.temperatureC, 25.4);

      // Urutan aktivitas gabungan terbaru ke terlama.
      expect(snapshot.activityLog.isNotEmpty, isTrue);
      for (var i = 0; i < snapshot.activityLog.length - 1; i++) {
        expect(
          snapshot.activityLog[i].timestamp.isBefore(
            snapshot.activityLog[i + 1].timestamp,
          ),
          isFalse,
        );
      }
      expect(snapshot.activityLog.first.module, CultivationActivityModule.solaclimate);
      expect(snapshot.activityLog[1].module, CultivationActivityModule.solacare);
      expect(snapshot.activityLog[1].badgeLabel, 'Menunggu Analisis');
      expect(snapshot.activityLog[2].module, CultivationActivityModule.solasoil);
      expect(snapshot.activityLog[2].badgeLabel, 'Belum Dapat Dinilai');

      // Pastikan SharedPreferences 100% tidak berubah (read-only).
      final keysAfter = prefs.getKeys().toList()..sort();
      expect(keysAfter, keysBefore);
      for (final k in keysBefore) {
        expect(prefs.get(k), valuesBefore[k]);
      }
    },
  );

  test(
    'parses SOLAGROW and SOLAHARVEST defensively per item when one item or history entry is corrupt',
    () async {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(
        SolainsightAggregatorService.solagrowStorageKey,
        jsonEncode([
          'not_a_map',
          {'name': '', 'plantingDate': 'invalid', 'height': -5},
          {
            'name': 'Terong Ungu Valid',
            'plantingDate': '2026-11-10T08:00:00.000',
            'height': 32.0,
            'note': 'Sehat',
            'history': [
              {'recordedAt': 'corrupt_date', 'previousHeight': 'bad', 'newHeight': 20},
              {
                'recordedAt': '2026-11-25T08:00:00.000',
                'previousHeight': 20.0,
                'newHeight': 32.0,
                'note': 'Tumbuh baik',
              },
            ],
          },
        ]),
      );

      await prefs.setString(
        SolainsightAggregatorService.solaharvestStorageKey,
        jsonEncode([
          {'plantName': 'Rusak', 'harvestDate': 'not_a_date', 'weight': 2.0},
          {'plantName': 'Negatif', 'harvestDate': '2026-12-01T08:00:00.000', 'weight': -1.0},
          {
            'plantName': 'Paprika Greenhouse Baris 3',
            'harvestDate': '2026-12-01T09:00:00.000',
            'weight': 4.5,
            'note': 'Grade bagus',
          },
        ]),
      );

      final aggregator = SolainsightAggregatorService();
      final snapshot = await aggregator.loadSnapshot();

      expect(snapshot.monitoredPlantCount, 1);
      expect(snapshot.growHarvest.monitoredPlants.first.name, 'Terong Ungu Valid');
      expect(snapshot.growthRecordCount, 1);

      expect(snapshot.harvestRecordCount, 1);
      expect(snapshot.totalHarvestKg, 4.5);
      expect(
        snapshot.harvestByPlant.first.plantName,
        'Paprika Greenhouse Baris 3',
      );
    },
  );

  test(
    'proves aggregator never invokes any write or delete method on SharedPreferences',
    () async {
      final realPrefs = await SharedPreferences.getInstance();
      await realPrefs.setString(
        SolainsightAggregatorService.solagrowStorageKey,
        '{corrupt_json_must_not_be_deleted}',
      );
      await realPrefs.setString(
        SolainsightAggregatorService.solaharvestStorageKey,
        '{corrupt_harvest_must_not_be_deleted}',
      );

      final spyPrefs = _ReadOnlySpySharedPreferences(realPrefs);
      final aggregator = SolainsightAggregatorService(
        prefsProvider: () async => spyPrefs,
      );

      final snapshot = await aggregator.loadSnapshot();
      expect(snapshot.monitoredPlantCount, 0);
      expect(snapshot.harvestRecordCount, 0);

      // Verifikasi nol panggilan tulis/hapus pada spy dan payload asli tetap utuh.
      expect(spyPrefs.writeOrDeleteCalls, isEmpty);
      expect(
        realPrefs.getString(SolainsightAggregatorService.solagrowStorageKey),
        '{corrupt_json_must_not_be_deleted}',
      );
      expect(
        realPrefs.getString(SolainsightAggregatorService.solaharvestStorageKey),
        '{corrupt_harvest_must_not_be_deleted}',
      );
    },
  );
}

class _ReadOnlySpySharedPreferences implements SharedPreferences {
  final SharedPreferences _delegate;
  final List<String> writeOrDeleteCalls = [];

  _ReadOnlySpySharedPreferences(this._delegate);

  @override
  Future<bool> clear() {
    writeOrDeleteCalls.add('clear');
    throw StateError('Read-only aggregator must not call clear()');
  }

  @override
  Future<bool> remove(String key) {
    writeOrDeleteCalls.add('remove:$key');
    throw StateError('Read-only aggregator must not call remove($key)');
  }

  @override
  Future<bool> setString(String key, String value) {
    writeOrDeleteCalls.add('setString:$key');
    throw StateError('Read-only aggregator must not call setString($key)');
  }

  @override
  Future<bool> setBool(String key, bool value) {
    writeOrDeleteCalls.add('setBool:$key');
    throw StateError('Read-only aggregator must not call setBool($key)');
  }

  @override
  Future<bool> setDouble(String key, double value) {
    writeOrDeleteCalls.add('setDouble:$key');
    throw StateError('Read-only aggregator must not call setDouble($key)');
  }

  @override
  Future<bool> setInt(String key, int value) {
    writeOrDeleteCalls.add('setInt:$key');
    throw StateError('Read-only aggregator must not call setInt($key)');
  }

  @override
  Future<bool> setStringList(String key, List<String> value) {
    writeOrDeleteCalls.add('setStringList:$key');
    throw StateError('Read-only aggregator must not call setStringList($key)');
  }

  @override
  String? getString(String key) => _delegate.getString(key);

  @override
  Object? get(String key) => _delegate.get(key);

  @override
  bool? getBool(String key) => _delegate.getBool(key);

  @override
  double? getDouble(String key) => _delegate.getDouble(key);

  @override
  int? getInt(String key) => _delegate.getInt(key);

  @override
  Set<String> getKeys() => _delegate.getKeys();

  @override
  List<String>? getStringList(String key) => _delegate.getStringList(key);

  @override
  bool containsKey(String key) => _delegate.containsKey(key);

  @override
  Future<void> reload() => _delegate.reload();

  @override
  @Deprecated('Use SharedPreferences methods directly.')
  Future<bool> commit() {
    writeOrDeleteCalls.add('commit');
    throw StateError('Read-only aggregator must not call commit()');
  }
}
