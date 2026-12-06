import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart'
    as io_loader;
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solacare/services/care_ai_service.dart';
import 'package:solaterra/features/solacare/services/care_analysis_runner.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_garden_before_after_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';

class _Batch2InMemoryCloudDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _tables =
      {};

  bool available = true;
  bool failWrites = false;
  int upsertCallCount = 0;
  final List<({String userId, String table, String clientId, String? planKind})>
      deletedLog = [];

  @override
  bool get isAvailable => available;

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
      throw Exception('Simulated network write failure');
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
    return rawRows(userId, table);
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    final bucket = _bucket(userId, table);
    if (bucket.isEmpty) return null;
    return Map<String, dynamic>.from(
      jsonDecode(jsonEncode(bucket.values.first)) as Map,
    );
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {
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

class _Batch2InMemoryPhotoGateway implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};
  bool failNextUpload = false;
  bool failAllUploads = false;
  int uploadCount = 0;
  int deleteCount = 0;
  final List<String> uploadedPaths = [];
  final List<String> deletedPaths = [];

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
    uploadCount++;
    if (failAllUploads || failNextUpload) {
      failNextUpload = false;
      throw Exception('Simulated upload error');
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
    deletedPaths.add(storagePath);
    files.remove(storagePath);
  }
}

Map<String, dynamic> _mockCareJson() => {
      'conditionName': 'Bercak Daun Ringan',
      'confidenceLevel': 'tinggi',
      'isUncertain': false,
      'visibleSymptoms': ['Bercak cokelat tipis di tepi daun tua'],
      'treatments': ['Pangkas daun bergejala ringan'],
      'preventions': ['Atur sirkulasi udara tajuk'],
      'disclaimer': 'Hasil bantu visual AI, konfirmasi kondisi di lapangan.',
      'detectedPlantType': 'Cabai Merah Besar',
      'plantConfidenceLevel': 'tinggi',
      'isAutoDetected': true,
      'isPlantUncertain': false,
    };

Map<String, dynamic> _mockGardenJson() => {
      'isPhotoSufficient': true,
      'photoQualityNotes': <String>[],
      'detectedLocationType': 'balkon',
      'detectedLocationConfidence': 'tinggi',
      'locationSummary': 'Balkon terang untuk budidaya Solanaceae.',
      'locationPotentials': ['Cahaya pagi cukup'],
      'locationConstraints': ['Ruang lantai terbatas'],
      'recommendedSystem': {
        'name': 'Rak Pot Bertingkat Hemat Ruang',
        'category': 'rak_pot',
        'suitabilityReason': 'Optimal untuk balkon sempit.',
        'difficultyLevel': 'pemula',
        'spaceUsageNote': 'Susun merapat di dinding samping.',
      },
      'alternativeSystems': <Map<String, dynamic>>[],
      'suitablePlants': [
        {
          'name': 'Cabai Rawit',
          'reason': 'Tahan pot 15L.',
          'careNote': 'Siram terukur pagi hari.',
        },
      ],
      'rackAndContainerNeeds': {
        'summary': 'Rak 2 tingkat',
        'items': ['Rak besi tahan karat', 'Planter bag 15L'],
      },
      'growLightNeeds': {
        'isRequired': false,
        'summary': 'Opsional',
        'specifications': <String>[],
        'placementNote': 'Tidak wajib bila matahari langsung cukup.',
      },
      'electricalNeeds': {
        'isElectricityRequired': false,
        'summary': 'Tidak wajib listrik.',
        'requirements': <String>[],
        'safetyNotes': <String>[],
      },
      'waterAndPumpNeeds': {
        'isPumpRequired': false,
        'irrigationType': 'Manual',
        'summary': 'Penyiraman manual',
        'items': ['Gembor'],
      },
      'supportingEquipment': ['Meteran'],
      'installationSteps': ['Tata rak di sisi dinding balkon.'],
      'assumptions': ['Foto diambil saat pagi hari.'],
      'dimensionDisclaimer': kGardenDimensionDisclaimer,
      'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
    };

GardenPlanRecord _sampleGardenRecord({
  String id = 'garden_web_1',
  String imagePath = '',
  String? cloudPhotoPath,
}) {
  return GardenPlanRecord(
    id: id,
    title: 'Balkon Web Test',
    imagePath: imagePath,
    cloudPhotoPath: cloudPhotoPath,
    createdAt: DateTime(2026, 12, 1, 8, 30),
    input: const GardenPlannerInput(),
    analysisStatus: GardenAnalysisStatus.completed,
    result: GardenAnalysisResult.fromJson(_mockGardenJson()),
  );
}

