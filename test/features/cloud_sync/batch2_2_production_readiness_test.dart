import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart'
    as io_loader;
import 'package:solaterra/features/cloud_sync/services/photo_size_guard.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

class _Db implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _tables =
      {};
  bool available = true;

  @override
  bool get isAvailable => available;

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

class _Photos implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};
  bool failAllDeletes = false;
  int signedUrlCalls = 0;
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
    signedUrlCalls++;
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
    if (failAllDeletes) {
      throw Exception('Simulated storage delete failure');
    }
    deletedPaths.add(storagePath);
    files.remove(storagePath);
  }
}

Uint8List _noisePng(int size, {int seed = 42}) {
  final rnd = Random(seed);
  final image = img.Image(width: size, height: size);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      image.setPixelRgb(x, y, rnd.nextInt(256), rnd.nextInt(256), rnd.nextInt(256));
    }
  }
  return Uint8List.fromList(img.encodePng(image, level: 0));
}

Future<void> _drain(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pngBytes1 = Uint8List.fromList(img.encodePng(img.Image(width: 1, height: 1)));
  final pngBytes2 = Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));

  const accountA = AuthAccount(
    userId: 'uid_b22_a',
    email: 'a@solaterra.id',
    fullName: 'Petani A',
    username: 'petani a',
  );
  const accountB = AuthAccount(
    userId: 'uid_b22_b',
    email: 'b@solaterra.id',
    fullName: 'Petani B',
    username: 'petani b',
  );

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionPhotoMemoryCache.instance.clearAll();
    CloudPhotoStorageService.clearSignedUrlCache();
    tempDir = await Directory.systemTemp.createTemp('solaterra_b22_');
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

  group('BATCH 2.2 — Production Readiness Fixes', () {
    test('1. Info.plist iOS memiliki NSCameraUsageDescription & NSPhotoLibraryUsageDescription', () async {
      final plist = await File('ios/Runner/Info.plist').readAsString();
      expect(
        RegExp(r'<key>NSCameraUsageDescription</key>\s*<string>[^<]{20,}</string>')
            .hasMatch(plist),
        isTrue,
      );
      expect(
        RegExp(r'<key>NSPhotoLibraryUsageDescription</key>\s*<string>[^<]{20,}</string>')
            .hasMatch(plist),
        isTrue,
      );
    });

    test('2. Foto Web > 4 MB dikompres ke JPEG <= 4 MB tanpa mengubah bytes asli', () async {
      final original = _noisePng(1400);
      expect(original.length, greaterThan(PhotoSizeGuard.maxBytes));
      final originalLength = original.length;

      final prepared = await PhotoSizeGuard.preparePicked(
        CrossPlatformPickedPhoto(bytes: original, fileName: 'kebun_besar.png'),
      );

      expect(prepared.wasCompressed, isTrue);
      expect(prepared.bytes.length, lessThanOrEqualTo(PhotoSizeGuard.maxBytes));
      expect(prepared.fileName, endsWith('.jpg'));
      expect(prepared.originalSizeBytes, originalLength);
      expect(img.decodeImage(prepared.bytes), isNotNull);
      expect(original.length, originalLength);
    });

    test('3. Foto tetap melebihi batas setelah kompresi ditolak dengan pesan jelas; foto kecil tidak diubah', () async {
      final noisy = _noisePng(600);
      await expectLater(
        () => PhotoSizeGuard.preparePicked(
          CrossPlatformPickedPhoto(bytes: noisy, fileName: 'x.png'),
          maxBytes: 1024,
        ),
        throwsA(
          isA<PhotoTooLargeException>().having(
            (e) => e.message,
            'message',
            contains('setelah dikompres'),
          ),
        ),
      );

      final small = CrossPlatformPickedPhoto(bytes: pngBytes1, fileName: 's.png');
      final same = await PhotoSizeGuard.preparePicked(small);
      expect(identical(same, small), isTrue);

      await expectLater(
        () => PhotoSizeGuard.preparePicked(
          CrossPlatformPickedPhoto(bytes: Uint8List(0), fileName: 'e.jpg'),
        ),
        throwsA(isA<PhotoTooLargeException>()),
      );
    });

    test('4. Foto offline tetap tersedia setelah simulasi restart aplikasi Web dan tersinkron saat online', () async {
      final store = InMemoryPersistentPhotoStore();
      final db = _Db()..available = false;
      final photos = _Photos();
      final sync1 = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: store,
      );
      await sync1.syncOnLogin(accountA);

      const recordId = 'care_restart_1';
      await sync1.cacheSessionPhotoBytes(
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
          createdAt: DateTime(2026, 12, 1, 9),
          analysisStatus: 'Menunggu Analisis',
        ),
      );

      // Simulasi refresh browser: RAM hilang, penyimpanan persisten tetap ada.
      SessionPhotoMemoryCache.instance.clearAll();
      final sync2 = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: store,
      );
      await sync2.syncOnLogin(accountA);

      final restored = await sync2.resolvePhotoBytes(
        cacheModule: 'solacare',
        cacheRecordId: recordId,
      );
      expect(restored, isNotNull);
      expect(restored!.bytes, equals(pngBytes1));

      db.available = true;
      final report = await sync2.syncNow();
      expect(report.success, isTrue);

      final records = await CareStorageService().loadRecords();
      final expectedPath = '${accountA.userId}/solacare/$recordId.png';
      expect(records.single.cloudPhotoPath, expectedPath);
      expect(photos.files.containsKey(expectedPath), isTrue);

      await sync2.syncNow();
      expect(
        await store.get(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: recordId,
        ),
        isNull,
      );
    });

    test('5. Isolasi cache antar-user, pembersihan saat logout, dan batas jumlah cache', () async {
      final store = InMemoryPersistentPhotoStore();
      final db = _Db()..available = false;
      final photos = _Photos();
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: store,
      );
      await sync.syncOnLogin(accountA);
      await sync.cacheSessionPhotoBytes(
        moduleName: 'solacare',
        recordId: 'iso_1',
        bytes: pngBytes1,
      );

      expect(
        await store.get(
          userId: accountB.userId,
          moduleName: 'solacare',
          recordId: 'iso_1',
        ),
        isNull,
      );
      expect(
        await store.get(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'iso_1',
        ),
        isNotNull,
      );

      // Logout tanpa data belum sinkron -> cache persisten milik A dihapus.
      await sync.clearLocalSessionCacheOnLogout();
      expect(
        await store.get(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'iso_1',
        ),
        isNull,
      );

      // Logout dengan data belum sinkron (dirty) -> foto A dipertahankan (terisolasi).
      await sync.syncOnLogin(accountA);
      await sync.cacheSessionPhotoBytes(
        moduleName: 'solacare',
        recordId: 'iso_2',
        bytes: pngBytes1,
      );
      await sync.notifyLocalChange(
        localKey: 'solacare_records',
        pushImmediately: false,
      );
      await sync.clearLocalSessionCacheOnLogout();
      expect(
        await store.get(
          userId: accountA.userId,
          moduleName: 'solacare',
          recordId: 'iso_2',
        ),
        isNotNull,
      );

      // User B tidak dapat membaca foto milik A.
      await sync.syncOnLogin(accountB);
      expect(
        await sync.readCachedPhotoBytes(moduleName: 'solacare', recordId: 'iso_2'),
        isNull,
      );

      // Batas jumlah cache per user.
      final limited = InMemoryPersistentPhotoStore();
      for (var i = 0; i <= PersistentPhotoStore.maxEntriesPerUser; i++) {
        await limited.put(
          userId: 'u1',
          moduleName: 'solacare',
          recordId: 'rec_$i',
          bytes: pngBytes1,
        );
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      final metas = await limited.listMetadata('u1');
      expect(metas.length, PersistentPhotoStore.maxEntriesPerUser);
      expect(
        await limited.get(userId: 'u1', moduleName: 'solacare', recordId: 'rec_0'),
        isNull,
      );
      expect(
        await limited.get(
          userId: 'u1',
          moduleName: 'solacare',
          recordId: 'rec_${PersistentPhotoStore.maxEntriesPerUser}',
        ),
        isNotNull,
      );
    });

    testWidgets('6. Perubahan cacheModule/cacheRecordId memicu resolusi ulang CloudPhotoImage', (tester) async {
      final db = _Db()..available = false;
      final photos = _Photos();
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await tester.runAsync(() => sync.syncOnLogin(accountA));
      final cloudPath = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'rec_a',
        bytes: pngBytes1,
        fileName: 'a.png',
      );
      SessionPhotoMemoryCache.instance.put(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'rec_b',
        bytes: pngBytes2,
      );

      final notifier = ValueNotifier<bool>(false);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: notifier,
            builder: (_, useCache, _) => CloudPhotoImage(
              cloudPhotoPath: cloudPath,
              photoGateway: photos,
              syncService: sync,
              cacheModule: useCache ? 'solacare' : null,
              cacheRecordId: useCache ? 'rec_b' : null,
              width: 40,
              height: 40,
            ),
          ),
        ),
      );
      await _drain(tester);
      final first = tester.widget<Image>(find.byType(Image));
      expect((first.image as MemoryImage).bytes, equals(pngBytes1));

      notifier.value = true;
      await tester.pump();
      await _drain(tester);
      final second = tester.widget<Image>(find.byType(Image));
      expect((second.image as MemoryImage).bytes, equals(pngBytes2));
    });

    testWidgets('7. Tidak ada request signed URL berulang tanpa perubahan sumber', (tester) async {
      final photos = _Photos();
      final sync = CloudSyncService(
        gateway: _Db()..available = false,
        photoGateway: photos,
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      final cloudPath = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'rec_same',
        bytes: pngBytes1,
        fileName: 'a.png',
      );

      final tick = ValueNotifier<int>(0);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<int>(
            valueListenable: tick,
            builder: (_, value, _) => Column(
              children: [
                Text('rebuild $value'),
                CloudPhotoImage(
                  cloudPhotoPath: cloudPath,
                  photoGateway: photos,
                  syncService: sync,
                  width: 40,
                  height: 40,
                ),
              ],
            ),
          ),
        ),
      );
      await _drain(tester);
      for (var i = 1; i <= 3; i++) {
        tick.value = i;
        await tester.pump();
        await _drain(tester, rounds: 3);
      }
      expect(photos.signedUrlCalls, 1);
    });

    test('8. Upload baru berhasil tetapi delete foto lama gagal: path baru dikembalikan dan foto lama masuk antrean cleanup', () async {
      final db = _Db();
      final photos = _Photos();
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await sync.syncOnLogin(accountA);

      final oldPath = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'care_old',
        bytes: pngBytes1,
        fileName: 'old.png',
      );
      photos.failAllDeletes = true;

      final newPath = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_new',
        bytes: pngBytes2,
        fileName: 'new.png',
        existingCloudPath: oldPath,
      );

      expect(newPath, '${accountA.userId}/solacare/care_new.png');
      expect(photos.files.containsKey(newPath), isTrue);
      expect(photos.files.containsKey(oldPath), isTrue);

      final committed = await sync.commitPhotoReplacement(
        oldCloudPath: oldPath,
        newCloudPath: newPath,
      );
      expect(committed, isFalse);
      expect(photos.files.containsKey(oldPath), isTrue);
      expect(await sync.pendingPhotoCleanupPaths(), contains(oldPath));

      // Path milik user lain tidak pernah dihapus maupun diantrekan.
      final foreign = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'care_new2',
        bytes: pngBytes2,
        fileName: 'new2.png',
      );
      expect(foreign, '${accountA.userId}/solacare/care_new2.png');
      await sync.commitPhotoReplacement(
        oldCloudPath: '${accountB.userId}/solacare/milik_b.png',
        newCloudPath: foreign,
      );
      expect(
        await sync.pendingPhotoCleanupPaths(),
        isNot(contains('${accountB.userId}/solacare/milik_b.png')),
      );
    });

    test('9. Retry cleanup menghapus foto lama setelah kegagalan dan tidak menghapus foto yang masih direferensikan', () async {
      final db = _Db();
      final photos = _Photos();
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: photos,
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await sync.syncOnLogin(accountA);

      final old1 = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'old_1',
        bytes: pngBytes1,
        fileName: 'o1.png',
      );
      photos.failAllDeletes = true;
      final new1 = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'new_1',
        bytes: pngBytes2,
        fileName: 'n1.png',
      );
      await sync.commitPhotoReplacement(
        oldCloudPath: old1,
        newCloudPath: new1,
      );
      expect(await sync.pendingPhotoCleanupPaths(), [old1]);

      // Retry masih gagal -> tetap di antrean.
      expect(await sync.flushPendingPhotoCleanups(), 0);
      expect(await sync.pendingPhotoCleanupPaths(), [old1]);

      photos.failAllDeletes = false;
      expect(await sync.flushPendingPhotoCleanups(), 1);
      expect(photos.files.containsKey(old1), isFalse);
      expect(await sync.pendingPhotoCleanupPaths(), isEmpty);

      // Path yang masih direferensikan data lokal dibuang dari antrean tanpa dihapus.
      final old2 = await photos.uploadPrivatePhoto(
        userId: accountA.userId,
        moduleName: 'solacare',
        recordId: 'old_2',
        bytes: pngBytes1,
        fileName: 'o2.png',
      );
      photos.failAllDeletes = true;
      final new2 = await sync.uploadModulePhotoBytes(
        moduleName: 'solacare',
        recordId: 'new_2',
        bytes: pngBytes2,
        fileName: 'n2.png',
      );
      await sync.commitPhotoReplacement(
        oldCloudPath: old2,
        newCloudPath: new2,
      );
      expect(await sync.pendingPhotoCleanupPaths(), [old2]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'solacare_records',
        jsonEncode([
          {'id': 'x', 'cloudPhotoPath': old2},
        ]),
      );
      photos.failAllDeletes = false;
      expect(await sync.flushPendingPhotoCleanups(), 0);
      expect(photos.files.containsKey(old2), isTrue);
      expect(await sync.pendingPhotoCleanupPaths(), isEmpty);
    });

    test('10. Regresi Android/iOS: penyimpanan file permanen, bytes terkompresi, dan localPath dipertahankan', () async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final saved = await storage.saveImageBytesPermanently(pngBytes1);
      expect(saved, isNotEmpty);
      expect(saved, contains('solaspace_garden_images'));
      expect(File(saved).existsSync(), isTrue);

      final source = File('${tempDir.path}${Platform.pathSeparator}picked.png');
      await source.writeAsBytes(pngBytes1);
      final copied = await io_loader.copyPhotoToPermanentDir(
        sourcePath: source.path,
        folderName: 'solacare_images',
        prefix: 'mobile_care',
        baseDirectory: tempDir,
      );
      expect(io_loader.localPhotoFileExistsSync(copied), isTrue);

      final photo = CrossPlatformPickedPhoto(
        bytes: pngBytes1,
        fileName: 'picked.png',
        localPath: source.path,
      );
      final prepared = await PhotoSizeGuard.preparePicked(photo);
      expect(prepared.localPath, source.path);
      expect(prepared.wasCompressed, isFalse);
    });
  });
}
