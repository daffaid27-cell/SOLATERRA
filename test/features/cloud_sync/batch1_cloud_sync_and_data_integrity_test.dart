import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_gate.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/profile/models/user_profile.dart';
import 'package:solaterra/features/profile/services/user_profile_service.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/services/solafarm_storage_service.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/services/solaly_storage_service.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/main.dart';

/// Fake RLS-enforced Supabase Postgres in-memory untuk memverifikasi
/// Batch 1 Cloud Sync, tombstones, persistent IDs, dan isolasi antar-akun.
class _Batch1InMemoryCloudDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _tables =
      {};

  bool failReads = false;
  bool failWrites = false;
  bool failDeletes = false;
  int upsertCallCount = 0;
  int deleteCallCount = 0;
  final List<({String userId, String table, String clientId, String? planKind})>
      deletedLog = [];

  @override
  bool get isAvailable => true;

  Map<String, Map<String, dynamic>> _bucket(String userId, String table) {
    final userTables = _tables.putIfAbsent(userId, () => {});
    return userTables.putIfAbsent(table, () => {});
  }

  List<Map<String, dynamic>> rawRows(String userId, String table) {
    return _bucket(userId, table)
        .values
        .map((r) => Map<String, dynamic>.from(jsonDecode(jsonEncode(r)) as Map))
        .toList();
  }

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    upsertCallCount++;
    if (failWrites) {
      throw Exception('Simulated network write error');
    }
    final bucket = _bucket(userId, table);
    for (final raw in rows) {
      final copy = Map<String, dynamic>.from(jsonDecode(jsonEncode(raw)) as Map);
      copy['user_id'] = userId;
      final key = (table == 'user_profiles' || table == 'solafarm_states')
          ? userId
          : table == 'solaspace_plans'
              ? '${copy['plan_kind'] ?? ''}|${copy['client_id'] ?? ''}'
              : (copy['client_id']?.toString() ??
                  copy['module_key']?.toString() ??
                  copy['date_key']?.toString() ??
                  copy.hashCode.toString());
      bucket[key] = copy;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = true,
  }) async {
    if (failReads) {
      throw Exception('Simulated network read error');
    }
    return rawRows(userId, table);
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    if (failReads) {
      throw Exception('Simulated network read error');
    }
    final bucket = _bucket(userId, table);
    if (bucket.isEmpty) return null;
    final row = bucket.values.first;
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(row)) as Map);
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {
    deleteCallCount++;
    if (failDeletes || failWrites) {
      throw Exception('Simulated network delete error');
    }
    deletedLog.add((
      userId: userId,
      table: table,
      clientId: clientId,
      planKind: planKind,
    ));
    final bucket = _bucket(userId, table);
    if (table == 'solaspace_plans') {
      if (planKind != null && planKind.isNotEmpty) {
        bucket.remove('$planKind|$clientId');
      } else {
        bucket.removeWhere((_, row) => row['client_id'] == clientId);
      }
      return;
    }
    bucket.remove(clientId);
  }
}

/// Fake private bucket (`solaterra-photos`) dengan kontrol kegagalan upload & penghitungan duplikat.
class _Batch1InMemoryPhotoGateway implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};
  int uploadCount = 0;
  int deleteCount = 0;
  bool failNextUpload = false;
  bool failAllDeletes = false;
  final List<String> uploadedPaths = [];
  final List<String> deletedPaths = [];
  final List<String> signedUrlRequests = [];

  @override
  bool get isAvailable => true;

  bool hasPath(String path) => files.containsKey(path);

  @override
  Future<String?> uploadPrivatePhoto({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async {
    uploadCount++;
    if (failNextUpload) {
      failNextUpload = false;
      throw Exception('Simulated storage upload failure');
    }
    final dot = fileName.lastIndexOf('.');
    final ext = (dot > 0 && dot < fileName.length - 1)
        ? fileName.substring(dot + 1).toLowerCase()
        : 'jpg';
    final path = '$userId/$moduleName/$recordId.$ext';
    files[path] = Uint8List.fromList(bytes);
    uploadedPaths.add(path);
    return path;
  }

  @override
  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  }) async {
    signedUrlRequests.add(storagePath);
    final bytes = files[storagePath];
    if (bytes == null) return null;
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  @override
  Future<Uint8List?> downloadPrivatePhotoBytes(String storagePath) async {
    final bytes = files[storagePath];
    return bytes != null ? Uint8List.fromList(bytes) : null;
  }

  @override
  Future<void> deletePrivatePhoto(String storagePath) async {
    deleteCount++;
    if (failAllDeletes) {
      throw Exception('Simulated storage delete failure');
    }
    deletedPaths.add(storagePath);
    files.remove(storagePath);
  }
}

class _ColdStartAuthGateway implements AuthGateway {
  AuthAccount? _current;
  AuthAccount? resolvedAccountOverride;
  bool signOutOfflineSafe = true;
  int resolveCallCount = 0;
  final _controller = StreamController<AuthAccount?>.broadcast();

  _ColdStartAuthGateway({
    AuthAccount? initialAccount,
    this.resolvedAccountOverride,
  }) : _current = initialAccount;

  @override
  bool get isConfigured => true;

  @override
  AuthAccount? get currentAccount => _current;

  @override
  Stream<AuthAccount?> get authStateChanges => _controller.stream;

  @override
  Future<AuthAccount?> resolveCurrentAccount() async {
    resolveCallCount++;
    if (_current == null) return null;
    if (resolvedAccountOverride != null &&
        resolvedAccountOverride!.userId == _current!.userId) {
      _current = resolvedAccountOverride;
    }
    return _current;
  }