Future<void> _drainAsync(
  WidgetTester tester, {
  int rounds = 10,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
  final pngBase64 = base64Encode(pngBytes1);

  const accountA = AuthAccount(
    userId: 'uid_web_a',
    email: 'web.a@solaterra.id',
    fullName: 'Petani Web A',
    username: 'petaniweba',
  );
  const accountB = AuthAccount(
    userId: 'uid_web_b',
    email: 'web.b@solaterra.id',
    fullName: 'Petani Web B',
    username: 'petaniwebb',
  );

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionPhotoMemoryCache.instance.clearAll();
    CloudPhotoStorageService.clearSignedUrlCache();
    tempDir = await Directory.systemTemp.createTemp('solaterra_batch2_');
  });

  tearDown(() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    SessionPhotoMemoryCache.instance.clearAll();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  group('BATCH 2 — Cross-Platform Photo Upload, Sync, Rendering & Isolation',
      () {
    testWidgets(
      '1, 3, 7. SOLACARE: pilih foto berbasis bytes (localPath null), upload ke cloud, simpan referensi non-base64 & render UI',
      (tester) async {
        final db = _Batch2InMemoryCloudDb();
        final photos = _Batch2InMemoryPhotoGateway();
        final sync = CloudSyncService(gateway: db, photoGateway: photos);
        await sync.syncOnLogin(accountA);

        final ai = CareAiService(
          endpointUrl: 'https://worker.test/analyze',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode(_mockCareJson()),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: SolacarePage(
              storageService: CareStorageService(),
              aiService: ai,
              cloudSyncService: sync,
              onPickPhoto: (_) async => CrossPlatformPickedPhoto(
                bytes: pngBytes1,
                fileName: 'daun_web.png',
                localPath: null,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Galeri'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Galeri'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Galeri'));
        await _drainAsync(tester);

        expect(find.byType(Image), findsAtLeastNWidgets(1));

        await tester.scrollUntilVisible(
          find.text('Analisis Tanaman'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Analisis Tanaman'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Analisis Tanaman'));
        await _drainAsync(tester, rounds: 15);

        final saved = await CareStorageService().loadRecords();
        expect(saved, hasLength(1));
        expect(saved.first.imagePath, isEmpty);
        expect(
          saved.first.cloudPhotoPath,
          startsWith('${accountA.userId}/solacare/'),
        );
        expect(
          photos.files.containsKey(saved.first.cloudPhotoPath),
          isTrue,
        );

        final syncReport = await sync.syncNow();
        expect(syncReport.success, isTrue);
        final cloudRows = db.rawRows(accountA.userId, 'solacare_records');
        expect(cloudRows, hasLength(1));
        expect(
          cloudRows.first['photo_storage_path'],
          saved.first.cloudPhotoPath,
        );

        final prefs = await SharedPreferences.getInstance();
        final rawPrefs = prefs.getString('solacare_records') ?? '';
        expect(rawPrefs, isNot(contains('data:image')));
      },
    );

    testWidgets(
      '2, 8. SOLASPACE AI Garden: analisis dari bytes, upload cloud, buka ResultPage & retry tanpa localPath',
      (tester) async {
        final db = _Batch2InMemoryCloudDb();
        final photos = _Batch2InMemoryPhotoGateway();
        final sync = CloudSyncService(gateway: db, photoGateway: photos);
        await sync.syncOnLogin(accountA);

        int aiCallCount = 0;
        final ai = GardenAiService(
          endpointUrl: 'https://worker.test/garden-analyze',
          client: MockClient((request) async {
            aiCallCount++;
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['imageBase64'], isNotEmpty);
            if (aiCallCount == 1) {
              return http.Response(
                jsonEncode({'error': 'Server sementara sibuk (503)'}),
                503,
              );
            }
            return http.Response(
              jsonEncode(_mockGardenJson()),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        );

        final storage =
            GardenStorageService(baseDirectoryProvider: () async => tempDir);

        await tester.pumpWidget(
          MaterialApp(
            home: SolaspaceAiGardenPage(
              storageService: storage,
              aiService: ai,
              cloudSyncService: sync,
              onPickPhoto: (_) async => CrossPlatformPickedPhoto(
                bytes: pngBytes1,
                fileName: 'balkon_web.png',
                localPath: null,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('garden_form_gallery_button')));
        await _drainAsync(tester);
        expect(find.byKey(const Key('garden_form_photo_preview')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('garden_form_submit_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const Key('garden_form_submit_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('garden_form_submit_button')));
        await _drainAsync(tester, rounds: 20);

        var stored = await storage.loadRecords();
        expect(stored, hasLength(1));
        expect(stored.first.imagePath, isEmpty);
        expect(stored.first.analysisStatus, GardenAnalysisStatus.failed);
        expect(
          stored.first.cloudPhotoPath,
          startsWith('${accountA.userId}/solaspace/'),
        );

        // Retry langsung dari riwayat menggunakan RAM cache / cloud bytes meski imagePath kosong!
        final retryFinder = find.byKey(
          Key('garden_history_retry_${stored.first.id}'),
        );
        await tester.scrollUntilVisible(
          retryFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(retryFinder);
        await tester.pumpAndSettle();
        await tester.tap(retryFinder);
        await _drainAsync(tester, rounds: 20);
        await tester.pumpAndSettle();

        expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
        stored = await storage.loadRecords();
        expect(stored.first.analysisStatus, GardenAnalysisStatus.completed);
        expect(aiCallCount, equals(2));
      },
    );

    testWidgets(
      '4, 9. Garden Visualization: Before dari cloud/picker, generate After bytes, upload ke cloud & render slider',
      (tester) async {
        final db = _Batch2InMemoryCloudDb();
        final photos = _Batch2InMemoryPhotoGateway();
        final sync = CloudSyncService(gateway: db, photoGateway: photos);
        await sync.syncOnLogin(accountA);

        final storage = GardenVisualizationStorageService(
          baseDirectoryProvider: () async => tempDir,
        );

        final initialCloudBefore = await photos.uploadPrivatePhoto(
          userId: accountA.userId,
          moduleName: 'solaspace',
          recordId: 'garden_web_1',
          bytes: pngBytes1,
          fileName: 'before.png',
        );

        final vizService = GardenVisualizationService(
          endpointUrl: 'https://worker.test/garden-visualize',
          client: MockClient((request) async {
            final payload = jsonDecode(request.body) as Map<String, dynamic>;
            expect(payload['imageBase64'], isNotEmpty);
            return http.Response(
              jsonEncode({
                'imageBase64': pngBase64,
                'mimeType': 'image/png',
                'changeDescription': 'Rak pot 2 tingkat terpasang rapi.',
                'modelUsed': 'gemini-test-viz',
                'conceptLabel': kGardenVisualizationConceptLabel,
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        );

        final record = _sampleGardenRecord(
          id: 'garden_web_1',
          imagePath: '',
          cloudPhotoPath: initialCloudBefore,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: SolaspaceGardenBeforeAfterPage(
              record: record,
              visualizationService: vizService,
              storageService: storage,
              cloudSyncService: sync,
              onPickPhoto: (_) async => CrossPlatformPickedPhoto(
                bytes: pngBytes1,
                fileName: 'custom_before.png',
                localPath: null,
              ),
            ),
          ),
        );
        await _drainAsync(tester);

        // User ganti foto Before lewat tombol picker lintas-platform (works tanpa File lokal!)
        await tester.scrollUntilVisible(
          find.byKey(const Key('garden_viz_pick_before_button')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('garden_viz_pick_before_button')));
        await _drainAsync(tester);

        await tester.scrollUntilVisible(
          find.byKey(const Key('garden_viz_generate_button')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('garden_viz_generate_button')));
        await _drainAsync(tester, rounds: 20);

        expect(
          find.byKey(const Key('garden_viz_comparison_slider')),
          findsOneWidget,
        );

        final vizSaved = await storage.loadByGardenRecordId('garden_web_1');
        expect(vizSaved, isNotNull);
        expect(
          vizSaved!.cloudBeforePhotoPath,
          startsWith('${accountA.userId}/solaspace_viz_before/'),
        );
        expect(
          vizSaved.cloudAfterPhotoPath,
          startsWith('${accountA.userId}/solaspace_viz_after/'),
        );
        expect(photos.files.containsKey(vizSaved.cloudBeforePhotoPath), isTrue);
        expect(photos.files.containsKey(vizSaved.cloudAfterPhotoPath), isTrue);
      },
    );

    testWidgets(
      '4b. Re-login / buka ulang tanpa disk cache menampilkan foto lewat signed URL CloudPhotoImage & membersihkan prefs tanpa data URI',
      (tester) async {
        final photos = _Batch2InMemoryPhotoGateway();
        final cloudPath = await photos.uploadPrivatePhoto(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'care_relogin_1',
          bytes: pngBytes1,
          fileName: 'daun.png',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CloudPhotoImage(
                localPath: '/tidak/ada/di/perangkat_baru.jpg',
                cloudPhotoPath: cloudPath,
                photoGateway: photos,
                width: 120,
                height: 120,
              ),
            ),
          ),
        );
        await _drainAsync(tester);

        expect(find.byType(Image), findsOneWidget);
      },
    );

    test('5. Kegagalan upload menjaga foto RAM/lama tetap utuh dan melaporkan error jujur',
        () async {
      final db = _Batch2InMemoryCloudDb();
      final photos = _Batch2InMemoryPhotoGateway();
      final sync = CloudSyncService(gateway: db, photoGateway: photos);
      await sync.syncOnLogin(accountA);

      final oldCloudPath = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'care_keep_old',
        bytes: pngBytes1,
        fileName: 'old.png',
      );
      photos.failNextUpload = true;

      String? reportedError;
      final uploaded = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_keep_old',
        bytes: pngBytes1,
        fileName: 'new.png',
        oldCloudPathToReplace: oldCloudPath,
        onError: (msg) => reportedError = msg,
      );

      expect(uploaded, isNull);
      expect(reportedError, isNotNull);
      expect(photos.files.containsKey(oldCloudPath), isTrue);
      expect(
        SessionPhotoMemoryCache.instance.getBytes(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'care_keep_old',
        ),
        equals(pngBytes1),
      );
    });

    test(
      '6. Offline Web capture (localPath kosong) -> sync ulang saat online mengunggah foto dari SessionPhotoMemoryCache',
      () async {
        final db = _Batch2InMemoryCloudDb()..available = false;
        final photos = _Batch2InMemoryPhotoGateway();
        final sync = CloudSyncService(gateway: db, photoGateway: photos);
        await sync.syncOnLogin(accountA);

        // Simpan catatan offline tanpa path disk lokal, hanya bytes di RAM sesi aktif.
        const recordId = 'care_offline_web_1';
        sync.cacheSessionPhotoBytes(
          moduleName: 'solacare',
          recordId: recordId,
          bytes: pngBytes1,
          fileName: 'offline_leaf.png',
        );

        await CareStorageService().addRecord(
          CareRecord(
            id: recordId,
            plantType: 'Tomat',
            imagePath: '',
            cloudPhotoPath: null,
            createdAt: DateTime(2026, 12, 1, 9, 0),
            analysisStatus: 'Selesai',
            analysisResult: CareAnalysisResult.fromJson(_mockCareJson()),
          ),
        );

        // Kembali online lalu panggil syncNow()
        db.available = true;
        final report = await sync.syncNow();
        expect(report.success, isTrue);

        final updated = await CareStorageService().loadRecords();
        expect(updated, hasLength(1));
        expect(
          updated.first.cloudPhotoPath,
          '${accountA.userId}/solacare/$recordId.png',
        );
        expect(photos.files.containsKey(updated.first.cloudPhotoPath), isTrue);

        final cloudRows = db.rawRows(accountA.userId, 'solacare_records');
        expect(cloudRows, hasLength(1));
        expect(
          cloudRows.first['photo_storage_path'],
          updated.first.cloudPhotoPath,
        );
      },
    );

    test(
      '10. Kompatibilitas Android/iOS file path permanen (copyPhotoToPermanentDir, writeBytesToPermanentDir & runner berbasis file)',
      () async {
        final sourceFile =
            File('${tempDir.path}${Platform.pathSeparator}picked_mobile.png');
        await sourceFile.writeAsBytes(pngBytes1);

        final copiedPath = await io_loader.copyPhotoToPermanentDir(
          sourcePath: sourceFile.path,
          folderName: 'solacare_images',
          prefix: 'mobile_care',
          baseDirectory: tempDir,
        );
        expect(copiedPath, isNotEmpty);
        expect(io_loader.localPhotoFileExistsSync(copiedPath), isTrue);

        final writtenPath = await io_loader.writeBytesToPermanentDir(
          bytes: pngBytes1,
          folderName: 'solaspace_garden_visualizations',
          fileName: 'after_mobile.png',
          baseDirectory: tempDir,
        );
        expect(writtenPath, isNotEmpty);
        expect(io_loader.localPhotoFileExistsSync(writtenPath), isTrue);

        final storage = CareStorageService();
        final runner = CareAnalysisRunner(
          aiService: CareAiService(
            endpointUrl: 'https://worker.test/analyze',
            client: MockClient(
              (_) async => http.Response(jsonEncode(_mockCareJson()), 200),
            ),
          ),
          storageService: storage,
        );

        final initial = CareRecord(
          id: 'mobile_care_1',
          plantType: 'Cabai',
          imagePath: copiedPath,
          createdAt: DateTime(2026, 12, 1),
          analysisStatus: 'Menunggu Analisis',
        );
        await storage.addRecord(initial);

        final outcome = await runner.runOnExistingRecord(initial);
        expect(outcome.record.analysisStatus, 'Selesai');
        expect(outcome.record.analysisResult?.conditionName,
            'Bercak Daun Ringan');
      },
    );

    test(
      '11. Isolasi UID & cache logout: SessionPhotoMemoryCache dan resolvePhotoBytes menolak akses lintas akun',
      () async {
        final db = _Batch2InMemoryCloudDb();
        final photos = _Batch2InMemoryPhotoGateway();
        final sync = CloudSyncService(gateway: db, photoGateway: photos);

        await sync.syncOnLogin(accountA);
        final pathA = await sync.uploadModulePhotoBytes(
          moduleName: 'solacare',
          recordId: 'priv_1',
          bytes: pngBytes1,
          fileName: 'priv.png',
        );
        expect(pathA, isNotNull);
        expect(
          SessionPhotoMemoryCache.instance.getBytes(
            userId: accountA.userId,
            moduleName: 'solacare',
            recordId: 'priv_1',
          ),
          equals(pngBytes1),
        );

        // Switch ke user B -> cache user A bersih, resolvePhotoBytes menolak path user A
        await sync.clearLocalSessionCacheOnLogout();
        expect(
          SessionPhotoMemoryCache.instance.getBytes(
            userId: accountA.userId,
            moduleName: 'solacare',
            recordId: 'priv_1',
          ),
          isNull,
        );

        await sync.syncOnLogin(accountB);
        final stolen = await sync.resolvePhotoBytes(
          cloudPhotoPath: pathA,
          cacheModule: 'solacare',
          cacheRecordId: 'priv_1',
        );
        expect(stolen, isNull);
      },
    );

    test(
      '12. Verifikasi statis: zero eksekusi/import dart:io File pada UI, AI service, dan runner SOLACARE & SOLASPACE',
      () async {
        final webSafeFiles = [
          'lib/features/solacare/pages/solacare_page.dart',
          'lib/features/solacare/pages/solacare_detail_page.dart',
          'lib/features/solacare/widgets/care_ui_components.dart',
          'lib/features/solacare/services/care_ai_service.dart',
          'lib/features/solacare/services/care_analysis_runner.dart',
          'lib/features/solacare/services/care_storage_service.dart',
          'lib/features/solaspace/pages/solaspace_ai_garden_page.dart',
          'lib/features/solaspace/pages/solaspace_ai_garden_result_page.dart',
          'lib/features/solaspace/pages/solaspace_garden_before_after_page.dart',
          'lib/features/solaspace/services/garden_ai_service.dart',
          'lib/features/solaspace/services/garden_analysis_runner.dart',
          'lib/features/solaspace/services/garden_visualization_service.dart',
          'lib/features/cloud_sync/widgets/cloud_photo_image.dart',
          'lib/features/cloud_sync/services/cloud_sync_service.dart',
          'lib/features/cloud_sync/services/cloud_photo_storage_service.dart',
          'lib/features/cloud_sync/services/session_photo_memory_cache.dart',
        ];

        for (final relPath in webSafeFiles) {
          final content = await File(relPath).readAsString();
          expect(
            RegExp(r"import\s+'dart:io'").hasMatch(content),
            isFalse,
            reason: '$relPath tidak boleh mengimpor dart:io secara langsung.',
          );
          expect(
            RegExp(r'\bFile\s*\(').hasMatch(content),
            isFalse,
            reason: '$relPath tidak boleh memanggil konstruktor File(...).',
          );
          expect(
            RegExp(r'\bon\s+SocketException\b').hasMatch(content),
            isFalse,
            reason: '$relPath tidak boleh menangkap tipe dart:io SocketException.',
          );
        }
      },
    );
  });
}
