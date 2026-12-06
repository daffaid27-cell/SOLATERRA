import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_ai_service.dart';
import 'package:solaterra/features/solacare/services/care_analysis_runner.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';

class _TxDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _tables =
      {};

  @override
  bool get isAvailable => true;

  Map<String, Map<String, dynamic>> _bucket(String userId, String table) {
    final userTables = _tables.putIfAbsent(userId, () => {});
    return userTables.putIfAbsent(table, () => {});
  }

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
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
    return _bucket(userId, table)
        .values
        .map((r) => Map<String, dynamic>.from(jsonDecode(jsonEncode(r)) as Map))
        .toList();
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

class _TxPhotos implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};
  bool failAllDeletes = false;
  int deleteCount = 0;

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
    final dot = fileName.lastIndexOf('.');
    final ext = (dot > 0 && dot < fileName.length - 1)
        ? fileName.substring(dot + 1).toLowerCase()
        : 'jpg';
    final path = '$userId/$moduleName/$recordId.$ext';
    files[path] = Uint8List.fromList(bytes);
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
    if (failAllDeletes) {
      throw Exception('Simulated delete error');
    }
    files.remove(storagePath);
  }
}

class _FailingUpdateCareStorage extends CareStorageService {
  @override
  Future<List<CareRecord>> updateRecord(CareRecord updatedRecord) async {
    throw Exception('Simulated local/DB persistence failure');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bytesOld = Uint8List.fromList([1, 2, 3, 4]);
  final bytesNew = Uint8List.fromList([5, 6, 7, 8]);

  const accountA = AuthAccount(
    userId: 'uid_tx_a',
    email: 'tx.a@solaterra.id',
    fullName: 'Petani TX A',
    username: 'petanitxa',
  );
  const accountB = AuthAccount(
    userId: 'uid_tx_b',
    email: 'tx.b@solaterra.id',
    fullName: 'Petani TX B',
    username: 'petanitxb',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionPhotoMemoryCache.instance.clearAll();
    CloudPhotoStorageService.clearSignedUrlCache();
  });

  group('BATCH 2.3 — Safe Photo Replacement Transaction', () {
    test(
      '1. Upload baru + simpan record/DB berhasil: foto lama dibersihkan setelah commit',
      () async {
        final db = _TxDb();
        final photos = _TxPhotos();
        final sync = CloudSyncService(
          gateway: db,
          photoGateway: photos,
          persistentPhotoStore: InMemoryPersistentPhotoStore(),
        );
        await sync.syncOnLogin(accountA);

        final oldPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solacare',
          recordId: 'rec_1',
          bytes: bytesOld,
          fileName: 'old.png',
        );
        expect(oldPath, isNotNull);

        // Upload foto baru saja TIDAK boleh langsung menghapus foto lama.
        final newPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solacare',
          recordId: 'rec_1_v2',
          bytes: bytesNew,
          fileName: 'new.png',
          oldCloudPathToReplace: oldPath,
        );
        expect(newPath, '${accountA.userId}/solacare/rec_1_v2.png');
        expect(photos.files.containsKey(oldPath), isTrue);
        expect(photos.deleteCount, 0);

        // Simpan referensi baru lalu commit replacement cleanup.
        await CareStorageService().addRecord(
          CareRecord(
            id: 'rec_1',
            plantType: 'Cabai',
            imagePath: '',
            cloudPhotoPath: newPath,
            createdAt: DateTime(2026, 12, 6),
            analysisStatus: 'Selesai',
          ),
        );
        final committed = await sync.commitPhotoReplacement(
          oldCloudPath: oldPath,
          newCloudPath: newPath,
        );

        expect(committed, isTrue);
        expect(photos.files.containsKey(oldPath), isFalse);
        expect(photos.files.containsKey(newPath), isTrue);
        expect(await sync.pendingPhotoCleanupPaths(), isEmpty);
      },
    );

