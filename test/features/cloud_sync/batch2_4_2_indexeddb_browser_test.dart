@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

import 'package:solaterra/features/cloud_sync/services/indexeddb_photo_store_web.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_stub.dart'
    if (dart.library.js_interop) 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_web.dart';

Future<web.IDBDatabase> _openSolaterraIndexedDb() {
  final completer = Completer<web.IDBDatabase>();
  final req = web.window.indexedDB.open('solaterra_offline_photos', 1);
  req.onsuccess = ((web.Event _) {
    completer.complete(req.result as web.IDBDatabase);
  }).toJS;
  req.onerror = ((web.Event _) {
    completer.completeError(
      StateError('Gagal membuka solaterra_offline_photos: ${req.error?.message}'),
    );
  }).toJS;
  return completer.future;
}

void main() {
  final runPrefix = '__b242_test_${DateTime.now().microsecondsSinceEpoch}';
  final uidA = '${runPrefix}_uid_a';
  final uidB = '${runPrefix}_uid_b';
  final uidLimit = '${runPrefix}_uid_limit';
  final uidErr = '${runPrefix}_uid_err';

  final sampleBytesA = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3]);
  final sampleBytesB = Uint8List.fromList([255, 216, 255, 224, 9, 8, 7, 6]);

  tearDown(() async {
    final cleaner = IndexedDbPersistentPhotoStore();
    await cleaner.clearForUser(uidA);
    await cleaner.clearForUser(uidB);
    await cleaner.clearForUser(uidLimit);
    await cleaner.clearForUser(uidErr);
  });

  group('BATCH 2.4.2 — Real Chrome IndexedDB Integration', () {
    test('Factory platform Web menghasilkan IndexedDbPersistentPhotoStore', () {
      final store = createPlatformPersistentPhotoStore();
      expect(store, isA<IndexedDbPersistentPhotoStore>());
      expect(store.isPersistent, isTrue);
    });

    test('1 & 2. Database solaterra_offline_photos dan object store photo_bytes & photo_meta tersedia di Chrome', () async {
      final store = IndexedDbPersistentPhotoStore();
      await store.put(
        userId: uidA,
        moduleName: 'solacare',
        recordId: 'init_check',
        bytes: sampleBytesA,
        fileName: 'init.png',
      );

      final db = await _openSolaterraIndexedDb();
      try {
        expect(db.name, 'solaterra_offline_photos');
        expect(db.objectStoreNames.contains('photo_bytes'), isTrue);
        expect(db.objectStoreNames.contains('photo_meta'), isTrue);
      } finally {
        db.close();
      }
    });

    test('3 & 4. Bytes foto dan metadata disimpan terpisah & dapat dibaca kembali', () async {
      final store = IndexedDbPersistentPhotoStore();
      await store.put(
        userId: uidA,
        moduleName: 'solacare',
        recordId: 'rec_rw',
        bytes: sampleBytesA,
        fileName: 'daun_cabai.png',
      );

      final key = PersistentPhotoStore.makeKey(uidA, 'solacare', 'rec_rw');
      final readBytes = await store.readBytes(key);
      final readMeta = await store.readMetadata(key);
      final entry = await store.get(
        userId: uidA,
        moduleName: 'solacare',
        recordId: 'rec_rw',
      );

      expect(readBytes, equals(sampleBytesA));
      expect(readMeta, isNotNull);
      expect(readMeta!.userId, uidA);
      expect(readMeta.moduleName, 'solacare');
      expect(readMeta.recordId, 'rec_rw');
      expect(readMeta.fileName, 'daun_cabai.png');
      expect(readMeta.sizeBytes, sampleBytesA.length);
      expect(entry, isNotNull);
      expect(entry!.bytes, equals(sampleBytesA));
      expect(entry.fileName, 'daun_cabai.png');
    });

    test('5 & 6. Dua instance IndexedDbPersistentPhotoStore membaca data yang sama & bertahan setelah instance pertama selesai', () async {
      final store1 = IndexedDbPersistentPhotoStore();
      await store1.put(
        userId: uidA,
        moduleName: 'solaspace',
        recordId: 'restart_1',
        bytes: sampleBytesA,
        fileName: 'kebun.png',
      );

      final store2 = IndexedDbPersistentPhotoStore();
      final fromStore2 = await store2.get(
        userId: uidA,
        moduleName: 'solaspace',
        recordId: 'restart_1',
      );
      expect(fromStore2, isNotNull);
      expect(fromStore2!.bytes, equals(sampleBytesA));
      expect(fromStore2.fileName, 'kebun.png');

      final store3 = IndexedDbPersistentPhotoStore();
      final fromStore3 = await store3.get(
        userId: uidA,
        moduleName: 'solaspace',
        recordId: 'restart_1',
      );
      expect(fromStore3, isNotNull);
      expect(fromStore3!.bytes, equals(sampleBytesA));
    });

    test('7 & 9. Isolasi UID A vs UID B dan clearForUser hanya menghapus UID target', () async {
      final store = IndexedDbPersistentPhotoStore();
      await store.put(
        userId: uidA,
        moduleName: 'solacare',
        recordId: 'shared_id',
        bytes: sampleBytesA,
        fileName: 'a.png',
      );
      await store.put(
        userId: uidB,
        moduleName: 'solacare',
        recordId: 'shared_id',
        bytes: sampleBytesB,
        fileName: 'b.jpg',
      );

      expect(
        (await store.get(
          userId: uidA,
          moduleName: 'solacare',
          recordId: 'shared_id',
        ))?.bytes,
        equals(sampleBytesA),
      );
      expect(
        (await store.get(
          userId: uidB,
          moduleName: 'solacare',
          recordId: 'shared_id',
        ))?.bytes,
        equals(sampleBytesB),
      );
      expect(
        await store.get(
          userId: uidB,
          moduleName: 'solacare',
          recordId: 'only_a',
        ),
        isNull,
      );

      await store.clearForUser(uidA);
      expect(await store.listMetadata(uidA), isEmpty);
      expect(
        (await store.get(
          userId: uidB,
          moduleName: 'solacare',
          recordId: 'shared_id',
        ))?.bytes,
        equals(sampleBytesB),
      );
    });

    test('8. Batas jumlah entri (40) dan batas ukuran (4 MB) diterapkan di IndexedDB', () async {
      final store = IndexedDbPersistentPhotoStore();

      final oversized = Uint8List(PersistentPhotoStore.maxEntryBytes + 1);
      await store.put(
        userId: uidLimit,
        moduleName: 'solacare',
        recordId: 'too_big',
        bytes: oversized,
      );
      expect(
        await store.get(
          userId: uidLimit,
          moduleName: 'solacare',
          recordId: 'too_big',
        ),
        isNull,
      );

      for (var i = 0; i <= PersistentPhotoStore.maxEntriesPerUser; i++) {
        await store.put(
          userId: uidLimit,
          moduleName: 'solacare',
          recordId: 'lim_$i',
          bytes: sampleBytesA,
          fileName: 'p_$i.png',
        );
      }
      final metas = await store.listMetadata(uidLimit);
      expect(metas.length, PersistentPhotoStore.maxEntriesPerUser);
      expect(
        await store.get(
          userId: uidLimit,
          moduleName: 'solacare',
          recordId: 'lim_0',
        ),
        isNull,
      );
      expect(
        await store.get(
          userId: uidLimit,
          moduleName: 'solacare',
          recordId: 'lim_${PersistentPhotoStore.maxEntriesPerUser}',
        ),
        isNotNull,
      );
    });

    test('10. Kegagalan baca/korup ditangani aman tanpa melempar error atau merusak data valid', () async {
      final store = IndexedDbPersistentPhotoStore();
      await store.put(
        userId: uidErr,
        moduleName: 'solacare',
        recordId: 'valid_item',
        bytes: sampleBytesA,
      );

      final db = await _openSolaterraIndexedDb();
      try {
        final tx = db.transaction(
          <JSString>['photo_meta'.toJS].toJS,
          'readwrite',
        );
        final done = Completer<void>();
        tx.oncomplete = ((web.Event _) => done.complete()).toJS;
        tx.objectStore('photo_meta').put(
          '{corrupt_json'.toJS,
          '$uidErr|solacare|corrupt'.toJS,
        );
        await done.future;
      } finally {
        db.close();
      }

      expect(
        await store.get(
          userId: uidErr,
          moduleName: 'solacare',
          recordId: 'corrupt',
        ),
        isNull,
      );
      expect(
        (await store.get(
          userId: uidErr,
          moduleName: 'solacare',
          recordId: 'valid_item',
        ))?.bytes,
        equals(sampleBytesA),
      );
      await store.deleteEntry('$uidErr|solacare|corrupt');
    });
  });
}
