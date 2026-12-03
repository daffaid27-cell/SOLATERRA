import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

void main() {
  late Directory tempDir;
  late GardenStorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_garden_test_');
    storage = GardenStorageService(baseDirectoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  GardenPlannerInput sampleInput({double? heightM = 2.4}) {
    return GardenPlannerInput(
      locationType: GardenLocationType.balkon,
      estimatedLengthM: 2.5,
      estimatedWidthM: 1.2,
      estimatedHeightM: heightM,
      lightCondition: GardenLightCondition.parsial,
      powerAvailability: GardenPowerAvailability.tersediaDekat,
      waterAvailability: GardenWaterAvailability.manual,
      desiredPlants: const ['Cabai Rawit', 'Tomat Determinate'],
    );
  }

  GardenAnalysisResult sampleResult() {
    return const GardenAnalysisResult(
      isPhotoSufficient: true,
      locationSummary: 'Balkon semi-terbuka dengan cahaya parsial.',
      locationPotentials: ['Sirkulasi udara baik'],
      locationConstraints: ['Lebar ruang terbatas'],
      recommendedSystem: GardenRecommendedSystem(
        name: 'Rak Pot Bertingkat',
        category: 'rak_pot',
        suitabilityReason: 'Hemat ruang dan mudah dirawat tanpa pompa.',
        difficultyLevel: 'pemula',
        spaceUsageNote: 'Letakkan merapat ke satu sisi dinding.',
      ),
      alternativeSystems: [
        GardenAlternativeSystem(
          name: 'Wick System',
          reason: 'Mengurangi frekuensi penyiraman.',
          tradeOff: 'Memerlukan wadah bervolume cukup agar perakaran Cabai Rawit tetap stabil.',
        ),
      ],
      suitablePlants: [
        GardenSuitablePlant(
          name: 'Cabai Rawit',
          reason: 'Cocok di planter bag 15L.',
          careNote: 'Taruh di sisi paling terang.',
        ),
      ],
      rackAndContainerNeeds: GardenRackAndContainerNeeds(
        summary: 'Rak besi ramping 2 tingkat dan planter bag.',
        items: ['Rak 2 tingkat', 'Planter bag 15L', 'Tatakan drainase'],
      ),
      growLightNeeds: GardenGrowLightNeeds(
        isRequired: false,
        summary: 'Opsional bila cahaya alami >= 4 jam.',
        specifications: ['LED full-spectrum tahan percikan bila ditambah'],
        placementNote: 'Gantung 25-35 cm di atas tajuk.',
      ),
      electricalNeeds: GardenElectricalNeeds(
        isElectricityRequired: false,
        summary: 'Tidak wajib listrik untuk rak pot manual.',
        requirements: ['Stopkontak hanya jika menambah lampu'],
        safetyNotes: ['Gunakan proteksi RCD/ELCB bila memakai listrik.'],
      ),
      waterAndPumpNeeds: GardenWaterAndPumpNeeds(
        isPumpRequired: false,
        irrigationType: 'Penyiraman manual',
        summary: 'Cukup siram manual dengan gembor.',
        items: ['Gembor 5L', 'Tatakan air'],
      ),
      supportingEquipment: ['Meteran', 'Gembor', 'Tatakan drainase'],
      safetyNotes: [
        'Pastikan kapasitas beban struktur balkon sebelum memasang rak berat.',
        'Jauhkan listrik dari cipratan air dan gunakan RCD/ELCB.',
      ],
      installationSteps: [
        'Ukur ulang area dengan meteran.',
        'Pasang rak di sisi dinding.',
      ],
      assumptions: ['Dimensi mengikuti perkiraan pengguna.'],
    );
  }

  group('Model JSON & Validasi Input', () {
    test('validasi ukuran menolak nilai negatif, nol, dan ekstrem', () {
      const invalid = GardenPlannerInput(
        locationType: GardenLocationType.indoor,
        estimatedLengthM: 0,
        estimatedWidthM: -2,
        estimatedHeightM: 120,
        lightCondition: GardenLightCondition.minim,
        powerAvailability: GardenPowerAvailability.belumDiketahui,
        waterAvailability: GardenWaterAvailability.belumDiketahui,
      );

      final errors = invalid.validate();
      expect(errors.length, 3);
    });

    test('round-trip toJson/fromJson GardenPlanRecord menjaga semua field', () {
      final original = GardenPlanRecord(
        id: 'rec-1',
        title: 'Kebun Balkon (2,5×1,2 m)',
        imagePath: '/tmp/sample.jpg',
        createdAt: DateTime(2026, 12, 1, 9, 30),
        input: sampleInput(),
        analysisStatus: GardenAnalysisStatus.completed,
        result: sampleResult(),
      );

      final decoded = GardenPlanRecord.fromJson(original.toJson());
      expect(decoded.id, original.id);
      expect(decoded.title, original.title);
      expect(decoded.input.locationType, GardenLocationType.balkon);
      expect(decoded.input.estimatedLengthM, 2.5);
      expect(decoded.input.estimatedHeightM, 2.4);
      expect(decoded.input.desiredPlants, ['Cabai Rawit', 'Tomat Determinate']);
      expect(decoded.result, isNotNull);
      expect(decoded.result!.recommendedSystem.name, 'Rak Pot Bertingkat');
      expect(decoded.result!.dimensionDisclaimer, kGardenDimensionDisclaimer);
      expect(decoded.result!.electricalNeeds.isElectricityRequired, isFalse);
      expect(decoded.result!.waterAndPumpNeeds.isPumpRequired, isFalse);
    });

    test('GardenAnalysisResult.fromJson selalu mengisi dimensionDisclaimer default bila kosong', () {
      final parsed = GardenAnalysisResult.fromJson({
        'isPhotoSufficient': false,
        'locationSummary': 'Foto terlalu gelap.',
        'recommendedSystem': {'name': 'Rak Pot Sederhana'},
        'dimensionDisclaimer': '',
      });

      expect(parsed.isPhotoSufficient, isFalse);
      expect(parsed.dimensionDisclaimer, kGardenDimensionDisclaimer);
    });

    test('batasan Solanaceae: menolak input non-Solanaceae dan menyaring tanaman non-Solanaceae dari output AI', () {
      expect(GardenPlantPreferences.selectablePlants, const [
        'Cabai Merah Besar',
        'Cabai Rawit',
        'Tomat Determinate',
        'Tomat Indeterminate',
        'Terong Ungu',
        'Kentang Konsumsi',
        'Paprika',
      ]);

      const invalidInput = GardenPlannerInput(
        locationType: GardenLocationType.indoor,
        lightCondition: GardenLightCondition.minim,
        powerAvailability: GardenPowerAvailability.tersediaDekat,
        waterAvailability: GardenWaterAvailability.manual,
        desiredPlants: ['Sirih Gading', 'Lidah Mertua', 'Mint', 'Cabai Rawit'],
      );
      final inputErrors = invalidInput.validate();
      expect(inputErrors.length, 3);
      expect(invalidInput.toApiPayload()['desiredPlants'], ['Cabai Rawit']);

      final parsed = GardenAnalysisResult.fromJson({
        'isPhotoSufficient': true,
        'locationSummary': 'Sudut indoor dekat jendela.',
        'recommendedSystem': {'name': 'Rak Pot dengan Grow Light'},
        'suitablePlants': [
          {'name': 'Sirih Gading', 'reason': 'Tanaman hias', 'careNote': ''},
          {'name': 'Lidah Mertua', 'reason': 'Tahan teduh', 'careNote': ''},
          {'name': 'Mint', 'reason': 'Herbal', 'careNote': ''},
          {'name': 'Selada', 'reason': 'Sayuran daun', 'careNote': ''},
          {
            'name': 'cabai rawit',
            'reason': 'Relatif adaptif di planter bag dengan grow light.',
            'careNote': 'Jaga sirkulasi udara.',
          },
          {
            'name': 'Tomat Determinate',
            'reason': 'Tajuk kompak cocok untuk pot.',
            'careNote': 'Berikan cahaya memadai.',
          },
        ],
      });

      expect(
        parsed.suitablePlants.map((p) => p.name).toList(),
        ['Cabai Rawit', 'Tomat Determinate'],
      );
      expect(
        parsed.assumptions.any((a) => a.contains('di luar famili Solanaceae')),
        isTrue,
      );
    });
  });

  group('GardenStorageService & Isolasi Penyimpanan', () {
    test('menyimpan foto permanen ke solaspace_garden_images dan tidak menyimpan Base64 di SharedPreferences', () async {
      final srcFile = File('${tempDir.path}${Platform.pathSeparator}raw_photo.jpg');
      await srcFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

      final permanentPath = await storage.saveImagePermanently(srcFile.path);
      expect(permanentPath, contains(GardenStorageService.imageDirName));
      expect(await File(permanentPath).exists(), isTrue);

      final record = GardenPlanRecord(
        id: 'garden-1',
        title: 'Kebun Balkon',
        imagePath: permanentPath,
        createdAt: DateTime(2026, 12, 1),
        input: sampleInput(),
        analysisStatus: GardenAnalysisStatus.completed,
        result: sampleResult(),
      );
      await storage.addRecord(record);

      final prefs = await SharedPreferences.getInstance();
      final rawStored = prefs.getString(GardenStorageService.storageKey);
      expect(rawStored, isNotNull);
      expect(rawStored, isNot(contains('imageBase64')));
      // Pastikan key SOLASPACE manual dan SOLACARE tidak disentuh.
      expect(prefs.getString('solaspace_plan_records'), isNull);
      expect(prefs.getString('solacare_records'), isNull);

      // Hapus record juga menghapus file foto permanen milik solaspace_garden_images.
      final afterDelete = await storage.deleteRecord('garden-1');
      expect(afterDelete, isEmpty);
      expect(await File(permanentPath).exists(), isFalse);
    });

    test('loadRecords melewatkan entri rusak dan melakukan deduplikasi ID', () async {
      final prefs = await SharedPreferences.getInstance();
      final validRecord = GardenPlanRecord(
        id: 'dup-1',
        title: 'Kebun Valid',
        imagePath: '',
        createdAt: DateTime(2026, 12, 1),
        input: sampleInput(heightM: null),
        analysisStatus: GardenAnalysisStatus.failed,
        errorMessage: 'Timeout',
      );
      await storage.saveRecords([validRecord, validRecord]);
      expect(await storage.loadRecords(), hasLength(1));

      await prefs.setString(
        GardenStorageService.storageKey,
        '[{"id":""},"corrupt",{"id":"ok-1","title":"OK","imagePath":"","createdAt":"2026-12-01T00:00:00.000","input":{"locationType":"indoor","estimatedLengthM":2,"estimatedWidthM":1.5,"lightCondition":"minim","powerAvailability":"tersedia_dekat","waterAvailability":"manual"},"analysisStatus":"Gagal Analisis"}]',
      );
      final loaded = await storage.loadRecords();
      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'ok-1');
    });
  });
}
