import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';

/// Penyimpanan foto offline persisten berbasis IndexedDB (Flutter Web).
///
/// Bytes disimpan pada object store `photo_bytes` dan metadata (JSON, tanpa
/// Base64) pada `photo_meta`. Jika IndexedDB tidak tersedia (mode privat/kuota),
/// store menonaktifkan dirinya dan berperilaku seperti no-op.
class IndexedDbPersistentPhotoStore extends PersistentPhotoStore {
  static const String _dbName = 'solaterra_offline_photos';
  static const String _bytesStore = 'photo_bytes';
  static const String _metaStore = 'photo_meta';

  bool _disabled = false;
  Future<web.IDBDatabase>? _dbFuture;

  @override
  bool get isPersistent => !_disabled;

  Future<web.IDBDatabase> _db() {
    return _dbFuture ??= _open();
  }

  Future<web.IDBDatabase> _open() {
    final completer = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(_dbName, 1);
    request.onupgradeneeded = ((web.Event _) {
      final db = request.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_bytesStore)) {
        db.createObjectStore(_bytesStore);
      }
      if (!db.objectStoreNames.contains(_metaStore)) {
        db.createObjectStore(_metaStore);
      }
    }).toJS;
    request.onsuccess = ((web.Event _) {
      completer.complete(request.result as web.IDBDatabase);
    }).toJS;
    request.onerror = ((web.Event _) {
      completer.completeError(
        StateError('IndexedDB tidak dapat dibuka: ${request.error?.message}'),
      );
    }).toJS;
    return completer.future;
  }

  Future<JSAny?> _await(web.IDBRequest request) {
    final completer = Completer<JSAny?>();
    request.onsuccess = ((web.Event _) {
      completer.complete(request.result);
    }).toJS;
    request.onerror = ((web.Event _) {
      completer.completeError(
        StateError('Operasi IndexedDB gagal: ${request.error?.message}'),
      );
    }).toJS;
    return completer.future;
  }

  Future<void> _awaitTx(web.IDBTransaction tx) {
    final completer = Completer<void>();
    tx.oncomplete = ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    tx.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Transaksi IndexedDB gagal.'));
      }
    }).toJS;
    tx.onabort = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Transaksi IndexedDB dibatalkan.'));
      }
    }).toJS;
    return completer.future;
  }

  Future<T?> _guard<T>(Future<T> Function() action) async {
    if (_disabled) return null;
    try {
      return await action();
    } catch (e) {
      _disabled = true;
      debugPrint('IndexedDB foto offline dinonaktifkan: $e');
      return null;
    }
  }

  web.IDBTransaction _tx(web.IDBDatabase db, String mode) {
    return db.transaction(
      <JSString>[_bytesStore.toJS, _metaStore.toJS].toJS,
      mode,
    );
  }

  @override
  Future<List<PersistentPhotoMeta>> listMetadata(String userId) async {
    final result = await _guard<List<PersistentPhotoMeta>>(() async {
      final db = await _db();
      final tx = _tx(db, 'readonly');
      final raw = await _await(tx.objectStore(_metaStore).getAll());
      final list = <PersistentPhotoMeta>[];
      final arr = raw as JSArray<JSAny?>?;
      if (arr != null) {
        for (final item in arr.toDart) {
          final s = (item as JSString?)?.toDart;
          if (s == null) continue;
          final meta = PersistentPhotoMeta.fromJsonString(s);
          if (meta != null && meta.userId == userId.trim()) list.add(meta);
        }
      }
      return list;
    });
    return result ?? const [];
  }

  @override
  Future<void> writeEntry(PersistentPhotoMeta meta, Uint8List bytes) async {
    await _guard<void>(() async {
      final db = await _db();
      final tx = _tx(db, 'readwrite');
      tx.objectStore(_bytesStore).put(bytes.toJS, meta.key.toJS);
      tx
          .objectStore(_metaStore)
          .put(jsonEncode(meta.toJson()).toJS, meta.key.toJS);
      await _awaitTx(tx);
    });
  }

  @override
  Future<Uint8List?> readBytes(String key) async {
    return _guard<Uint8List?>(() async {
      final db = await _db();
      final tx = _tx(db, 'readonly');
      final raw = await _await(tx.objectStore(_bytesStore).get(key.toJS));
      if (raw == null) return null;
      return (raw as JSUint8Array).toDart;
    });
  }

  @override
  Future<PersistentPhotoMeta?> readMetadata(String key) async {
    return _guard<PersistentPhotoMeta?>(() async {
      final db = await _db();
      final tx = _tx(db, 'readonly');
      final raw = await _await(tx.objectStore(_metaStore).get(key.toJS));
      final s = (raw as JSString?)?.toDart;
      if (s == null) return null;
      return PersistentPhotoMeta.fromJsonString(s);
    });
  }

  @override
  Future<void> deleteEntry(String key) async {
    await _guard<void>(() async {
      final db = await _db();
      final tx = _tx(db, 'readwrite');
      tx.objectStore(_bytesStore).delete(key.toJS);
      tx.objectStore(_metaStore).delete(key.toJS);
      await _awaitTx(tx);
    });
  }
}
