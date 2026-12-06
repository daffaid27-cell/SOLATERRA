import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'package:solaterra/features/cloud_sync/services/indexeddb_photo_store_web.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_stub.dart'
    if (dart.library.js_interop) 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_web.dart';

void main() {
  runApp(const _IndexedDbBrowserAuditApp());
}

class _CheckOutcome {
  final int passed;
  final int failed;
  final bool stoppedEarly;
  final List<String> lines;

  const _CheckOutcome({
    required this.passed,
    required this.failed,
    required this.stoppedEarly,
    required this.lines,
  });

  bool get isPass => failed == 0 && passed > 0;
}

Future<_CheckOutcome> _runCheckSequence(
  List<({String label, Future<void> Function() run})> checks, {
  Duration perCheckTimeout = const Duration(seconds: 15),
}) async {
  final lines = <String>[];
  var passed = 0;
  var failed = 0;
  var stoppedEarly = false;

  for (final item in checks) {
    try {
      await item.run().timeout(perCheckTimeout);
      passed++;
      lines.add('PASS: ${item.label}');
    } catch (e) {
      failed++;
      stoppedEarly = true;
      lines.add('FAIL: ${item.label} -> $e');
      break;
    }
  }

  return _CheckOutcome(
    passed: passed,
    failed: failed,
    stoppedEarly: stoppedEarly,
    lines: lines,
  );
}