    test(
      '2. Upload baru berhasil tetapi simpan DB/record gagal: foto lama tetap tersedia, foto baru di-rollback',
      () async {
        final db = _TxDb();
        final photos = _TxPhotos();
        final sync = CloudSyncService(
          gateway: db,
          photoGateway: photos,
          persistentPhotoStore: InMemoryPersistentPhotoStore(),
        );
        await sync.syncOnLogin(accountA);

        final oldPath = await photos.uploadPrivatePhoto(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'rec_keep',
          bytes: bytesOld,
          fileName: 'keep.png',
        );

        final newPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solacare',
          recordId: 'rec_fail_save',
          bytes: bytesNew,
          fileName: 'new.png',
          oldCloudPathToReplace: oldPath,
        );
        expect(newPath, isNotNull);
        expect(photos.files.containsKey(oldPath), isTrue);

        // Simulasi simpan DB/record gagal -> panggil rollbackFailedPhotoSave.
        final rolledBack = await sync.rollbackFailedPhotoSave(
          uploadedCloudPath: newPath,
          preservedOldCloudPath: oldPath,
        );
        expect(rolledBack, isTrue);
        expect(photos.files.containsKey(oldPath), isTrue);
        expect(photos.files.containsKey(newPath), isFalse);

        // Uji juga melalui caller nyata CareAnalysisRunner saat updateRecord gagal.
        final runner = CareAnalysisRunner(
          aiService: CareAiService(
            endpointUrl: 'https://worker.test/analyze',
            client: MockClient((_) async => http.Response('{}', 200)),
          ),
          storageService: _FailingUpdateCareStorage(),
        );
        final recordWithoutCloud = CareRecord(
          id: 'care_runner_fail',
          plantType: 'Tomat',
          imagePath: '',
          createdAt: DateTime(2026, 12, 6),
          analysisStatus: 'Menunggu Analisis',
        );
        await expectLater(
          () => runner.runOnExistingRecord(
            recordWithoutCloud,
            imageBytes: bytesNew,
            fileName: 'leaf.png',
            cloudSyncService: sync,
          ),
          throwsException,
        );
        expect(
          photos.files.containsKey(
            '${accountA.userId}/solacare/care_runner_fail.png',
          ),
          isFalse,
        );
      },
    );

    test(
      '3 & 4. Cleanup foto lama gagal -> pending cleanup tersimpan lalu berhasil saat retry',
      () async {
        final db = _TxDb();
        final photos = _TxPhotos();
        final sync = CloudSyncService(
          gateway: db,
          photoGateway: photos,
          persistentPhotoStore: InMemoryPersistentPhotoStore(),
        );
        await sync.syncOnLogin(accountA);

        final oldPath = await photos.uploadPrivatePhoto(
          userId: accountA.userId,
          moduleName: 'solaspace',
          recordId: 'g_old',
          bytes: bytesOld,
          fileName: 'old.png',
        );
        final newPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solaspace',
          recordId: 'g_new',
          bytes: bytesNew,
          fileName: 'new.png',
        );

        photos.failAllDeletes = true;
        final committedNow = await sync.commitPhotoReplacement(
          oldCloudPath: oldPath,
          newCloudPath: newPath,
        );
        expect(committedNow, isFalse);
        expect(await sync.pendingPhotoCleanupPaths(), [oldPath]);
        expect(photos.files.containsKey(oldPath), isTrue);

        photos.failAllDeletes = false;
        final deleted = await sync.flushPendingPhotoCleanups();
        expect(deleted, 1);
        expect(photos.files.containsKey(oldPath), isFalse);
        expect(await sync.pendingPhotoCleanupPaths(), isEmpty);
      },
    );

    test(
      '5. Foto yang masih direferensikan record lain tidak dihapus oleh commit, rollback, maupun flush',
      () async {
        final db = _TxDb();
        final photos = _TxPhotos();
        final sync = CloudSyncService(
          gateway: db,
          photoGateway: photos,
          persistentPhotoStore: InMemoryPersistentPhotoStore(),
        );
        await sync.syncOnLogin(accountA);

        final sharedPath = await photos.uploadPrivatePhoto(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'shared_1',
          bytes: bytesOld,
          fileName: 'shared.png',
        );
        final otherPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solacare',
          recordId: 'other_2',
          bytes: bytesNew,
          fileName: 'other.png',
        );

        await CareStorageService().addRecord(
          CareRecord(
            id: 'other_record_still_using_shared',
            plantType: 'Cabai',
            imagePath: '',
            cloudPhotoPath: sharedPath,
            createdAt: DateTime(2026, 12, 6),
            analysisStatus: 'Selesai',
          ),
        );

        await sync.commitPhotoReplacement(
          oldCloudPath: sharedPath,
          newCloudPath: otherPath,
        );
        await sync.rollbackFailedPhotoSave(
          uploadedCloudPath: sharedPath,
        );

        expect(photos.files.containsKey(sharedPath), isTrue);
        expect(await sync.pendingPhotoCleanupPaths(), isEmpty);
      },
    );

    test(
      '6. Path lintas-user ditolak oleh commitPhotoReplacement dan rollbackFailedPhotoSave',
      () async {
        final db = _TxDb();
        final photos = _TxPhotos();
        final sync = CloudSyncService(
          gateway: db,
          photoGateway: photos,
          persistentPhotoStore: InMemoryPersistentPhotoStore(),
        );

        final foreignPath = await photos.uploadPrivatePhoto(
          userId: accountB.userId,
          moduleName: 'solacare',
          recordId: 'foreign_1',
          bytes: bytesOld,
          fileName: 'b.png',
        );

        await sync.syncOnLogin(accountA);
        await sync.commitPhotoReplacement(
          oldCloudPath: foreignPath,
          newCloudPath: '${accountA.userId}/solacare/a.png',
        );
        await sync.rollbackFailedPhotoSave(
          uploadedCloudPath: foreignPath,
        );

        expect(photos.files.containsKey(foreignPath), isTrue);
        expect(await sync.pendingPhotoCleanupPaths(), isEmpty);
      },
    );
  });
}