  @override
  Future<bool> isUsernameAvailable(String username) async => true;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    final acc = _current!;
    _controller.add(acc);
    return acc;
  }

  @override
  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    return AuthSignUpOutcome(
      account: _current,
      requiresEmailVerification: false,
      message: 'ok',
    );
  }

  @override
  Future<void> signOut() async {
    if (!signOutOfflineSafe) {
      throw Exception('Remote signOut failed');
    }
    _current = null;
    _controller.add(null);
  }

  void dispose() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Valid 1x1 transparent PNG bytes.
  final pngBytes1 = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ]);
  final pngBytes2 = Uint8List.fromList([
    ...pngBytes1.sublist(0, pngBytes1.length - 4),
    0xAA,
    0xBB,
    0xCC,
    0xDD,
  ]);

  const accountA = AuthAccount(
    userId: 'uid_user_a',
    email: 'petani.a@solaterra.id',
    fullName: 'Petani A',
    username: 'petani a',
  );
  const accountB = AuthAccount(
    userId: 'uid_user_b',
    email: 'petani.b@solaterra.id',
    fullName: 'Petani B',
    username: 'petani b',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CloudPhotoStorageService.clearSignedUrlCache();
  });

  group('BATCH 1 — Cloud Sync, Persistent ID, Photo Storage & Auth Lifecycle', () {
    test('1. Buat record di seluruh modul & sinkron ke cloud berhasil', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);

      await sync.syncOnLogin(accountA);

      // Profil
      await const UserProfileService().saveProfile(
        const UserProfile(
          displayName: 'Petani A',
          location: 'Bandung',
        ),
      );

      // SOLAGROW
      const growStorage = SolagrowStorageService();
      await growStorage.savePlants([
        SolagrowPlantRecord.fromJson({
          'id': 'plant_1',
          'name': 'Cabai Blok 1',
          'cropId': 'cabaiMerahBesar',
          'plantingDate': DateTime(2026, 11, 1).toIso8601String(),
          'height': 24.5,
          'note': 'Sehat',
        }),
      ]);

      // SOLAHARVEST
      final prefs = await SharedPreferences.getInstance();
      final harvest1 = HarvestRecord(
        id: 'harvest_1',
        plantName: 'Cabai Blok 1',
        cropId: 'cabaiMerahBesar',
        planId: 'plan_1',
        harvestDate: DateTime(2026, 12, 1),
        weight: 4.5,
        note: 'Panen ke-1',
      );
      await prefs.setString(
        'solaharvest_records',
        jsonEncode([harvest1.toJson()]),
      );
      await CloudSyncService.instance.notifyLocalChange(
        localKey: 'solaharvest_records',
      );

      // SOLACARE
      await CareStorageService().saveRecords([
        CareRecord(
          id: 'care_1',
          plantType: 'Cabai Merah Besar',
          imagePath: '',
          createdAt: DateTime(2026, 12, 1, 9),
          analysisStatus: 'Selesai',
        ),
      ]);

      // SOLASEED
      await const SeedStorageService().saveRecords([
        SeedAnalysisRecord(
          id: 'seed_1',
          plantType: 'Tomat',
          sampleType: SeedSampleType.benihKering,
          imagePath: '',
          createdAt: DateTime(2026, 12, 1, 10),
          analysisStatus: SeedAnalysisStatus.completed,
        ),
      ]);

      // SOLASOIL
      await const SoilStorageService().saveRecord(
        SoilAnalysisRecord(
          id: 'soil_1',
          cropId: SpaceCropId.cabaiMerahBesar,
          input: const SoilInput(cropId: SpaceCropId.cabaiMerahBesar),
          suitabilityScore: 85,
          suitabilityLevel: SoilSuitabilityLevel.sangatSesuai,
          supportingFactors: const ['pH ideal'],
          limitingFactors: const [],
          recommendations: const ['Pertahankan'],
          completeness: SoilDataCompleteness.parsial,
          hasIncompleteData: false,
          analyzedAt: DateTime(2026, 12, 1, 11),
        ),
      );

      // SOLASPACE Manual & AI Garden
      await const SpaceStorageService().upsertRecord(
        SpacePlanRecord(
          id: 'plan_1',
          title: 'Bedengan Utama',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: const SpaceDimensions(lengthCm: 400, widthCm: 200),
          createdAt: DateTime(2026, 11, 1),
        ),
      );
      await const GardenStorageService().saveRecords([
        GardenPlanRecord(
          id: 'garden_1',
          title: 'Teras Depan',
          imagePath: '',
          createdAt: DateTime(2026, 12, 1, 12),
          input: const GardenPlannerInput(),
          analysisStatus: GardenAnalysisStatus.completed,
        ),
      ]);

      // SOLACLIMATE
      await const ClimateHistoryService().recordWeather(
        WeatherData(
          locationLabel: 'Bandung, Jawa Barat',
          cityOrRegency: 'Bandung',
          province: 'Jawa Barat',
          temperatureC: 24.0,
          humidityPercent: 72,
          precipitationMm: 0.0,
          precipitationProbabilityPercent: 15,
          windSpeedKmh: 8.5,
          weatherCode: 1,
          conditionLabel: 'Cerah Berawan',
          observationTime: DateTime(2026, 12, 1, 13),
          fetchedAt: DateTime(2026, 12, 1, 13),
        ),
      );

      // SOLAFARM & SOLALY & CultivationContext
      await const SolaFarmStorageService().saveState(
        const SolaFarmState(xp: 120, solaCoins: 80, waterPoints: 9),
      );
      await const SolalyStorageService().saveMessages([
        SolalyMessage(
          id: 'msg_1',
          role: SolalyMessageRole.user,
          text: 'Cara merawat cabai saat hujan?',
          timestamp: DateTime(2026, 12, 1, 14),
          source: SolalyAnswerSource.userInput,
        ),
      ]);
      await const CultivationContextService().saveContext(
        CultivationContext(
          activeCropId: SpaceCropId.cabaiMerahBesar,
          activePlanId: 'plan_1',
          activePlanTitle: 'Bedengan Utama',
          updatedAt: DateTime(2026, 12, 1, 15),
        ),
      );

      final report = await sync.syncNow();
      expect(report.success, isTrue, reason: report.errorMessage);
      expect(db.rawRows(accountA.userId, 'solagrow_plants').length, 1);
      expect(db.rawRows(accountA.userId, 'solaharvest_records').length, 1);
      expect(db.rawRows(accountA.userId, 'solacare_records').length, 1);
      expect(db.rawRows(accountA.userId, 'solaseed_records').length, 1);
      expect(db.rawRows(accountA.userId, 'solasoil_records').length, 1);
      expect(db.rawRows(accountA.userId, 'solaspace_plans').length, 2);
      expect(db.rawRows(accountA.userId, 'solaclimate_history').length, 1);
      expect(db.rawRows(accountA.userId, 'solaly_messages').length, 1);

      final profileRow = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(profileRow, isNotNull);
      expect(profileRow!['location'], 'Bandung');
      expect(db.rawRows(accountA.userId, 'solafarm_states').length, 1);
      final kvRows = db.rawRows(accountA.userId, 'user_module_kv');
      expect(
        kvRows.any((r) => r['module_key'] == 'solaterra_active_cultivation_v1'),
        isTrue,
      );
    });

    test('2. Edit SolagrowPlantRecord & HarvestRecord pertahankan persistent ID & cropId/planId', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // Edit SolagrowPlantRecord (ubah nama, cropId, plantingDate)
      const growStorage = SolagrowStorageService();
      final plantV1 = SolagrowPlantRecord.fromJson({
        'id': 'plant_stable_id_1',
        'name': 'Cabai Lama',
        'cropId': 'cabaiMerahBesar',
        'plantingDate': DateTime(2026, 10, 1).toIso8601String(),
        'height': 15.0,
      });
      await growStorage.savePlants([plantV1]);
      await sync.syncNow();

      final plantEdited = plantV1.copyWith(
        name: 'Tomat Baru Hasil Edit',
        cropId: SpaceCropId.tomatDeterminate,
        plantingDate: DateTime(2026, 10, 15),
        height: 32.0,
      );
      expect(plantEdited.effectiveId, 'plant_stable_id_1');
      await growStorage.savePlants([plantEdited]);
      final reportPlant = await sync.syncNow();
      expect(reportPlant.success, isTrue);

      final plantCloudRows = db.rawRows(accountA.userId, 'solagrow_plants');
      expect(plantCloudRows.length, 1);
      expect(plantCloudRows.first['client_id'], 'plant_stable_id_1');
      expect(plantCloudRows.first['name'], 'Tomat Baru Hasil Edit');
      expect(plantCloudRows.first['crop_id'], 'tomatDeterminate');

      // Edit HarvestRecord (ubah nama, tanggal, berat, pertahankan id, cropId, planId)
      final prefs = await SharedPreferences.getInstance();
      final h1 = HarvestRecord(
        id: 'harvest_stable_id_1',
        plantName: 'Cabai Blok A',
        cropId: 'cabaiMerahBesar',
        planId: 'plan_cabai_a',
        harvestDate: DateTime(2026, 11, 20),
        weight: 2.0,
        note: 'Awal',
      );
      await prefs.setString('solaharvest_records', jsonEncode([h1.toJson()]));
      await CloudSyncService.instance.notifyLocalChange(
        localKey: 'solaharvest_records',
      );
      await sync.syncNow();

      final hEdited = HarvestRecord(
        id: h1.effectiveId,
        plantName: 'Cabai Merah Besar Blok A Edit',
        cropId: h1.cropId,
        planId: h1.planId,
        harvestDate: DateTime(2026, 11, 25),
        weight: 5.25,
        note: 'Revisi timbangan',
      );
      await prefs.setString(
        'solaharvest_records',
        jsonEncode([hEdited.toJson()]),
      );
      await CloudSyncService.instance.notifyLocalChange(
        localKey: 'solaharvest_records',
      );
      final reportHarvest = await sync.syncNow();
      expect(reportHarvest.success, isTrue);

      final harvestRows = db.rawRows(accountA.userId, 'solaharvest_records');
      expect(harvestRows.length, 1);
      expect(harvestRows.first['client_id'], 'harvest_stable_id_1');
      final payload = Map<String, dynamic>.from(
        harvestRows.first['payload_json'] as Map,
      );
      expect(payload['weight'], 5.25);
      expect(payload['cropId'], 'cabaiMerahBesar');
      expect(payload['planId'], 'plan_cabai_a');

      // Migrasi deterministik untuk data legacy tanpa ID
      await prefs.setString(
        'solagrow_records',
        jsonEncode([
          {
            'name': 'Terong Legacy',
            'cropId': 'terongUngu',
            'plantingDate': '2026-09-01T00:00:00.000',
            'height': 10.0,
          }
        ]),
      );
      final migrated1 = await growStorage.loadPlants();
      final migrated2 = await growStorage.loadPlants();
      expect(migrated1.first.id, isNotEmpty);
      expect(migrated1.first.id, migrated2.first.id);
    });

    test('3. Hapus record sinkron ke cloud (tombstone) & cache kosong tidak menghapus cloud', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // Upload foto modul + simpan 2 CareRecord
      final photoPath1 = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_del_1',
        bytes: pngBytes1,
        fileName: 'leaf1.png',
      );
      expect(photoPath1, isNotNull);
      expect(photos.hasPath(photoPath1!), isTrue);

      final careStorage = CareStorageService();
      await careStorage.saveRecords([
        CareRecord(
          id: 'care_del_1',
          plantType: 'Tomat',
          imagePath: '',
          cloudPhotoPath: photoPath1,
          createdAt: DateTime(2026, 12, 1),
          analysisStatus: 'Selesai',
        ),
        CareRecord(
          id: 'care_keep_2',
          plantType: 'Cabai',
          imagePath: '',
          createdAt: DateTime(2026, 12, 2),
          analysisStatus: 'Selesai',
        ),
      ]);
      await sync.syncNow();
      expect(db.rawRows(accountA.userId, 'solacare_records').length, 2);

      // Simulasi gagal delete -> error TIDAK boleh ditelan & tombstone dipertahankan
      db.failDeletes = true;
      await careStorage.deleteRecord('care_del_1');
      final failedReport = await sync.syncNow();
      expect(failedReport.success, isFalse);
      expect(failedReport.errorMessage, isNotEmpty);
      expect(db.rawRows(accountA.userId, 'solacare_records').length, 2);
      expect(photos.hasPath(photoPath1), isTrue);

      // Retry ketika jaringan kembali pulih -> cloud row & cloud photo terhapus
      db.failDeletes = false;
      final okReport = await sync.syncNow();
      expect(okReport.success, isTrue, reason: okReport.errorMessage);
      expect(okReport.deletedCount, 1);
      final remaining = db.rawRows(accountA.userId, 'solacare_records');
      expect(remaining.length, 1);
      expect(remaining.first['client_id'], 'care_keep_2');
      expect(photos.hasPath(photoPath1), isFalse);

      // Relogin di perangkat bersih -> data terhapus TIDAK hidup kembali ("no resurrection")
      SharedPreferences.setMockInitialValues({});
      final device2Sync = CloudSyncService(gateway: db, photoGateway: photos);
      await device2Sync.syncOnLogin(accountA);
      final reloaded = await careStorage.loadRecords();
      expect(reloaded.map((r) => r.id).toList(), ['care_keep_2']);

      // Safety check: cache lokal kosong TANPA tombstone tidak boleh menghapus data cloud
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('solacare_records');
      await CloudSyncService.instance.notifyLocalChange(
        localKey: 'solacare_records',
        pushImmediately: false,
      );
      await device2Sync.syncNow();
      expect(db.rawRows(accountA.userId, 'solacare_records').length, 1);
    });

    test('4. Sync berulang idempoten: tidak menduplikasi data dan tidak upload foto identik ulang', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await const SolagrowStorageService().savePlants([
        SolagrowPlantRecord.fromJson({
          'id': 'plant_idem_1',
          'name': 'Paprika Merah',
          'cropId': 'paprika',
          'plantingDate': DateTime(2026, 12, 1).toIso8601String(),
          'height': 18.0,
        }),
      ]);

      final r1 = await sync.syncNow();
      expect(r1.success, isTrue);
      expect(photos.uploadCount, 1);
      final savedProfileAfterUpload =
          await const UserProfileService().loadProfile();
      expect(savedProfileAfterUpload.avatarStoragePath, isNotEmpty);

      // Sync ke-2, ke-3, dan syncOnLogin ulang dengan foto lokal sama
      await const UserProfileService().saveProfile(
        savedProfileAfterUpload.copyWith(avatarBase64: base64Encode(pngBytes1)),
      );
      final r2 = await sync.syncNow();
      final r3 = await sync.syncNow();
      final r4 = await sync.syncOnLogin(accountA);
      expect(r2.success && r3.success && r4.success, isTrue);
      expect(photos.uploadCount, 1);
      expect(db.rawRows(accountA.userId, 'solagrow_plants').length, 1);
    });

    test('5. Dua record dengan nama dan tanggal persis sama memiliki ID berbeda dan tersinkron', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      final sameDate = DateTime(2026, 12, 3);
      const growStorage = SolagrowStorageService();
      final plants = growStorage.ensurePlantIds([
        SolagrowPlantRecord.fromJson({
          'name': 'Cabai Rawit Pot',
          'cropId': 'cabaiRawit',
          'plantingDate': sameDate.toIso8601String(),
          'height': 12.0,
        }),
        SolagrowPlantRecord.fromJson({
          'name': 'Cabai Rawit Pot',
          'cropId': 'cabaiRawit',
          'plantingDate': sameDate.toIso8601String(),
          'height': 14.0,
        }),
      ], assignNewIds: true);
      expect(plants[0].id, isNotEmpty);
      expect(plants[1].id, isNotEmpty);
      expect(plants[0].id, isNot(plants[1].id));

      await growStorage.savePlants(plants);

      final h1 = HarvestRecord(
        id: SolagrowHarvestRecord.generateId(),
        plantName: 'Cabai Rawit Pot',
        cropId: 'cabaiRawit',
        harvestDate: sameDate,
        weight: 1.5,
        note: 'Panen 1',
      );
      final h2 = HarvestRecord(
        id: SolagrowHarvestRecord.generateId(),
        plantName: 'Cabai Rawit Pot',
        cropId: 'cabaiRawit',
        harvestDate: sameDate,
        weight: 1.5,
        note: 'Panen 2',
      );
      expect(h1.effectiveId, isNot(h2.effectiveId));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'solaharvest_records',
        jsonEncode([h1.toJson(), h2.toJson()]),
      );
      await CloudSyncService.instance.notifyLocalChange(
        localKey: 'solaharvest_records',
      );

      final report = await sync.syncNow();
      expect(report.success, isTrue);
      expect(db.rawRows(accountA.userId, 'solagrow_plants').length, 2);
      expect(db.rawRows(accountA.userId, 'solaharvest_records').length, 2);

      // Re-login perangkat baru memuat kedua record terpisah (total panen = 3.0 kg)
      SharedPreferences.setMockInitialValues({});
      await CloudSyncService(gateway: db, photoGateway: photos)
          .syncOnLogin(accountA);
      final pulledPlants = await growStorage.loadPlants();
      final pulledHarvests = await growStorage.loadHarvests();
      expect(pulledPlants.length, 2);
      expect(pulledHarvests.length, 2);
      expect(
        pulledHarvests.fold<double>(0, (sum, e) => sum + e.weight),
        3.0,
      );
    });

    testWidgets('6. Upload avatar & foto modul ke bucket privat dan tampil setelah login perangkat baru', (
      tester,
    ) async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      final careCloudPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_img_1',
        bytes: pngBytes1,
        fileName: 'daun.png',
      );
      expect(careCloudPath, '${accountA.userId}/solacare/care_img_1.png');
      await CareStorageService().saveRecords([
        CareRecord(
          id: 'care_img_1',
          plantType: 'Tomat',
          imagePath: '/missing/on/device_b.png',
          cloudPhotoPath: careCloudPath,
          createdAt: DateTime(2026, 12, 3),
          analysisStatus: 'Selesai',
        ),
      ]);
      final uploadReport = await sync.syncNow();
      expect(uploadReport.success, isTrue);

      // Simulasi perangkat baru (tanpa file lokal)
      SharedPreferences.setMockInitialValues({});
      final deviceB = CloudSyncService(gateway: db, photoGateway: photos);
      await deviceB.syncOnLogin(accountA);

      final expectedAvatarPath =
          '${accountA.userId}/avatar/avatar_${CloudPhotoStorageService.computePhotoFingerprint(pngBytes1)}.jpg';
      final loadedProfile = await const UserProfileService().loadProfile();
      expect(loadedProfile.avatarStoragePath, expectedAvatarPath);
      expect(photos.hasPath(expectedAvatarPath), isTrue);
      final loadedCare = await CareStorageService().loadRecords();
      expect(loadedCare.single.cloudPhotoPath, careCloudPath);

      // Render CloudPhotoImage memakai signed URL dari CloudPhotoGateway
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CloudPhotoImage(
              localPath: loadedCare.single.imagePath,
              cloudPhotoPath: loadedCare.single.cloudPhotoPath,
              photoGateway: photos,
              height: 120,
              width: 120,
              placeholder: const Text('missing'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(photos.signedUrlRequests, contains(careCloudPath));
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('7. Gagal upload foto tidak menghapus foto cloud lama dan tetap menahan foto lokal', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // 1) Upload awal berhasil
      final oldCarePath = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_replace_1',
        bytes: pngBytes1,
        fileName: 'awal.png',
      );
      expect(oldCarePath, isNotNull);
      expect(photos.hasPath(oldCarePath!), isTrue);

      final oldAvatarB64 = base64Encode(pngBytes1);
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: oldAvatarB64,
        ),
      );
      await sync.syncNow();
      final profileV1 = await const UserProfileService().loadProfile();
      final oldAvatarCloudPath = profileV1.avatarStoragePath!;
      expect(photos.hasPath(oldAvatarCloudPath), isTrue);

      // 2) Simulasi upload pengganti gagal -> foto cloud lama TIDAK boleh dihapus
      //    dan foto lokal baru (avatarBase64) tetap bertahan di lokal.
      final newAvatarB64 = base64Encode(pngBytes2);
      await const UserProfileService().saveProfile(
        profileV1.copyWith(avatarBase64: newAvatarB64),
      );
      photos.failNextUpload = true;
      await sync.syncNow();
      final profileAfterFail = await const UserProfileService().loadProfile();
      expect(profileAfterFail.avatarBase64, newAvatarB64);
      expect(profileAfterFail.avatarStoragePath, oldAvatarCloudPath);
      expect(photos.hasPath(oldAvatarCloudPath), isTrue);

      photos.failNextUpload = true;
      final failedReplace = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_replace_1_new',
        bytes: pngBytes2,
        fileName: 'baru.png',
        oldCloudPathToReplace: oldCarePath,
      );
      expect(failedReplace, isNull);
      expect(photos.hasPath(oldCarePath), isTrue);
      expect(photos.deletedPaths, isNot(contains(oldCarePath)));

      // 3) Upload pengganti akhirnya berhasil -> foto cloud baru tersimpan,
      //    lalu setelah referensi baru di-commit barulah foto lama dibersihkan.
      final succeededReplace = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_replace_1_new',
        bytes: pngBytes2,
        fileName: 'baru.png',
        oldCloudPathToReplace: oldCarePath,
      );
      expect(
        succeededReplace,
        '${accountA.userId}/solacare/care_replace_1_new.png',
      );
      expect(photos.hasPath(succeededReplace!), isTrue);
      // Sebelum commit ke DB, foto lama belum boleh dihapus.
      expect(photos.hasPath(oldCarePath), isTrue);
      await sync.commitPhotoReplacement(
        oldCloudPath: oldCarePath,
        newCloudPath: succeededReplace,
      );
      expect(photos.hasPath(oldCarePath), isFalse);
    });

    test('8. Re-login, pemulihan data offline vault, dan isolasi lintas akun', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // Account A menambah data dalam kondisi offline (DB gagal write)
      db.failWrites = true;
      await const SolagrowStorageService().savePlants([
        SolagrowPlantRecord.fromJson({
          'id': 'plant_offline_a',
          'name': 'Kentang Offline A',
          'cropId': 'kentangKonsumsi',
          'plantingDate': DateTime(2026, 12, 4).toIso8601String(),
          'height': 20.0,
        }),
      ]);
      final failPush = await sync.pushLocalChanges();
      expect(failPush.success, isFalse);

      // Logout sambil menyimpan offline vault aman untuk Account A
      await sync.clearLocalSessionCacheOnLogout(
        preserveUnsyncedIfDirty: true,
      );
      expect(
        (await const SolagrowStorageService().loadPlants()),
        isEmpty,
      );

      // Account B login pada perangkat yang sama -> terisolasi total dari data A
      db.failWrites = false;
      await sync.syncOnLogin(accountB);
      expect((await const SolagrowStorageService().loadPlants()), isEmpty);
      expect(db.rawRows(accountB.userId, 'solagrow_plants'), isEmpty);

      // Account B logout, Account A login kembali -> data offline A pulih & tersinkron ke cloud
      await sync.clearLocalSessionCacheOnLogout(preserveUnsyncedIfDirty: true);
      final recoverReport = await sync.syncOnLogin(accountA);
      expect(recoverReport.success, isTrue, reason: recoverReport.errorMessage);
      final restoredPlants = await const SolagrowStorageService().loadPlants();
      expect(restoredPlants.map((e) => e.id).toList(), ['plant_offline_a']);
      expect(db.rawRows(accountA.userId, 'solagrow_plants').length, 1);
    });

    testWidgets('9. Offline logout berhasil keluar tanpa error dan menyelamatkan data lokal kotor', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      final auth = _ColdStartAuthGateway(initialAccount: accountA);
      addTearDown(auth.dispose);

      // Simulasi pengguna sedang login pada AuthGate & membuat perubahan offline
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            authGateway: auth,
            cloudSyncService: sync,
            enableWelcomeScreen: false,
            authenticatedBuilder: (context, account, onLogout) => Scaffold(
              body: ElevatedButton(
                key: const Key('offline_logout_btn'),
                onPressed: () => unawaited(onLogout()),
                child: const Text('Keluar'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      db.failWrites = true;
      await CareStorageService().saveRecords([
        CareRecord(
          id: 'care_offline_logout',
          plantType: 'Terong Ungu',
          imagePath: '',
          createdAt: DateTime(2026, 12, 4),
          analysisStatus: 'Selesai',
        ),
      ]);
      expect(await sync.hasPendingLocalChanges(accountA.userId), isTrue);

      // Tekan Keluar saat DB offline: AuthGate tetap logout aman dan cache lokal dibersihkan,
      // sementara perubahan offline disimpan ke vault per-user.
      await tester.tap(find.byKey(const Key('offline_logout_btn')));
      await tester.pumpAndSettle();

      expect(auth.currentAccount, isNull);
      expect(await CareStorageService().loadRecords(), isEmpty);
      expect(tester.takeException(), isNull);

      // Saat online & login ulang, data offline yang tersimpan di vault tersinkron ke cloud
      db.failWrites = false;
      await sync.syncOnLogin(accountA);
      final recovered = await CareStorageService().loadRecords();
      expect(recovered.map((e) => e.id).toList(), ['care_offline_logout']);
      expect(db.rawRows(accountA.userId, 'solacare_records').length, 1);
    });

    testWidgets('10. Cold-start menjaga username konsisten dari DB dan tidak menimpa menjadi user_...', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();

      // Profil di cloud sudah memiliki username resmi ('dadang wahyu')
      await db.upsertRows(
        userId: accountA.userId,
        table: 'user_profiles',
        onConflict: 'user_id',
        rows: [
          {
            'user_id': accountA.userId,
            'email': accountA.email,
            'full_name': 'Dadang Wahyu',
            'username': 'dadang wahyu',
            'location': 'Lembang',
            'farming_goal': 'Panen Optimal',
            'preferences_json': <String, dynamic>{},
          }
        ],
      );

      // Skenario A: Sync dengan metadata AuthAccount username kosong (cold-start sebelum metadata lengkap)
      const coldAuthAccount = AuthAccount(
        userId: 'uid_user_a',
        email: 'petani.a@solaterra.id',
        fullName: 'Dadang Wahyu',
        username: '',
      );
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(coldAuthAccount);

      final cloudProfile = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(cloudProfile!['username'], 'dadang wahyu');
      expect(
        cloudProfile['username'].toString().startsWith('user_'),
        isFalse,
      );
      final localProfile = await const UserProfileService().loadProfile();
      expect(localProfile.displayName, 'Dadang Wahyu');

      // Skenario B: AuthGate memanggil resolveCurrentAccount() saat cold-start
      final auth = _ColdStartAuthGateway(
        initialAccount: coldAuthAccount,
        resolvedAccountOverride: const AuthAccount(
          userId: 'uid_user_a',
          email: 'petani.a@solaterra.id',
          fullName: 'Dadang Wahyu',
          username: 'dadang wahyu',
        ),
      );
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            authGateway: auth,
            cloudSyncService: sync,
            enableWelcomeScreen: false,
            authenticatedBuilder: (context, account, onLogout) => Scaffold(
              body: Text('@${account.username} | ${account.fullName}'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(auth.resolveCallCount, greaterThanOrEqualTo(1));
      expect(auth.currentAccount?.username, 'dadang wahyu');
      expect(find.text('@dadang wahyu | Dadang Wahyu'), findsOneWidget);
    });
  });

  group('BATCH 1.1 — Data Integrity Hotfix Verification', () {
    test('11. Regenerasi visualisasi membuat tombstone lama, hapus foto lama, dan cegah resurrection', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      final tempDir = await Directory.systemTemp.createTemp('solaterra_viz_regen_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final gardenStorage = GardenStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      final vizStorage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );

      final planCloudPhoto = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace',
        recordId: 'garden_plan_1',
        bytes: pngBytes1,
        fileName: 'lokasi.png',
      );
      await gardenStorage.saveRecords([
        GardenPlanRecord(
          id: 'garden_plan_1',
          title: 'Kebun Balkon',
          imagePath: '',
          cloudPhotoPath: planCloudPhoto,
          createdAt: DateTime(2026, 12, 4),
          input: const GardenPlannerInput(),
          analysisStatus: GardenAnalysisStatus.completed,
        ),
      ]);

      final oldBeforePath = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_before',
        recordId: 'viz_old_1',
        bytes: pngBytes1,
        fileName: 'before.png',
      );
      final oldAfterPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_after',
        recordId: 'viz_old_1',
        bytes: pngBytes1,
        fileName: 'after.png',
      );
      await vizStorage.upsertVisualization(
        GardenVisualizationRecord(
          id: 'viz_old_1',
          gardenRecordId: 'garden_plan_1',
          beforeImagePath: '',
          afterImagePath: '',
          cloudBeforePhotoPath: oldBeforePath,
          cloudAfterPhotoPath: oldAfterPath,
          createdAt: DateTime(2026, 12, 4, 10),
          systemName: 'Polybag',
          changeDescription: 'Konsep 1',
          modelUsed: 'gemini-image',
        ),
      );
      await sync.syncNow();

      // Regenerasi visualisasi untuk garden_plan_1 dengan ID baru
      final newAfterPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_after',
        recordId: 'viz_new_2',
        bytes: pngBytes2,
        fileName: 'after2.png',
      );
      await vizStorage.upsertVisualization(
        GardenVisualizationRecord(
          id: 'viz_new_2',
          gardenRecordId: 'garden_plan_1',
          beforeImagePath: '',
          afterImagePath: '',
          cloudBeforePhotoPath: planCloudPhoto,
          cloudAfterPhotoPath: newAfterPath,
          createdAt: DateTime(2026, 12, 4, 11),
          systemName: 'Polybag',
          changeDescription: 'Konsep 2',
          modelUsed: 'gemini-image',
        ),
      );

      final regenSync = await sync.syncNow();
      expect(regenSync.success, isTrue, reason: regenSync.errorMessage);
      expect(regenSync.deletedCount, 1);

      // Pastikan visualisasi lama & foto lamanya bersih, sementara viz baru + plan induk utuh
      final spaceRows = db.rawRows(accountA.userId, 'solaspace_plans');
      final vizRows = spaceRows
          .where((r) => r['plan_kind'] == 'ai_garden_visualization')
          .toList();
      expect(vizRows.length, 1);
      expect(vizRows.single['client_id'], 'viz_new_2');
      expect(photos.hasPath(oldBeforePath!), isFalse);
      expect(photos.hasPath(oldAfterPath!), isFalse);
      expect(photos.hasPath(planCloudPhoto!), isTrue);
      expect(photos.hasPath(newAfterPath!), isTrue);

      // Relogin di perangkat baru -> hanya viz_new_2 yang dimuat
      SharedPreferences.setMockInitialValues({});
      await CloudSyncService(gateway: db, photoGateway: photos)
          .syncOnLogin(accountA);
      final pulledViz = await vizStorage.loadAll();
      expect(pulledViz.map((v) => v.id).toList(), ['viz_new_2']);
    });

    test('12. Menghapus GardenPlanRecord otomatis menghapus visualisasi terkait & semua foto cloud tanpa orphan', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      final tempDir = await Directory.systemTemp.createTemp('solaterra_garden_del_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final gardenStorage = GardenStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      final vizStorage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );

      final planCloud = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace',
        recordId: 'plan_del_cascade',
        bytes: pngBytes1,
      );
      final vizBefore = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_before',
        recordId: 'viz_cascade_1',
        bytes: pngBytes1,
      );
      final vizAfter = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_after',
        recordId: 'viz_cascade_1',
        bytes: pngBytes2,
      );

      await gardenStorage.saveRecords([
        GardenPlanRecord(
          id: 'plan_del_cascade',
          title: 'Halaman Belakang',
          imagePath: '',
          cloudPhotoPath: planCloud,
          createdAt: DateTime(2026, 12, 4),
          input: const GardenPlannerInput(),
          analysisStatus: GardenAnalysisStatus.completed,
        ),
      ]);
      await vizStorage.upsertVisualization(
        GardenVisualizationRecord(
          id: 'viz_cascade_1',
          gardenRecordId: 'plan_del_cascade',
          beforeImagePath: '',
          afterImagePath: '',
          cloudBeforePhotoPath: vizBefore,
          cloudAfterPhotoPath: vizAfter,
          createdAt: DateTime(2026, 12, 4),
          systemName: 'Rak Vertikal',
          changeDescription: 'Konsep cascade',
          modelUsed: 'gemini-image',
        ),
      );
      await sync.syncNow();
      expect(db.rawRows(accountA.userId, 'solaspace_plans').length, 2);

      // Hapus GardenPlanRecord -> harus ikut men-tombstone GardenVisualizationRecord
      await gardenStorage.deleteRecord('plan_del_cascade');
      final report = await sync.syncNow();
      expect(report.success, isTrue, reason: report.errorMessage);
      expect(report.deletedCount, 2);

      expect(db.rawRows(accountA.userId, 'solaspace_plans'), isEmpty);
      expect(photos.hasPath(planCloud!), isFalse);
      expect(photos.hasPath(vizBefore!), isFalse);
      expect(photos.hasPath(vizAfter!), isFalse);

      // Relogin di perangkat bersih tidak memunculkan kembali
      SharedPreferences.setMockInitialValues({});
      await CloudSyncService(gateway: db, photoGateway: photos)
          .syncOnLogin(accountA);
      expect(await gardenStorage.loadRecords(), isEmpty);
      expect(await vizStorage.loadAll(), isEmpty);
    });

    test('13. Penggantian avatar sukses (dengan avatarStoragePath kosong lokal) hapus avatar lama setelah upsert DB', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // Upload avatar awal
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      expect(photos.hasPath(oldPath), isTrue);

      // Simulasi user memilih foto baru lewat ProfilePage (avatarStoragePath & hash di-clear lokal)
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes2),
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );
      final replaceReport = await sync.syncNow();
      expect(replaceReport.success, isTrue, reason: replaceReport.errorMessage);

      final updatedProfile = await const UserProfileService().loadProfile();
      final newPath = updatedProfile.avatarStoragePath!;
      expect(newPath, isNot(oldPath));
      expect(newPath.startsWith('${accountA.userId}/avatar/'), isTrue);
      expect(photos.hasPath(newPath), isTrue);
      expect(photos.hasPath(oldPath), isFalse);
      expect(photos.deletedPaths, contains(oldPath));

      final cloudRow = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(cloudRow!['avatar_storage_path'], newPath);

      // Keamanan lintas user: path milik akun B pada existingProfileRow tidak pernah dihapus oleh akun A
      const foreignPath = 'uid_user_b/avatar/secret_other.jpg';
      photos.files[foreignPath] = pngBytes1;
      await db.upsertRows(
        userId: accountA.userId,
        table: 'user_profiles',
        onConflict: 'user_id',
        rows: [
          {
            'full_name': 'Petani A',
            'username': 'petani a',
            'email': accountA.email,
            'avatar_storage_path': foreignPath,
          },
        ],
      );
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      expect(photos.hasPath(foreignPath), isTrue);
    });

    test('14. Gagal upload atau gagal upsert DB saat ganti avatar menjaga foto cloud lama & foto lokal tetap aman', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      expect(photos.hasPath(oldPath), isTrue);

      // A. Simulasi user ganti foto (avatarStoragePath lokal kosong) lalu UPLOAD Storage GAGAL
      final newAvatarB64 = base64Encode(pngBytes2);
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: newAvatarB64,
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );
      photos.failNextUpload = true;
      final failUploadReport = await sync.syncNow();
      expect(failUploadReport.errorMessage, isNotEmpty);

      // Foto lama tetap di Storage DAN tetap di user_profiles.avatar_storage_path DB!
      expect(photos.hasPath(oldPath), isTrue);
      expect(photos.deletedPaths, isNot(contains(oldPath)));
      final dbRowAfterUploadFail = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(dbRowAfterUploadFail!['avatar_storage_path'], oldPath);
      final localAfterUploadFail =
          await const UserProfileService().loadProfile();
      expect(localAfterUploadFail.avatarBase64, newAvatarB64);

      // B. Upload Storage sukses, namun UPSERT DB gagal -> foto lama TIDAK boleh dihapus sebelum DB sukses
      db.failWrites = true;
      final failUpsertReport = await sync.pushLocalChanges();
      expect(failUpsertReport.success, isFalse);
      expect(photos.hasPath(oldPath), isTrue);
      expect(photos.deletedPaths, isNot(contains(oldPath)));

      // Setelah jaringan DB pulih -> upsert berhasil
      db.failWrites = false;
      final okReport = await sync.syncNow();
      expect(okReport.success, isTrue, reason: okReport.errorMessage);
    });

    test('15. Filter plan_kind pada deleteRow menjaga record plan_kind lain & error hapus tidak ditelan', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      // Masukkan 3 jenis record dengan client_id identik namun plan_kind berbeda
      await db.upsertRows(
        userId: accountA.userId,
        table: 'solaspace_plans',
        onConflict: 'user_id,client_id,plan_kind',
        rows: [
          {
            'client_id': 'shared_space_id',
            'plan_kind': 'manual',
            'payload_json': SpacePlanRecord(
              id: 'shared_space_id',
              title: 'Rencana Manual',
              cropId: SpaceCropId.cabaiMerahBesar,
              method: SpaceCultivationMethod.bedengan,
              dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
              createdAt: DateTime(2026, 12, 1),
            ).toJson(),
          },
          {
            'client_id': 'shared_space_id',
            'plan_kind': 'ai_garden',
            'payload_json': GardenPlanRecord(
              id: 'shared_space_id',
              title: 'AI Garden Shared',
              imagePath: '',
              createdAt: DateTime(2026, 12, 1),
              input: const GardenPlannerInput(),
              analysisStatus: GardenAnalysisStatus.completed,
            ).toJson(),
          },
        ],
      );

      final vizPhoto = await sync.uploadModulePhotoBytes(
        moduleName: 'solaspace_viz_after',
        recordId: 'shared_space_id',
        bytes: pngBytes1,
      );
      final tempDir = await Directory.systemTemp.createTemp('solaterra_kind_filter_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final vizStorage = GardenVisualizationStorageService(
        baseDirectoryProvider: () async => tempDir,
      );
      await vizStorage.upsertVisualization(
        GardenVisualizationRecord(
          id: 'shared_space_id',
          gardenRecordId: 'parent_99',
          beforeImagePath: '',
          afterImagePath: '',
          cloudAfterPhotoPath: vizPhoto,
          createdAt: DateTime(2026, 12, 1),
          systemName: 'Polybag',
          changeDescription: 'Shared ID viz',
          modelUsed: 'gemini-image',
        ),
      );
      await sync.syncNow();
      expect(db.rawRows(accountA.userId, 'solaspace_plans').length, 3);

      // Ganti visualisasi 'shared_space_id' -> tombstone hanya untuk plan_kind: 'ai_garden_visualization'
      await vizStorage.upsertVisualization(
        GardenVisualizationRecord(
          id: 'viz_replacement_2',
          gardenRecordId: 'parent_99',
          beforeImagePath: '',
          afterImagePath: '',
          createdAt: DateTime(2026, 12, 2),
          systemName: 'Polybag',
          changeDescription: 'Replacement',
          modelUsed: 'gemini-image',
        ),
      );

      // Pertama uji: jika deletePrivatePhoto gagal, sync HARUS gagal (error tidak ditelan)
      photos.failAllDeletes = true;
      final failDeletePhotoReport = await sync.syncNow();
      expect(failDeletePhotoReport.success, isFalse);
      expect(failDeletePhotoReport.errorMessage, isNotEmpty);

      // Pulihkan Storage delete -> sync berhasil, HANYA 'ai_garden_visualization' yang terhapus
      photos.failAllDeletes = false;
      final okReport = await sync.syncNow();
      expect(okReport.success, isTrue, reason: okReport.errorMessage);
      expect(
        db.deletedLog.any(
          (d) =>
              d.table == 'solaspace_plans' &&
              d.clientId == 'shared_space_id' &&
              d.planKind == 'ai_garden_visualization',
        ),
        isTrue,
      );

      final remainingKinds = db
          .rawRows(accountA.userId, 'solaspace_plans')
          .map((r) => '${r['plan_kind']}|${r['client_id']}')
          .toSet();
      expect(remainingKinds.contains('manual|shared_space_id'), isTrue);
      expect(remainingKinds.contains('ai_garden|shared_space_id'), isTrue);
      expect(
        remainingKinds.contains('ai_garden_visualization|shared_space_id'),
        isFalse,
      );
      expect(remainingKinds.contains('ai_garden_visualization|viz_replacement_2'), isTrue);
      expect(photos.hasPath(vizPhoto!), isFalse);
    });
  });

  group('BATCH 1.2 — Avatar Retry Safety Hotfix', () {
    test('16. Upload dan upsert berhasil -> avatar baru tersimpan & avatar lama dibersihkan tanpa sisa pending', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      expect(photos.hasPath(oldPath), isTrue);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes2),
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );
      final report = await sync.syncNow();
      expect(report.success, isTrue, reason: report.errorMessage);

      final updated = await const UserProfileService().loadProfile();
      final newPath = updated.avatarStoragePath!;
      expect(newPath, isNot(oldPath));
      expect(photos.hasPath(newPath), isTrue);
      expect(photos.hasPath(oldPath), isFalse);
      expect(await sync.pendingAvatarCleanupPaths(accountA.userId), isEmpty);
    });

    test('17. Upload avatar baru gagal -> avatar lama & seluruh referensinya tetap aman', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;

      final newB64 = base64Encode(pngBytes2);
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: newB64,
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );
      photos.failNextUpload = true;
      final report = await sync.syncNow();
      expect(report.errorMessage, isNotEmpty);

      expect(photos.hasPath(oldPath), isTrue);
      expect(photos.deletedPaths, isNot(contains(oldPath)));
      expect(await sync.pendingAvatarCleanupPaths(accountA.userId), isEmpty);
      final dbRow = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(dbRow!['avatar_storage_path'], oldPath);
      final localProfile = await const UserProfileService().loadProfile();
      expect(localProfile.avatarBase64, newB64);
      expect(localProfile.avatarStoragePath, oldPath);
    });

    test('18 & 19. Upload berhasil lalu upsert DB gagal -> path lama tetap terlacak, retry membersihkan avatar lama & tidak berulang', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      final deleteCallsBefore = photos.deleteCount;

      // Ganti foto lalu gagalkan upsert DB setelah Storage upload berhasil
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes2),
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );
      db.failWrites = true;
      final failedUpsertReport = await sync.pushLocalChanges();
      expect(failedUpsertReport.success, isFalse);

      // Verifikasi Test 3: foto lama belum dihapus & path lama terlacak persisten
      final newPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      expect(newPath, isNot(oldPath));
      expect(photos.hasPath(newPath), isTrue);
      expect(photos.hasPath(oldPath), isTrue);
      expect(photos.deleteCount, deleteCallsBefore);
      expect(
        await sync.pendingAvatarCleanupPaths(accountA.userId),
        [oldPath],
      );
      expect(await sync.hasPendingLocalChanges(accountA.userId), isTrue);

      // Simulasikan retry dengan instance baru (seperti app restart) saat DB pulih -> Test 4
      db.failWrites = false;
      final restartedSync = CloudSyncService(gateway: db, photoGateway: photos);
      final retryReport = await restartedSync.syncNow(accountA);
      expect(retryReport.success, isTrue, reason: retryReport.errorMessage);

      final dbRowAfterRetry = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(dbRowAfterRetry!['avatar_storage_path'], newPath);
      expect(photos.hasPath(newPath), isTrue);
      expect(photos.hasPath(oldPath), isFalse);
      expect(
        await restartedSync.pendingAvatarCleanupPaths(accountA.userId),
        isEmpty,
      );

      // Sync ulang berikutnya tidak menghapus lagi
      final deletesAfterCleanup = photos.deleteCount;
      final repeatReport = await restartedSync.syncNow(accountA);
      expect(repeatReport.success, isTrue);
      expect(photos.deleteCount, deletesAfterCleanup);
    });

    test('20. Penghapusan avatar lama gagal -> pending cleanup tetap tersedia & berhasil di-retry kemudian', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes1),
        ),
      );
      await sync.syncNow();
      final oldPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;

      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes2),
          avatarStoragePath: null,
          avatarSyncHash: null,
        ),
      );

      photos.failAllDeletes = true;
      final failCleanupReport = await sync.syncNow();
      expect(failCleanupReport.success, isFalse);
      expect(failCleanupReport.errorMessage, isNotEmpty);

      // Avatar baru sudah tersimpan di DB, tapi avatar lama masih pending cleanup
      final newPath =
          (await const UserProfileService().loadProfile()).avatarStoragePath!;
      final dbRow = await db.fetchSingle(
        userId: accountA.userId,
        table: 'user_profiles',
      );
      expect(dbRow!['avatar_storage_path'], newPath);
      expect(photos.hasPath(oldPath), isTrue);
      expect(
        await sync.pendingAvatarCleanupPaths(accountA.userId),
        [oldPath],
      );
      expect(await sync.hasPendingLocalChanges(accountA.userId), isTrue);

      // Storage delete pulih -> retry membersihkan oldPath & mengosongkan pending cleanup
      photos.failAllDeletes = false;
      final retryReport = await sync.syncNow();
      expect(retryReport.success, isTrue, reason: retryReport.errorMessage);
      expect(photos.hasPath(oldPath), isFalse);
      expect(await sync.pendingAvatarCleanupPaths(accountA.userId), isEmpty);
    });

    test('21. Path milik pengguna lain tidak pernah masuk pending cleanup ataupun dihapus', () async {
      final db = _Batch1InMemoryCloudDb();
      final photos = _Batch1InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      const foreignPath = 'uid_user_b/avatar/avatar_rahasia.jpg';
      photos.files[foreignPath] = pngBytes1;

      // 1) Suntikkan path asing langsung ke SharedPreferences pending cleanup akun A
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'solaterra_pending_avatar_cleanup_${accountA.userId}',
        jsonEncode([foreignPath]),
      );
      expect(await sync.pendingAvatarCleanupPaths(accountA.userId), isEmpty);

      // 2) Path asing di existingProfileRow juga diabaikan saat ganti avatar
      await db.upsertRows(
        userId: accountA.userId,
        table: 'user_profiles',
        onConflict: 'user_id',
        rows: [
          {
            'full_name': 'Petani A',
            'username': 'petani a',
            'email': accountA.email,
            'avatar_storage_path': foreignPath,
          },
        ],
      );
      await const UserProfileService().saveProfile(
        UserProfile(
          displayName: 'Petani A',
          avatarBase64: base64Encode(pngBytes2),
        ),
      );
      final report = await sync.syncNow();
      expect(report.success, isTrue, reason: report.errorMessage);
      expect(photos.hasPath(foreignPath), isTrue);
      expect(photos.deletedPaths, isNot(contains(foreignPath)));
    });
  });
}
