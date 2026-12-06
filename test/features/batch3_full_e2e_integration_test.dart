import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/solacare/services/care_ai_config.dart';
import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/services/solafarm_controller.dart';
import 'package:solaterra/features/solafarm/services/solafarm_storage_service.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_config.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_config.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_config.dart';

class _Batch3CloudDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, dynamic>>> _tables = {};

  @override
  bool get isAvailable => true;

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    final t = _tables.putIfAbsent(table, () => {});
    for (final row in rows) {
      final copy = Map<String, dynamic>.from(row)..['user_id'] = userId;
      final key = (table == 'user_profiles' || table == 'solafarm_states')
          ? userId
          : table == 'user_module_kv'
              ? '$userId|${copy['module_key']}'
              : table == 'solaspace_plans'
                  ? '$userId|${copy['client_id']}|${copy['plan_kind']}'
                  : '$userId|${copy['client_id']}';
      t[key] = copy;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = false,
  }) async {
    final t = _tables[table];
    if (t == null) return const [];
    return t.values
        .where((r) => r['user_id'] == userId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    final rows = await fetchRows(userId: userId, table: table);
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {}
}

class _Batch3PhotoGateway implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};

  @override
  bool get isAvailable => true;

  @override
  Future<String?> uploadPrivatePhoto({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async {
    final p = '$userId/$moduleName/$recordId.jpg';
    files[p] = bytes;
    return p;
  }

  @override
  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  }) async =>
      files.containsKey(storagePath) ? 'https://signed.local/$storagePath' : null;

  @override
  Future<Uint8List?> downloadPrivatePhotoBytes(String storagePath) async =>
      files[storagePath];

  @override
  Future<void> deletePrivatePhoto(String storagePath) async {
    files.remove(storagePath);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('BATCH 3 — Semua endpoint AI Worker terhubung konsisten melalui SOLATERRA_AI_BASE_URL', () {
    const base = 'https://solacare-worker.example.workers.dev/';
    expect(
      CareAiConfig.resolveEndpointUrl(explicitEndpoint: '', sharedBaseUrl: base),
      'https://solacare-worker.example.workers.dev/analyze',
    );
    expect(
      SeedAiConfig.resolveEndpointUrl(explicitEndpoint: '', sharedBaseUrl: base),
      'https://solacare-worker.example.workers.dev/seed-analyze',
    );
    expect(
      SolalyAiConfig.resolveEndpointUrl(explicitEndpoint: '', sharedBaseUrl: base),
      'https://solacare-worker.example.workers.dev/solaly-chat',
    );
    expect(
      GardenAiConfig.resolveEndpointUrl(explicitEndpoint: '', sharedBaseUrl: base),
      'https://solacare-worker.example.workers.dev/garden-analyze',
    );
    expect(
      GardenAiConfig.resolveVisualizeEndpointUrl(
        explicitVisualizeEndpoint: '',
        sharedBaseUrl: base,
      ),
      'https://solacare-worker.example.workers.dev/garden-visualize',
    );
  });

  test('BATCH 3 — SOLAFARM anti-manipulasi jam perangkat, anti-double-reward, & sinkronisasi lintas perangkat', () async {
    var currentNow = DateTime(2026, 12, 6, 10, 0);
    SharedPreferences.setMockInitialValues({});

    final controller = SolaFarmController(
      storage: const SolaFarmStorageService(),
      clock: () => currentNow,
    );
    await controller.initialize();
    expect(controller.state.missionDateKey, '2026-12-06');

    // Tanam & siram + jawab kuis -> pastikan reward tidak bisa digandakan
    final plantRes = await controller.plantSeed(FarmSeedId.cabai);
    expect(plantRes.success, isTrue);

    final quiz = SolaFarmCatalog.educationTopics.first.quiz;
    final q1 = await controller.submitQuizAnswer(
      quiz: quiz,
      selectedIndex: quiz.correctIndex,
    );
    expect(q1.rewardGranted, isTrue);
    final xpAfterFirstQuiz = controller.state.xp;

    final q2 = await controller.submitQuizAnswer(
      quiz: quiz,
      selectedIndex: quiz.correctIndex,
    );
    expect(q2.rewardGranted, isFalse);
    expect(controller.state.xp, xpAfterFirstQuiz);

    // Simulasikan pengguna memundurkan jam perangkat ke 2026-12-05 -> misi harian TIDAK boleh reset
    currentNow = DateTime(2026, 12, 5, 9, 0);
    final rollbackController = SolaFarmController(
      storage: const SolaFarmStorageService(),
      clock: () => currentNow,
    );
    await rollbackController.initialize();
    expect(rollbackController.state.missionDateKey, '2026-12-06');
    expect(rollbackController.state.missionProgressMap['daily_quiz_3'], 1);

    // Simulasikan hari benar-benar maju ke 2026-12-07 -> misi harian reset aman, XP & tanaman tetap utuh
    currentNow = DateTime(2026, 12, 7, 8, 0);
    final nextDayController = SolaFarmController(
      storage: const SolaFarmStorageService(),
      clock: () => currentNow,
    );
    await nextDayController.initialize();
    expect(nextDayController.state.missionDateKey, '2026-12-07');
    expect(nextDayController.state.missionProgressMap['daily_quiz_3'], isNull);
    expect(nextDayController.state.xp, xpAfterFirstQuiz);
    expect(nextDayController.state.activePlant?.seedId, FarmSeedId.cabai);
  });

  test('BATCH 3 — Integrasi sinkronisasi penuh SOLASEED, SOLACARE, SOLALY, SOLASPACE, & SOLAFARM lintas perangkat', () async {
    const userA = AuthAccount(
      userId: 'uid_b3_a',
      email: 'b3a@example.com',
      fullName: 'Petani B3',
      username: 'petani_b3',
    );
    const userB = AuthAccount(
      userId: 'uid_b3_b',
      email: 'b3b@example.com',
      fullName: 'Petani Lain',
      username: 'petani_lain',
    );

    final db = _Batch3CloudDb();
    final storage = _Batch3PhotoGateway();

    // Perangkat A punya data untuk semua 5 fitur
    SharedPreferences.setMockInitialValues({
      'solaseed_records_v1': jsonEncode([
        {'id': 'seed_1', 'plantType': 'Cabai', 'createdAt': '2026-12-06T08:00:00Z'}
      ]),
      'solacare_records': jsonEncode([
        {'id': 'care_1', 'plantType': 'Tomat', 'createdAt': '2026-12-06T08:05:00Z'}
      ]),
      'solaly_conversations_v1': jsonEncode([
        {
          'id': 'msg_1',
          'role': 'user',
          'text': 'Kenapa daun cabai keriting?',
          'timestamp': '2026-12-06T08:10:00Z',
          'source': 'userInput',
        }
      ]),
      'solaspace_ai_garden_visualizations': jsonEncode([
        {
          'id': 'viz_1',
          'createdAt': '2026-12-06T08:15:00Z',
          'cloudAfterPhotoPath': 'uid_b3_a/solaspace_viz_after/viz_1.jpg',
        }
      ]),
      'solafarm_state_v1': jsonEncode(
        const SolaFarmState(xp: 150, solaCoins: 80).toJson(),
      ),
    });

    final syncA = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    final resA = await syncA.syncOnLogin(userA);
    expect(resA.success, isTrue);

    // Perangkat B login sebagai userA -> seluruh data 5 fitur termuat
    SharedPreferences.setMockInitialValues({});
    final syncB = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    final resB = await syncB.syncOnLogin(userA);
    expect(resB.success, isTrue);
    final prefsB = await SharedPreferences.getInstance();
    expect(prefsB.getString('solaseed_records_v1'), contains('seed_1'));
    expect(prefsB.getString('solacare_records'), contains('care_1'));
    expect(prefsB.getString('solaly_conversations_v1'), contains('msg_1'));
    expect(
      prefsB.getString('solaspace_ai_garden_visualizations'),
      contains('viz_1'),
    );
    expect(prefsB.getString('solafarm_state_v1'), contains('"xp":150'));

    // UserB login -> terisolasi total
    SharedPreferences.setMockInitialValues({});
    final syncOther = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncOther.syncOnLogin(userB);
    final prefsOther = await SharedPreferences.getInstance();
    expect(prefsOther.getString('solaseed_records_v1'), isNull);
    expect(prefsOther.getString('solacare_records'), isNull);
    expect(prefsOther.getString('solaly_conversations_v1'), isNull);
    expect(prefsOther.getString('solaspace_ai_garden_visualizations'), isNull);
    expect(prefsOther.getString('solafarm_state_v1'), isNull);
  });
}