bool _bytesEqual(Uint8List? a, Uint8List b) {
  if (a == null || a.length != b.length) return false;
  for (var i = 0; i < b.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _IndexedDbBrowserAuditApp extends StatefulWidget {
  const _IndexedDbBrowserAuditApp();

  @override
  State<_IndexedDbBrowserAuditApp> createState() =>
      _IndexedDbBrowserAuditAppState();
}

class _IndexedDbBrowserAuditAppState extends State<_IndexedDbBrowserAuditApp> {
  List<String> _lines = ['RUNNING_INDEXEDDB_AUDIT...'];
  String _summary = 'RUNNING';

  @override
  void initState() {
    super.initState();
    _runAllChecks();
  }

  Future<web.IDBDatabase> _openDb() {
    final completer = Completer<web.IDBDatabase>();
    final req = web.window.indexedDB.open('solaterra_offline_photos', 1);
    req.onsuccess = ((web.Event _) {
      completer.complete(req.result as web.IDBDatabase);
    }).toJS;
    req.onerror = ((web.Event _) {
      completer.completeError(
        StateError('Open failed: ${req.error?.message}'),
      );
    }).toJS;
    return completer.future;
  }

  Future<void> _runAllChecks() async {
    final prefix = '__b2421_web_${DateTime.now().microsecondsSinceEpoch}';
    final uidA = '${prefix}_uid_a';
    final uidB = '${prefix}_uid_b';
    final uidLimit = '${prefix}_uid_limit';
    final uidErr = '${prefix}_uid_err';
    final corruptKey = '$uidErr|solacare|corrupt';

    final bytesA = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1, 2]);
    final bytesB = Uint8List.fromList([255, 216, 255, 224, 9, 8, 7, 6]);

    late _CheckOutcome outcome;
    try {
      final checks = <({String label, Future<void> Function() run})>[
        (
          label: '0a. Fail-fast harness stops immediately on failed assertion',
          run: () async {
            var secondRan = false;
            final neg = await _runCheckSequence([
              (
                label: 'synthetic_fail',
                run: () async => throw StateError('forced failure'),
              ),
              (
                label: 'synthetic_should_skip',
                run: () async => secondRan = true,
              ),
            ]);
            if (neg.isPass || !neg.stoppedEarly || neg.failed != 1 || secondRan) {
              throw StateError(
                'Harness did not halt on failure (isPass=${neg.isPass}, '
                'stoppedEarly=${neg.stoppedEarly}, secondRan=$secondRan)',
              );
            }
          },
        ),
        (
          label: '0b. Factory Web returns active IndexedDbPersistentPhotoStore',
          run: () async {
            final s = createPlatformPersistentPhotoStore();
            if (s is! IndexedDbPersistentPhotoStore || !s.isPersistent) {
              throw StateError('Expected active IndexedDbPersistentPhotoStore');
            }
          },
        ),
        (
          label: '1&2. DB solaterra_offline_photos & object stores photo_bytes/photo_meta',
          run: () async {
            final store = IndexedDbPersistentPhotoStore();
            await store.put(
              userId: uidA,
              moduleName: 'solacare',
              recordId: 'init_1',
              bytes: bytesA,
              fileName: 'init.png',
            );
            final db = await _openDb();
            try {
              if (db.name != 'solaterra_offline_photos') {
                throw StateError('Unexpected DB name: ${db.name}');
              }
              if (!db.objectStoreNames.contains('photo_bytes') ||
                  !db.objectStoreNames.contains('photo_meta')) {
                throw StateError('Missing object stores');
              }
            } finally {
              db.close();
            }
          },
        ),
        (
          label: '3&4. Bytes and metadata saved separately and verified byte-for-byte',
          run: () async {
            final store = IndexedDbPersistentPhotoStore();
            await store.put(
              userId: uidA,
              moduleName: 'solacare',
              recordId: 'rec_rw',
              bytes: bytesA,
              fileName: 'daun.png',
            );
            final key = PersistentPhotoStore.makeKey(uidA, 'solacare', 'rec_rw');
            final b = await store.readBytes(key);
            final m = await store.readMetadata(key);
            if (!_bytesEqual(b, bytesA)) {
              throw StateError('Full byte-for-byte comparison failed');
            }
            if (m == null ||
                m.userId != uidA ||
                m.moduleName != 'solacare' ||
                m.recordId != 'rec_rw' ||
                m.fileName != 'daun.png' ||
                m.sizeBytes != bytesA.length ||
                m.updatedAtMs <= 0) {
              throw StateError('Metadata verification failed');
            }
          },
        ),
        (
          label: '5&6. Cross-instance persistence across separate store instances',
          run: () async {
            final s1 = IndexedDbPersistentPhotoStore();
            await s1.put(
              userId: uidA,
              moduleName: 'solaspace',
              recordId: 'persist_1',
              bytes: bytesA,
              fileName: 'kebun.png',
            );
            final s2 = IndexedDbPersistentPhotoStore();
            final got2 = await s2.get(
              userId: uidA,
              moduleName: 'solaspace',
              recordId: 'persist_1',
            );
            if (got2 == null || !_bytesEqual(got2.bytes, bytesA)) {
              throw StateError('Instance 2 byte mismatch');
            }
            final s3 = IndexedDbPersistentPhotoStore();
            final got3 = await s3.get(
              userId: uidA,
              moduleName: 'solaspace',
              recordId: 'persist_1',
            );
            if (got3 == null ||
                !_bytesEqual(got3.bytes, bytesA) ||
                got3.fileName != 'kebun.png') {
              throw StateError('Instance 3 read mismatch');
            }
          },
        ),
        (
          label: '7&9. UID isolation A vs B and clearForUser only removes target UID',
          run: () async {
            final store = IndexedDbPersistentPhotoStore();
            await store.put(
              userId: uidA,
              moduleName: 'solacare',
              recordId: 'shared',
              bytes: bytesA,
              fileName: 'a.png',
            );
            await store.put(
              userId: uidA,
              moduleName: 'solacare',
              recordId: 'only_a',
              bytes: bytesA,
              fileName: 'only_a.png',
            );
            await store.put(
              userId: uidB,
              moduleName: 'solacare',
              recordId: 'shared',
              bytes: bytesB,
              fileName: 'b.jpg',
            );
            final gotA = await store.get(
              userId: uidA,
              moduleName: 'solacare',
              recordId: 'shared',
            );
            final gotB = await store.get(
              userId: uidB,
              moduleName: 'solacare',
              recordId: 'shared',
            );
            final crossRead = await store.get(
              userId: uidB,
              moduleName: 'solacare',
              recordId: 'only_a',
            );
            if (!_bytesEqual(gotA?.bytes, bytesA) ||
                !_bytesEqual(gotB?.bytes, bytesB) ||
                crossRead != null) {
              throw StateError('UID isolation verification failed');
            }
            await store.clearForUser(uidA);
            if ((await store.listMetadata(uidA)).isNotEmpty) {
              throw StateError('UID A metadata not cleared');
            }
            final stillB = await store.get(
              userId: uidB,
              moduleName: 'solacare',
              recordId: 'shared',
            );
            final metaB = await store.listMetadata(uidB);
            if (!_bytesEqual(stillB?.bytes, bytesB) || metaB.length != 1) {
              throw StateError('UID B affected by clearForUser(uidA)');
            }
          },
        ),
        (
          label: '8. Exact 4MB boundary allowed, >4MB rejected, 40-entry eviction verified',
          run: () async {
            final store = IndexedDbPersistentPhotoStore();
            final exact4Mb = Uint8List(PersistentPhotoStore.maxEntryBytes);
            exact4Mb[0] = 0xAB;
            exact4Mb[exact4Mb.length - 1] = 0xCD;
            await store.put(
              userId: uidLimit,
              moduleName: 'solacare',
              recordId: 'exact_4mb',
              bytes: exact4Mb,
            );
            final read4Mb = await store.get(
              userId: uidLimit,
              moduleName: 'solacare',
              recordId: 'exact_4mb',
            );
            if (read4Mb == null ||
                read4Mb.bytes.length != PersistentPhotoStore.maxEntryBytes ||
                read4Mb.bytes[0] != 0xAB ||
                read4Mb.bytes[read4Mb.bytes.length - 1] != 0xCD) {
              throw StateError('Exact 4 MB entry was not persisted properly');
            }
            await store.remove(
              userId: uidLimit,
              moduleName: 'solacare',
              recordId: 'exact_4mb',
            );

            await store.put(
              userId: uidLimit,
              moduleName: 'solacare',
              recordId: 'oversize',
              bytes: Uint8List(PersistentPhotoStore.maxEntryBytes + 1),
            );
            if (await store.get(
                  userId: uidLimit,
                  moduleName: 'solacare',
                  recordId: 'oversize',
                ) !=
                null) {
              throw StateError('Oversized entry (> 4 MB) should be rejected');
            }

            for (var i = 0; i <= PersistentPhotoStore.maxEntriesPerUser; i++) {
              await store.put(
                userId: uidLimit,
                moduleName: 'solacare',
                recordId: 'lim_$i',
                bytes: bytesA,
              );
              await Future<void>.delayed(const Duration(milliseconds: 2));
            }
            final metas = await store.listMetadata(uidLimit);
            if (metas.length != PersistentPhotoStore.maxEntriesPerUser) {
              throw StateError('Expected 40 entries, got ${metas.length}');
            }
            if (await store.get(
                  userId: uidLimit,
                  moduleName: 'solacare',
                  recordId: 'lim_0',
                ) !=
                null) {
              throw StateError('Oldest entry lim_0 was not evicted');
            }
            if (await store.get(
                  userId: uidLimit,
                  moduleName: 'solacare',
                  recordId: 'lim_${PersistentPhotoStore.maxEntriesPerUser}',
                ) ==
                null) {
              throw StateError('Newest entry lim_40 missing after eviction');
            }
          },
        ),
        (
          label: '10. Corrupt metadata handled safely without harming valid entries',
          run: () async {
            final store = IndexedDbPersistentPhotoStore();
            await store.put(
              userId: uidErr,
              moduleName: 'solacare',
              recordId: 'valid',
              bytes: bytesA,
            );
            final db = await _openDb();
            try {
              final tx = db.transaction(
                <JSString>['photo_meta'.toJS].toJS,
                'readwrite',
              );
              final done = Completer<void>();
              tx.oncomplete = ((web.Event _) => done.complete()).toJS;
              tx.objectStore('photo_meta').put('{bad_json'.toJS, corruptKey.toJS);
              await done.future;
            } finally {
              db.close();
            }
            if (await store.get(
                  userId: uidErr,
                  moduleName: 'solacare',
                  recordId: 'corrupt',
                ) !=
                null) {
              throw StateError('Corrupt entry returned non-null');
            }
            final valid = await store.get(
              userId: uidErr,
              moduleName: 'solacare',
              recordId: 'valid',
            );
            if (valid == null || !_bytesEqual(valid.bytes, bytesA)) {
              throw StateError('Valid entry corrupted');
            }
          },
        ),
      ];

      outcome = await _runCheckSequence(checks).timeout(
        const Duration(seconds: 60),
      );
    } catch (e) {
      outcome = _CheckOutcome(
        passed: 0,
        failed: 1,
        stoppedEarly: true,
        lines: ['FAIL: Runner timeout/error -> $e'],
      );
    } finally {
      final cleaner = IndexedDbPersistentPhotoStore();
      await cleaner.deleteEntry(corruptKey);
      await cleaner.clearForUser(uidA);
      await cleaner.clearForUser(uidB);
      await cleaner.clearForUser(uidLimit);
      await cleaner.clearForUser(uidErr);
    }

    if (!mounted) return;
    final status = outcome.isPass ? 'PASS' : 'FAIL';
    web.document.title = 'SOLATERRA_IDB_AUDIT:$status';
    setState(() {
      _lines = outcome.lines;
      _summary =
          'OVERALL_STATUS: $status (${outcome.passed}/${outcome.passed + outcome.failed} PASSED)';
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            '$_summary\n\n${_lines.join('\n')}',
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    );
  }
}
