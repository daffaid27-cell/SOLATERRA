import 'dart:collection';
import 'dart:typed_data';

/// Entri foto sementara dalam memori RAM selama sesi aktif (tidak ditulis ke SharedPreferences).
class CachedPhotoEntry {
  final Uint8List bytes;
  final String fileName;

  const CachedPhotoEntry({
    required this.bytes,
    required this.fileName,
  });
}

/// Payload foto terpadu yang kompatibel lintas Android, iOS, dan Flutter Web.
class CrossPlatformPickedPhoto {
  final Uint8List bytes;
  final String fileName;
  final String? localPath;
  final bool wasCompressed;
  final int? originalSizeBytes;

  const CrossPlatformPickedPhoto({
    required this.bytes,
    required this.fileName,
    this.localPath,
    this.wasCompressed = false,
    this.originalSizeBytes,
  });
}

/// Cache byte foto berkapasitas terbatas berbasis RAM per akun aktif agar preview,
/// retry offline/gagal upload, dan sinkronisasi ulang di Flutter Web berjalan tanpa `dart:io File`
/// dan tanpa menyimpan Base64 ke `SharedPreferences`.
class SessionPhotoMemoryCache {
  static final SessionPhotoMemoryCache instance = SessionPhotoMemoryCache();

  static const int maxEntries = 32;
  static const int maxItemBytes = 4 * 1024 * 1024;

  final LinkedHashMap<String, CachedPhotoEntry> _entries =
      LinkedHashMap<String, CachedPhotoEntry>();

  String _makeKey({
    required String userId,
    required String moduleName,
    required String recordId,
  }) =>
      '${userId.trim()}|${moduleName.trim()}|${recordId.trim()}';

  void put({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) {
    if (recordId.trim().isEmpty ||
        bytes.isEmpty ||
        bytes.length > maxItemBytes) {
      return;
    }
    final key = _makeKey(
      userId: userId,
      moduleName: moduleName,
      recordId: recordId,
    );
    _entries.remove(key);
    _entries[key] = CachedPhotoEntry(
      bytes: bytes,
      fileName: fileName.trim().isNotEmpty ? fileName.trim() : 'photo.jpg',
    );
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  CachedPhotoEntry? getEntry({
    required String userId,
    required String moduleName,
    required String recordId,
  }) {
    if (recordId.trim().isEmpty || moduleName.trim().isEmpty) return null;
    final cleanUid = userId.trim();
    final key = _makeKey(
      userId: cleanUid,
      moduleName: moduleName,
      recordId: recordId,
    );
    final exact = _entries.remove(key);
    if (exact != null) {
      _entries[key] = exact;
      return exact;
    }
    // Jika catatan dibuat saat sebelum login (`userId == ''`) pada sesi Web yang sama,
    // izinkan membaca entri pre-login tanpa pernah membaca entri milik userId lain.
    if (cleanUid.isNotEmpty) {
      final anonKey = _makeKey(
        userId: '',
        moduleName: moduleName,
        recordId: recordId,
      );
      return _entries[anonKey];
    }
    return null;
  }

  Uint8List? getBytes({
    required String userId,
    required String moduleName,
    required String recordId,
  }) =>
      getEntry(userId: userId, moduleName: moduleName, recordId: recordId)
          ?.bytes;

  void remove({
    required String userId,
    required String moduleName,
    required String recordId,
  }) {
    _entries.remove(
      _makeKey(userId: userId, moduleName: moduleName, recordId: recordId),
    );
  }

  void clearForUser(String userId) {
    final prefix = '${userId.trim()}|';
    _entries.removeWhere((k, _) => k.startsWith(prefix));
  }

  void clearAll() {
    _entries.clear();
  }
}
