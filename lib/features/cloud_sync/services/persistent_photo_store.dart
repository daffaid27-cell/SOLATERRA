import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';

/// Metadata foto persisten (disimpan terpisah dari bytes; tanpa Base64).
class PersistentPhotoMeta {
  final String key;
  final String userId;
  final String moduleName;
  final String recordId;
  final String fileName;
  final int sizeBytes;
  final int updatedAtMs;

  const PersistentPhotoMeta({
    required this.key,
    required this.userId,
    required this.moduleName,
    required this.recordId,
    required this.fileName,
    required this.sizeBytes,
    required this.updatedAtMs,
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'userId': userId,
        'moduleName': moduleName,
        'recordId': recordId,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        'updatedAtMs': updatedAtMs,
      };

  static PersistentPhotoMeta? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final key = raw['key']?.toString() ?? '';
    if (key.isEmpty) return null;
    return PersistentPhotoMeta(
      key: key,
      userId: raw['userId']?.toString() ?? '',
      moduleName: raw['moduleName']?.toString() ?? '',
      recordId: raw['recordId']?.toString() ?? '',
      fileName: raw['fileName']?.toString() ?? 'photo.jpg',
      sizeBytes: (raw['sizeBytes'] as num?)?.toInt() ?? 0,
      updatedAtMs: (raw['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  static PersistentPhotoMeta? fromJsonString(String raw) {
    try {
      return fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }
}

/// Penyimpanan foto offline persisten (IndexedDB pada Web). Bytes dan metadata
/// disimpan terpisah, terisolasi per UID, dengan batas jumlah dan ukuran.
abstract class PersistentPhotoStore {
  static const int maxEntriesPerUser = 40;
  static const int maxEntryBytes = 4 * 1024 * 1024;
  static const int maxTotalBytesPerUser = 64 * 1024 * 1024;

  bool get isPersistent;

  Future<List<PersistentPhotoMeta>> listMetadata(String userId);
  Future<void> writeEntry(PersistentPhotoMeta meta, Uint8List bytes);
  Future<Uint8List?> readBytes(String key);
  Future<PersistentPhotoMeta?> readMetadata(String key);
  Future<void> deleteEntry(String key);

  static String makeKey(String userId, String moduleName, String recordId) =>
      '${userId.trim()}|${moduleName.trim()}|${recordId.trim()}';

  Future<void> put({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async {
    if (recordId.trim().isEmpty ||
        moduleName.trim().isEmpty ||
        bytes.isEmpty ||
        bytes.length > maxEntryBytes) {
      return;
    }
    try {
      final uid = userId.trim();
      final key = makeKey(uid, moduleName, recordId);
      await writeEntry(
        PersistentPhotoMeta(
          key: key,
          userId: uid,
          moduleName: moduleName.trim(),
          recordId: recordId.trim(),
          fileName: fileName.trim().isNotEmpty ? fileName.trim() : 'photo.jpg',
          sizeBytes: bytes.length,
          updatedAtMs: DateTime.now().microsecondsSinceEpoch,
        ),
        bytes,
      );
      await _evict(uid);
    } catch (e) {
      debugPrint('PersistentPhotoStore.put gagal: $e');
    }
  }

  Future<void> _evict(String uid) async {
    final all = List<PersistentPhotoMeta>.of(await listMetadata(uid));
    if (all.isEmpty) return;
    all.sort((a, b) => a.updatedAtMs.compareTo(b.updatedAtMs));
    var total = all.fold<int>(0, (s, m) => s + m.sizeBytes);
    var count = all.length;
    var i = 0;
    while (i < all.length &&
        (count > maxEntriesPerUser || total > maxTotalBytesPerUser)) {
      await deleteEntry(all[i].key);
      total -= all[i].sizeBytes;
      count--;
      i++;
    }
  }

  Future<CachedPhotoEntry?> get({
    required String userId,
    required String moduleName,
    required String recordId,
  }) async {
    if (recordId.trim().isEmpty || moduleName.trim().isEmpty) return null;
    try {
      final uid = userId.trim();
      var entry = await _readEntry(makeKey(uid, moduleName, recordId));
      if (entry == null && uid.isNotEmpty) {
        entry = await _readEntry(makeKey('', moduleName, recordId));
      }
      return entry;
    } catch (e) {
      debugPrint('PersistentPhotoStore.get gagal: $e');
      return null;
    }
  }

  Future<CachedPhotoEntry?> _readEntry(String key) async {
    final meta = await readMetadata(key);
    if (meta == null) return null;
    final bytes = await readBytes(key);
    if (bytes == null || bytes.isEmpty) return null;
    return CachedPhotoEntry(bytes: bytes, fileName: meta.fileName);
  }

  Future<void> remove({
    required String userId,
    required String moduleName,
    required String recordId,
  }) async {
    try {
      await deleteEntry(makeKey(userId, moduleName, recordId));
    } catch (e) {
      debugPrint('PersistentPhotoStore.remove gagal: $e');
    }
  }

  Future<void> clearForUser(String userId) async {
    try {
      for (final meta in await listMetadata(userId.trim())) {
        await deleteEntry(meta.key);
      }
    } catch (e) {
      debugPrint('PersistentPhotoStore.clearForUser gagal: $e');
    }
  }
}

/// Default Android/iOS/VM: foto mobile tetap memakai file lokal permanen.
class NoopPersistentPhotoStore extends PersistentPhotoStore {
  @override
  bool get isPersistent => false;

  @override
  Future<List<PersistentPhotoMeta>> listMetadata(String userId) async =>
      const [];

  @override
  Future<void> writeEntry(PersistentPhotoMeta meta, Uint8List bytes) async {}

  @override
  Future<Uint8List?> readBytes(String key) async => null;

  @override
  Future<PersistentPhotoMeta?> readMetadata(String key) async => null;

  @override
  Future<void> deleteEntry(String key) async {}
}

/// Implementasi in-memory (bytes & metadata terpisah) untuk pengujian restart.
class InMemoryPersistentPhotoStore extends PersistentPhotoStore {
  final Map<String, PersistentPhotoMeta> _meta = {};
  final Map<String, Uint8List> _bytes = {};

  @override
  bool get isPersistent => true;

  @override
  Future<List<PersistentPhotoMeta>> listMetadata(String userId) async =>
      _meta.values.where((m) => m.userId == userId.trim()).toList();

  @override
  Future<void> writeEntry(PersistentPhotoMeta meta, Uint8List bytes) async {
    _meta[meta.key] = meta;
    _bytes[meta.key] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> readBytes(String key) async => _bytes[key];

  @override
  Future<PersistentPhotoMeta?> readMetadata(String key) async => _meta[key];

  @override
  Future<void> deleteEntry(String key) async {
    _meta.remove(key);
    _bytes.remove(key);
  }
}
