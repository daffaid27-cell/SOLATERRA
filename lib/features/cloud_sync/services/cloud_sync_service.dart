import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_stub.dart'
    if (dart.library.js_interop) 'package:solaterra/features/cloud_sync/services/persistent_photo_store_factory_web.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';

/// Hasil satu siklus sinkronisasi / migrasi cloud SOLATERRA.
class CloudSyncReport {
  final bool success;
  final bool migratedLocalData;
  final int uploadedCount;
  final int downloadedCount;
  final int deletedCount;
  final int photoUploadedCount;
  final String? errorMessage;

  const CloudSyncReport({
    required this.success,
    this.migratedLocalData = false,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
    this.deletedCount = 0,
    this.photoUploadedCount = 0,
    this.errorMessage,
  });
}

class _DeletionTombstone {
  final String table;
  final String clientId;
  final String? planKind;
  final List<String> cloudPhotoPaths;
  final String deletedAtIso;

  const _DeletionTombstone({
    required this.table,
    required this.clientId,
    this.planKind,
    this.cloudPhotoPaths = const [],
    required this.deletedAtIso,
  });

  Map<String, dynamic> toJson() => {
        'table': table,
        'clientId': clientId,
        if (planKind != null && planKind!.isNotEmpty) 'planKind': planKind,
        if (cloudPhotoPaths.isNotEmpty) 'cloudPhotoPaths': cloudPhotoPaths,
        'deletedAtIso': deletedAtIso,
      };

  static _DeletionTombstone? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final table = raw['table']?.toString().trim() ?? '';
    final clientId = raw['clientId']?.toString().trim() ?? '';
    if (table.isEmpty || clientId.isEmpty) return null;
    final rawPaths = raw['cloudPhotoPaths'];
    final paths = rawPaths is List
        ? rawPaths
            .map((e) => e?.toString().trim() ?? '')
            .where((s) => s.isNotEmpty)
            .toList()
        : const <String>[];
    return _DeletionTombstone(
      table: table,
      clientId: clientId,
      planKind: raw['planKind']?.toString().trim(),
      cloudPhotoPaths: paths,
      deletedAtIso:
          raw['deletedAtIso']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }
}

/// Layanan sinkronisasi lintas perangkat & migrasi aman data lokal ke Supabase Cloud.
///
/// Menjaga:
/// 1. Migrasi idempoten & push perubahan lokal dengan ID record stabil.
/// 2. Tombstone tracking agar penghapusan eksplisit tersinkron ke cloud, tanpa
///    pernah menghapus data cloud hanya karena cache lokal kosong.
/// 3. Concurrency lock agar sync login/push/pull/logout berjalan berurutan aman.
/// 4. Integrasi [CloudPhotoGateway] untuk avatar profil & foto modul privat.
class CloudSyncService {
  static final CloudSyncService instance = CloudSyncService();

  static const String _activeUserPrefsKey = 'solaterra_cloud_active_user_id';
  static const String _migrationFlagPrefix = 'solaterra_migrated_to_user_';
  static const String _dirtyFlagPrefix = 'solaterra_cloud_dirty_';
  static const String _tombstonesPrefix = 'solaterra_cloud_tombstones_';
  static const String _pendingAvatarCleanupPrefix =
      'solaterra_pending_avatar_cleanup_';
  static const String _pendingPhotoCleanupPrefix =
      'solaterra_pending_photo_cleanup_';
  static const String _offlineVaultPrefix = 'solaterra_unsynced_vault_';
  static const String _manifestPrefix = 'solaterra_cloud_manifest_';

  /// Seluruh key penyimpanan lokal modul SOLATERRA yang disinkronkan ke cloud.
  static const List<String> syncedLocalKeys = [
    'solaterra_user_profile_v1',
    'solagrow_records',
    'solaharvest_records',
    'solaseed_records_v1',
    'solasoil_analyses_v1',
    'solacare_records',
    'solaspace_plan_records',
    'solaspace_ai_garden_records',
    'solaspace_ai_garden_visualizations',
    'solaclimate_weather_history_v1',
    'solaclimate_location_prefs',
    'solaclimate_selected_crop',
    'solaly_conversations_v1',
    'solafarm_state_v1',
    'solaterra_active_cultivation_v1',
  ];

  static const Map<String, ({String table, String? planKind})>
      _localKeyToCloudTarget = {
    'solagrow_records': (table: 'solagrow_plants', planKind: null),
    'solaharvest_records': (table: 'solaharvest_records', planKind: null),
    'solaseed_records_v1': (table: 'solaseed_records', planKind: null),
    'solasoil_analyses_v1': (table: 'solasoil_records', planKind: null),
    'solacare_records': (table: 'solacare_records', planKind: null),
    'solaspace_plan_records': (table: 'solaspace_plans', planKind: 'manual'),
    'solaspace_ai_garden_records': (
      table: 'solaspace_plans',
      planKind: 'ai_garden',
    ),
    'solaspace_ai_garden_visualizations': (
      table: 'solaspace_plans',
      planKind: 'ai_garden_visualization',
    ),
    'solaclimate_weather_history_v1': (
      table: 'solaclimate_history',
      planKind: null,
    ),
    'solaly_conversations_v1': (table: 'solaly_messages', planKind: null),
  };

  final CloudDatabaseGateway _gateway;
  final CloudPhotoGateway _photoGateway;
  final Future<SharedPreferences> Function() _prefsProvider;
  final PersistentPhotoStore _persistentPhotoStore;
  final ValueNotifier<bool> isSyncingNotifier = ValueNotifier<bool>(false);

  AuthAccount? _activeAccount;
  DateTime? _lastSyncedAt;
  Future<void>? _inFlightOp;

  CloudSyncService({
    CloudDatabaseGateway? gateway,
    CloudPhotoGateway? photoGateway,
    Future<SharedPreferences> Function()? prefsProvider,
    PersistentPhotoStore? persistentPhotoStore,
  })  : _gateway = gateway ?? const SupabaseCloudDatabaseGateway(),
        _photoGateway = photoGateway ?? CloudPhotoStorageService.instance,
        _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
        _persistentPhotoStore =
            persistentPhotoStore ?? createPlatformPersistentPhotoStore();

  AuthAccount? get activeAccount => _activeAccount;
  String get effectiveUserId => _activeAccount?.userId ?? '';
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isCloudReady => _gateway.isAvailable && _activeAccount != null;
  bool get isSyncing => isSyncingNotifier.value;

  /// Menyimpan bytes foto ke cache RAM sesi aktif dan ke penyimpanan persisten
  /// (IndexedDB pada Web) yang terikat dengan akun aktif.
  Future<void> cacheSessionPhotoBytes({
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async {
    SessionPhotoMemoryCache.instance.put(
      userId: effectiveUserId,
      moduleName: moduleName,
      recordId: recordId,
      bytes: bytes,
      fileName: fileName,
    );
    await _persistentPhotoStore.put(
      userId: effectiveUserId,
      moduleName: moduleName,
      recordId: recordId,
      bytes: bytes,
      fileName: fileName,
    );
  }

  /// Membaca foto dari cache RAM lalu penyimpanan persisten (akun aktif saja).
  Future<CachedPhotoEntry?> readCachedPhotoBytes({
    required String moduleName,
    required String recordId,
  }) async {
    final uid = effectiveUserId;
    final mem = SessionPhotoMemoryCache.instance.getEntry(
      userId: uid,
      moduleName: moduleName,
      recordId: recordId,
    );
    if (mem != null && mem.bytes.isNotEmpty) return mem;
    final persisted = await _persistentPhotoStore.get(
      userId: uid,
      moduleName: moduleName,
      recordId: recordId,
    );
    if (persisted != null && persisted.bytes.isNotEmpty) {
      SessionPhotoMemoryCache.instance.put(
        userId: uid,
        moduleName: moduleName,
        recordId: recordId,
        bytes: persisted.bytes,
        fileName: persisted.fileName,
      );
      return persisted;
    }
    return null;
  }

  Future<T> _runSerialized<T>(Future<T> Function() action) async {
    while (_inFlightOp != null) {
      await _inFlightOp;
    }
    final completer = Completer<void>();
    _inFlightOp = completer.future;
    isSyncingNotifier.value = true;
    try {
      return await action();
    } finally {
      isSyncingNotifier.value = false;
      if (identical(_inFlightOp, completer.future)) {
        _inFlightOp = null;
      }
      completer.complete();
    }
  }

  /// Mengecek apakah akun aktif saat ini masih memiliki perubahan/tombstone
  /// lokal yang belum tersinkron ke cloud.
  Future<bool> hasPendingLocalChanges([String? overrideUserId]) async {
    final prefs = await _prefsProvider();
    final uid =
        overrideUserId ??
        _activeAccount?.userId ??
        prefs.getString(_activeUserPrefsKey) ??
        '';
    if (uid.isEmpty) return false;
    final dirty = prefs.getBool('$_dirtyFlagPrefix$uid') == true;
    final tombstones = _readTombstones(prefs, uid);
    final avatarCleanups = _readPendingAvatarCleanups(prefs, uid);
    return dirty || tombstones.isNotEmpty || avatarCleanups.isNotEmpty;
  }

  /// Mengembalikan daftar path avatar lama milik [overrideUserId] yang masih
  /// menunggu penghapusan di Storage setelah penggantian/penghapusan avatar.
  Future<List<String>> pendingAvatarCleanupPaths([
    String? overrideUserId,
  ]) async {
    final prefs = await _prefsProvider();
    final uid =
        overrideUserId ??
        _activeAccount?.userId ??
        prefs.getString(_activeUserPrefsKey) ??
        '';
    if (uid.isEmpty) return const [];
    return _readPendingAvatarCleanups(prefs, uid);
  }

  /// Mencatat perubahan lokal dari modul (dan penghapusan eksplisit bila ada),
  /// menandai `dirty` untuk akun aktif, serta mendorong ke cloud bila online.
  Future<void> notifyLocalChange({
    required String localKey,
    Iterable<String> deletedClientIds = const [],
    List<({String clientId, List<String> cloudPhotoPaths})> deletedItems =
        const [],
    bool pushImmediately = true,
  }) async {
    final prefs = await _prefsProvider();
    final uid =
        _activeAccount?.userId ?? prefs.getString(_activeUserPrefsKey) ?? '';

    if (uid.isNotEmpty) {
      await prefs.setBool('$_dirtyFlagPrefix$uid', true);

      final target = _localKeyToCloudTarget[localKey];
      if (target != null) {
        final newTombstones = <_DeletionTombstone>[];
        final nowIso = DateTime.now().toIso8601String();
        for (final id in deletedClientIds) {
          final clean = id.trim();
          if (clean.isEmpty) continue;
          newTombstones.add(
            _DeletionTombstone(
              table: target.table,
              clientId: clean,
              planKind: target.planKind,
              deletedAtIso: nowIso,
            ),
          );
        }
        for (final item in deletedItems) {
          final clean = item.clientId.trim();
          if (clean.isEmpty) continue;
          newTombstones.add(
            _DeletionTombstone(
              table: target.table,
              clientId: clean,
              planKind: target.planKind,
              cloudPhotoPaths: item.cloudPhotoPaths,
              deletedAtIso: nowIso,
            ),
          );
        }
        if (newTombstones.isNotEmpty) {
          await _appendTombstones(prefs, uid, newTombstones);
        }
      }
    }

    if (pushImmediately && isCloudReady) {
      unawaited(pushLocalChanges());
    }
  }

  /// Mengunggah byte foto ke Supabase Storage privat untuk modul tertentu dan
  /// mengembalikan `storagePath` (atau `existingCloudPath` bila offline/gagal).
  /// Foto juga disimpan ke cache RAM sesi aktif agar kompatibel di Web saat offline/retry.
  Future<String?> uploadModulePhotoBytes({
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
    String? existingCloudPath,
    String? oldCloudPathToReplace,
    void Function(String errorMessage)? onError,
  }) async {
    final uid = _activeAccount?.userId ?? '';
    if (bytes.isNotEmpty) {
      await cacheSessionPhotoBytes(
        moduleName: moduleName,
        recordId: recordId,
        bytes: bytes,
        fileName: fileName,
      );
    }
    if (!isCloudReady ||
        !_photoGateway.isAvailable ||
        uid.isEmpty ||
        bytes.isEmpty) {
      if (bytes.isNotEmpty && isCloudReady == false) {
        onError?.call(
          'Koneksi cloud belum tersedia. Foto disimpan lokal untuk disinkronkan saat online.',
        );
      }
      return existingCloudPath;
    }

    final String path;
    try {
      final uploaded = await _photoGateway.uploadPrivatePhoto(
        userId: uid,
        moduleName: moduleName,
        recordId: recordId,
        bytes: bytes,
        fileName: fileName,
      );
      if (uploaded == null || uploaded.isEmpty) {
        onError?.call(
          'Gagal mengunggah foto ke penyimpanan cloud. Foto tetap dipertahankan.',
        );
        return existingCloudPath;
      }
      path = uploaded;
    } catch (e) {
      onError?.call(
        'Upload foto ke cloud gagal ($e). Foto lokal/lama tetap dipertahankan.',
      );
      return existingCloudPath;
    }

    // Batch 2.3: uploadModulePhotoBytes HANYA mengunggah foto baru dan
    // mengembalikan path barunya tanpa menghapus foto lama sebelum caller
    // memastikan referensi foto baru berhasil disimpan ke DB/record lokal.
    // Caller wajib memanggil commitPhotoReplacement(...) setelah simpan sukses
    // atau rollbackFailedPhotoSave(...) jika penyimpanan gagal.
    return path;
  }

  bool _isPhotoReferencedLocally(SharedPreferences prefs, String path) {
    final clean = path.trim();
    if (clean.isEmpty) return false;
    for (final key in syncedLocalKeys) {
      final raw = prefs.getString(key);
      if (raw != null && raw.contains(clean)) {
        return true;
      }
    }
    return false;
  }

  /// Dipanggil oleh caller SETELAH referensi [newCloudPath] berhasil disimpan
  /// ke database/penyimpanan lokal. Memasukkan [oldCloudPath] ke antrean cleanup
  /// persisten (dengan validasi UID dan cek referensi) lalu mencoba menghapusnya.
  Future<bool> commitPhotoReplacement({
    required String? oldCloudPath,
    required String? newCloudPath,
    bool flushNow = true,
  }) async {
    final uid = _activeAccount?.userId ?? '';
    final old = oldCloudPath?.trim() ?? '';
    final next = newCloudPath?.trim() ?? '';
    if (uid.isEmpty || old.isEmpty || !old.startsWith('$uid/') || old == next) {
      return true;
    }
    final prefs = await _prefsProvider();
    if (_isPhotoReferencedLocally(prefs, old)) {
      return true;
    }
    await _addPendingPhotoCleanup(prefs, uid, old);
    if (!flushNow) return false;
    await flushPendingPhotoCleanups();
    return !_readPendingPhotoCleanups(prefs, uid).contains(old);
  }

  /// Dipanggil oleh caller JIKA penyimpanan referensi [uploadedCloudPath] gagal.
  /// Mempertahankan [preservedOldCloudPath] dan menjadwalkan pembersihan
  /// [uploadedCloudPath] hanya jika tidak direferensikan oleh record mana pun.
  Future<bool> rollbackFailedPhotoSave({
    required String? uploadedCloudPath,
    String? preservedOldCloudPath,
    bool flushNow = true,
  }) async {
    final uid = _activeAccount?.userId ?? '';
    final uploaded = uploadedCloudPath?.trim() ?? '';
    final old = preservedOldCloudPath?.trim() ?? '';
    if (uid.isEmpty ||
        uploaded.isEmpty ||
        !uploaded.startsWith('$uid/') ||
        uploaded == old) {
      return true;
    }
    final prefs = await _prefsProvider();
    if (_isPhotoReferencedLocally(prefs, uploaded)) {
      return true;
    }
    await _addPendingPhotoCleanup(prefs, uid, uploaded);
    if (!flushNow) return false;
    await flushPendingPhotoCleanups();
    return !_readPendingPhotoCleanups(prefs, uid).contains(uploaded);
  }

  List<String> _readPendingPhotoCleanups(
    SharedPreferences prefs,
    String userId,
  ) {
    final raw = prefs.getString('$_pendingPhotoCleanupPrefix$userId');
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final seen = <String>{};
      final result = <String>[];
      for (final item in decoded) {
        final path = item?.toString().trim() ?? '';
        if (path.isNotEmpty &&
            path.startsWith('$userId/') &&
            seen.add(path)) {
          result.add(path);
        }
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writePendingPhotoCleanups(
    SharedPreferences prefs,
    String userId,
    List<String> paths,
  ) async {
    final key = '$_pendingPhotoCleanupPrefix$userId';
    final seen = <String>{};
    final filtered = <String>[];
    for (final raw in paths) {
      final path = raw.trim();
      if (path.isNotEmpty && path.startsWith('$userId/') && seen.add(path)) {
        filtered.add(path);
      }
    }
    if (filtered.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, jsonEncode(filtered));
  }

  Future<void> _addPendingPhotoCleanup(
    SharedPreferences prefs,
    String userId,
    String oldPath,
  ) async {
    final clean = oldPath.trim();
    if (clean.isEmpty || !clean.startsWith('$userId/')) return;
    final existing = _readPendingPhotoCleanups(prefs, userId);
    if (existing.contains(clean)) return;
    await _writePendingPhotoCleanups(prefs, userId, [...existing, clean]);
  }

  /// Daftar path foto lama yang masih menunggu penghapusan di Storage.
  Future<List<String>> pendingPhotoCleanupPaths([String? overrideUserId]) async {
    final prefs = await _prefsProvider();
    final uid = overrideUserId ??
        _activeAccount?.userId ??
        prefs.getString(_activeUserPrefsKey) ??
        '';
    if (uid.isEmpty) return const [];
    return _readPendingPhotoCleanups(prefs, uid);
  }

  /// Mencoba ulang penghapusan foto lama yang tertunda. Tidak pernah melempar
  /// error; mengembalikan jumlah foto yang berhasil dihapus.
  Future<int> flushPendingPhotoCleanups() async {
    try {
      final prefs = await _prefsProvider();
      final uid = _activeAccount?.userId ?? '';
      if (uid.isEmpty || !_photoGateway.isAvailable) return 0;
      final pending = _readPendingPhotoCleanups(prefs, uid);
      if (pending.isEmpty) return 0;

      final referenced = StringBuffer();
      for (final key in syncedLocalKeys) {
        final v = prefs.getString(key);
        if (v != null) referenced.write(v);
      }
      final haystack = referenced.toString();

      final remaining = <String>[];
      var deleted = 0;
      for (var i = 0; i < pending.length; i++) {
        final path = pending[i];
        if (!path.startsWith('$uid/')) continue;
        if (haystack.contains(path)) continue;
        try {
          await _photoGateway.deletePrivatePhoto(path);
          deleted++;
        } catch (_) {
          remaining.addAll(pending.sublist(i));
          break;
        }
      }
      await _writePendingPhotoCleanups(prefs, uid, remaining);
      return deleted;
    } catch (_) {
      return 0;
    }
  }

  /// Menyelesaikan byte foto lintas platform secara aman:
  /// 1) RAM cache sesi aktif (`SessionPhotoMemoryCache`, per UID)
  /// 2) file lokal (`localPath` via non-Web `dart:io`)
  /// 3) unduh privat dari `cloudPhotoPath` bila tervalidasi milik UID aktif.
  Future<CachedPhotoEntry?> resolvePhotoBytes({
    String? localPath,
    String? cloudPhotoPath,
    String? cacheModule,
    String? cacheRecordId,
  }) async {
    final uid = _activeAccount?.userId ?? '';
    if (cacheModule != null &&
        cacheRecordId != null &&
        cacheRecordId.trim().isNotEmpty) {
      final mem = SessionPhotoMemoryCache.instance.getEntry(
        userId: uid,
        moduleName: cacheModule,
        recordId: cacheRecordId,
      );
      if (mem != null && mem.bytes.isNotEmpty) {
        return mem;
      }
      final persisted = await readCachedPhotoBytes(
        moduleName: cacheModule,
        recordId: cacheRecordId,
      );
      if (persisted != null && persisted.bytes.isNotEmpty) {
        return persisted;
      }
    }

    final cleanLocal = localPath?.trim() ?? '';
    if (!kIsWeb && cleanLocal.isNotEmpty) {
      final localBytes = await readLocalPhotoBytesIfExists(cleanLocal);
      if (localBytes != null && localBytes.isNotEmpty) {
        if (cacheModule != null &&
            cacheRecordId != null &&
            cacheRecordId.trim().isNotEmpty) {
          SessionPhotoMemoryCache.instance.put(
            userId: uid,
            moduleName: cacheModule,
            recordId: cacheRecordId,
            bytes: localBytes,
            fileName: cleanLocal,
          );
        }
        return CachedPhotoEntry(bytes: localBytes, fileName: cleanLocal);
      }
    }

    final cleanCloud = cloudPhotoPath?.trim() ?? '';
    if (cleanCloud.isNotEmpty &&
        uid.isNotEmpty &&
        cleanCloud.startsWith('$uid/') &&
        _photoGateway.isAvailable) {
      final cloudBytes =
          await _photoGateway.downloadPrivatePhotoBytes(cleanCloud);
      if (cloudBytes != null && cloudBytes.isNotEmpty) {
        if (cacheModule != null &&
            cacheRecordId != null &&
            cacheRecordId.trim().isNotEmpty) {
          SessionPhotoMemoryCache.instance.put(
            userId: uid,
            moduleName: cacheModule,
            recordId: cacheRecordId,
            bytes: cloudBytes,
            fileName: cleanCloud,
          );
        }
        return CachedPhotoEntry(bytes: cloudBytes, fileName: cleanCloud);
      }
    }

    return null;
  }

  /// Dipanggil saat sesi login aktif terdeteksi atau setelah login/daftar berhasil:
  /// 1) Memulihkan vault offline milik akun yang sama (jika pernah logout offline).
  /// 2) Mengunggah data lokal yang belum termigrasi / masih `dirty` + tombstone.
  /// 3) Menarik data terbaru milik [account] dari cloud ke cache lokal.
  Future<CloudSyncReport> syncOnLogin(AuthAccount account) {
    return _runSerialized(() async {
      _activeAccount = account;
      if (!_gateway.isAvailable) {
        return const CloudSyncReport(
          success: false,
          errorMessage: 'Database cloud Supabase belum terkonfigurasi.',
        );
      }

      try {
        final prefs = await _prefsProvider();
        final previousUserId = prefs.getString(_activeUserPrefsKey);

        // Isolasi antar akun: bila perangkat sebelumnya dipakai akun berbeda,
        // bersihkan cache aktif (prefs, RAM foto, signed URL) sebelum memuat akun baru.
        if (previousUserId != null &&
            previousUserId.isNotEmpty &&
            previousUserId != account.userId) {
          await _clearSyncedLocalKeys(prefs);
          SessionPhotoMemoryCache.instance.clearForUser(previousUserId);
          CloudPhotoStorageService.clearSignedUrlCache();
        }

        // Pulihkan offline vault milik akun INI bila sebelumnya logout offline
        // saat masih memiliki perubahan belum tersinkron.
        final restoredFromVault =
            await _restoreOfflineVaultIfPresent(prefs, account.userId);

        final migrationKey = '$_migrationFlagPrefix${account.userId}';
        final alreadyMigrated = prefs.getBool(migrationKey) == true;
        final isDirty =
            prefs.getBool('$_dirtyFlagPrefix${account.userId}') == true;
        final hasTombstones =
            _readTombstones(prefs, account.userId).isNotEmpty;
        final hasPendingAvatarCleanup =
            _readPendingAvatarCleanups(prefs, account.userId).isNotEmpty;

        final canPushSameOrPreloginData =
            previousUserId == null || previousUserId == account.userId;

        var pushResult = (
          uploaded: 0,
          deleted: 0,
          photosUploaded: 0,
          photoErrors: 0,
        );
        var didMigrate = false;

        if (restoredFromVault ||
            (canPushSameOrPreloginData &&
                (!alreadyMigrated ||
                    isDirty ||
                    hasTombstones ||
                    hasPendingAvatarCleanup))) {
          pushResult = await _pushAllLocalToCloud(prefs, account);
          await prefs.setBool(migrationKey, true);
          if (pushResult.photoErrors == 0) {
            await prefs.setBool('$_dirtyFlagPrefix${account.userId}', false);
          }
          didMigrate = !alreadyMigrated && pushResult.uploaded > 0;
        }

        await prefs.setString(_activeUserPrefsKey, account.userId);
        final downloaded = await _pullAllCloudToLocal(prefs, account);
        _lastSyncedAt = DateTime.now();

        return CloudSyncReport(
          success: true,
          migratedLocalData: didMigrate,
          uploadedCount: pushResult.uploaded,
          downloadedCount: downloaded,
          deletedCount: pushResult.deleted,
          photoUploadedCount: pushResult.photosUploaded,
          errorMessage: pushResult.photoErrors > 0
              ? 'Data tersinkron, namun ${pushResult.photoErrors} foto belum dapat diunggah dan tetap tersimpan secara lokal.'
              : null,
        );
      } catch (e) {
        return CloudSyncReport(
          success: false,
          errorMessage: 'Sinkronisasi cloud gagal: $e',
        );
      }
    });
  }

  /// Mendorong seluruh perubahan & penghapusan lokal ke cloud untuk akun aktif.
  Future<CloudSyncReport> pushLocalChanges([AuthAccount? overrideAccount]) {
    return _runSerialized(() async {
      final account = overrideAccount ?? _activeAccount;
      if (!_gateway.isAvailable || account == null) {
        return const CloudSyncReport(
          success: false,
          errorMessage: 'Belum terhubung ke sesi cloud.',
        );
      }
      try {
        final prefs = await _prefsProvider();
        await prefs.setString(_activeUserPrefsKey, account.userId);
        final pushResult = await _pushAllLocalToCloud(prefs, account);
        await prefs.setBool('$_migrationFlagPrefix${account.userId}', true);
        if (pushResult.photoErrors == 0) {
          await prefs.setBool('$_dirtyFlagPrefix${account.userId}', false);
        }
        _lastSyncedAt = DateTime.now();
        return CloudSyncReport(
          success: true,
          uploadedCount: pushResult.uploaded,
          deletedCount: pushResult.deleted,
          photoUploadedCount: pushResult.photosUploaded,
          errorMessage: pushResult.photoErrors > 0
              ? '${pushResult.photoErrors} foto belum dapat diunggah ke cloud (foto lokal dipertahankan).'
              : null,
        );
      } catch (e) {
        return CloudSyncReport(
          success: false,
          errorMessage: 'Gagal mengunggah perubahan ke cloud: $e',
        );
      }
    });
  }

  /// Menyinkronkan profil pengguna (termasuk upload avatar ke Storage & upsert
  /// ke `user_profiles`) secara langsung dan dapat di-await oleh UI/service.
  Future<CloudSyncReport> syncProfileNow([AuthAccount? overrideAccount]) {
    return _runSerialized(() async {
      final account = overrideAccount ?? _activeAccount;
      if (!_gateway.isAvailable || account == null) {
        return const CloudSyncReport(
          success: false,
          errorMessage: 'Belum terhubung ke sesi cloud.',
        );
      }
      try {
        final prefs = await _prefsProvider();
        await prefs.setString(_activeUserPrefsKey, account.userId);
        final res = await _pushProfileToCloud(prefs, account);
        if (res.photoErrors == 0 && ! _hasOtherDirtyData(prefs, account.userId)) {
          await prefs.setBool('$_dirtyFlagPrefix${account.userId}', false);
        }
        _lastSyncedAt = DateTime.now();
        return CloudSyncReport(
          success: true,
          uploadedCount: res.uploaded,
          photoUploadedCount: res.photosUploaded,
          errorMessage: res.photoErrors > 0
              ? 'Profil tersimpan, namun foto avatar belum dapat diunggah dan tetap tersimpan lokal.'
              : null,
        );
      } catch (e) {
        return CloudSyncReport(
          success: false,
          errorMessage: 'Gagal menyinkronkan profil ke cloud: $e',
        );
      }
    });
  }

  /// Menarik profil terbaru milik akun aktif dari `user_profiles` Supabase ke
  /// cache lokal tanpa pernah menimpa perubahan lokal yang belum tersinkron.
  Future<bool> pullProfileFromCloud([AuthAccount? overrideAccount]) {
    return _runSerialized(() async {
      final account = overrideAccount ?? _activeAccount;
      if (!_gateway.isAvailable || account == null) return false;
      try {
        final prefs = await _prefsProvider();
        if (prefs.getBool('$_dirtyFlagPrefix${account.userId}') == true) {
          return false;
        }
        final pulled = await _pullProfileFromCloud(prefs, account);
        if (pulled) {
          _lastSyncedAt = DateTime.now();
        }
        return pulled;
      } catch (_) {
        return false;
      }
    });
  }

  bool _hasOtherDirtyData(SharedPreferences prefs, String userId) {
    return _readTombstones(prefs, userId).isNotEmpty ||
        _readPendingAvatarCleanups(prefs, userId).isNotEmpty;
  }

  /// Sinkronisasi dua arah penuh (push perubahan & penghapusan lalu pull dari cloud).
  Future<CloudSyncReport> syncNow([AuthAccount? overrideAccount]) {
    return _runSerialized(() async {
      final account = overrideAccount ?? _activeAccount;
      if (!_gateway.isAvailable || account == null) {
        return const CloudSyncReport(
          success: false,
          errorMessage: 'Belum terhubung ke sesi cloud.',
        );
      }
      try {
        final prefs = await _prefsProvider();
        await prefs.setString(_activeUserPrefsKey, account.userId);
        final pushResult = await _pushAllLocalToCloud(prefs, account);
        await prefs.setBool('$_migrationFlagPrefix${account.userId}', true);
        if (pushResult.photoErrors == 0) {
          await prefs.setBool('$_dirtyFlagPrefix${account.userId}', false);
        }
        final downloaded = await _pullAllCloudToLocal(prefs, account);
        _lastSyncedAt = DateTime.now();
        return CloudSyncReport(
          success: true,
          uploadedCount: pushResult.uploaded,
          downloadedCount: downloaded,
          deletedCount: pushResult.deleted,
          photoUploadedCount: pushResult.photosUploaded,
          errorMessage: pushResult.photoErrors > 0
              ? '${pushResult.photoErrors} foto belum dapat diunggah ke cloud (foto lokal dipertahankan).'
              : null,
        );
      } catch (e) {
        return CloudSyncReport(
          success: false,
          errorMessage: 'Sinkronisasi gagal: $e',
        );
      }
    });
  }

  /// Membersihkan cache aktif saat logout dengan aman.
  ///
  /// Jika [preserveUnsyncedIfDirty] bernilai `true` dan masih ada perubahan atau
  /// penghapusan lokal yang belum tersinkron (mis. logout saat offline), data
  /// tersebut dipindahkan ke vault terisolasi per `userId` sebelum cache aktif
  /// dibersihkan agar akun lain tidak dapat melihatnya namun data tidak hilang.
  Future<void> clearLocalSessionCacheOnLogout({
    bool preserveUnsyncedIfDirty = true,
  }) {
    return _runSerialized(() async {
      final prefs = await _prefsProvider();
      final uid =
          _activeAccount?.userId ?? prefs.getString(_activeUserPrefsKey) ?? '';

      var hadUnsynced = false;
      if (preserveUnsyncedIfDirty && uid.isNotEmpty) {
        final dirty = prefs.getBool('$_dirtyFlagPrefix$uid') == true;
        final tombstones = _readTombstones(prefs, uid);
        final avatarCleanups = _readPendingAvatarCleanups(prefs, uid);
        if (dirty || tombstones.isNotEmpty || avatarCleanups.isNotEmpty) {
          hadUnsynced = true;
          await _saveOfflineVault(
            prefs,
            uid,
            tombstones,
            pendingAvatarCleanups: avatarCleanups,
          );
        }
      }

      if (uid.isNotEmpty) {
        await prefs.remove('$_dirtyFlagPrefix$uid');
        await prefs.remove('$_tombstonesPrefix$uid');
        await prefs.remove('$_pendingAvatarCleanupPrefix$uid');
      }

      _activeAccount = null;
      _lastSyncedAt = null;
      await _clearSyncedLocalKeys(prefs);
      await prefs.remove(_activeUserPrefsKey);
      CloudPhotoStorageService.clearSignedUrlCache();
      if (uid.isNotEmpty) {
        SessionPhotoMemoryCache.instance.clearForUser(uid);
        if (!hadUnsynced) {
          await _persistentPhotoStore.clearForUser(uid);
        }
      } else {
        SessionPhotoMemoryCache.instance.clearAll();
      }
    });
  }

  Future<void> _clearSyncedLocalKeys(SharedPreferences prefs) async {
    for (final key in syncedLocalKeys) {
      await prefs.remove(key);
    }
  }

  // ---------------------------------------------------------------------------
  // TOMBSTONE & OFFLINE VAULT HELPERS
  // ---------------------------------------------------------------------------

  List<_DeletionTombstone> _readTombstones(
    SharedPreferences prefs,
    String userId,
  ) {
    final raw = prefs.getString('$_tombstonesPrefix$userId');
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(_DeletionTombstone.fromJson)
          .whereType<_DeletionTombstone>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeTombstones(
    SharedPreferences prefs,
    String userId,
    List<_DeletionTombstone> tombstones,
  ) async {
    final key = '$_tombstonesPrefix$userId';
    if (tombstones.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(
      key,
      jsonEncode(tombstones.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> _appendTombstones(
    SharedPreferences prefs,
    String userId,
    List<_DeletionTombstone> additions,
  ) async {
    final existing = _readTombstones(prefs, userId);
    final merged = <String, _DeletionTombstone>{};
    String keyOf(_DeletionTombstone t) =>
        '${t.table}|${t.planKind ?? ''}|${t.clientId}';
    for (final t in existing) {
      merged[keyOf(t)] = t;
    }
    for (final t in additions) {
      merged[keyOf(t)] = t;
    }
    await _writeTombstones(prefs, userId, merged.values.toList());
  }

  Future<void> _saveOfflineVault(
    SharedPreferences prefs,
    String userId,
    List<_DeletionTombstone> tombstones, {
    List<String> pendingAvatarCleanups = const [],
  }) async {
    final data = <String, String>{};
    for (final key in syncedLocalKeys) {
      final val = prefs.getString(key);
      if (val != null) {
        data[key] = val;
      }
    }
    final payload = {
      'data': data,
      'tombstones': tombstones.map((t) => t.toJson()).toList(),
      if (pendingAvatarCleanups.isNotEmpty)
        'pendingAvatarCleanups': pendingAvatarCleanups,
      'savedAt': DateTime.now().toIso8601String(),
    };
    await prefs.setString('$_offlineVaultPrefix$userId', jsonEncode(payload));
  }

  List<String> _readPendingAvatarCleanups(
    SharedPreferences prefs,
    String userId,
  ) {
    final raw = prefs.getString('$_pendingAvatarCleanupPrefix$userId');
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final seen = <String>{};
      final result = <String>[];
      for (final item in decoded) {
        final path = item?.toString().trim() ?? '';
        if (path.isNotEmpty &&
            path.startsWith('$userId/') &&
            seen.add(path)) {
          result.add(path);
        }
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writePendingAvatarCleanups(
    SharedPreferences prefs,
    String userId,
    List<String> paths,
  ) async {
    final key = '$_pendingAvatarCleanupPrefix$userId';
    final seen = <String>{};
    final filtered = <String>[];
    for (final raw in paths) {
      final path = raw.trim();
      if (path.isNotEmpty &&
          path.startsWith('$userId/') &&
          seen.add(path)) {
        filtered.add(path);
      }
    }
    if (filtered.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, jsonEncode(filtered));
  }

  Future<void> _addPendingAvatarCleanup(
    SharedPreferences prefs,
    String userId,
    String oldPath,
  ) async {
    final clean = oldPath.trim();
    if (clean.isEmpty || !clean.startsWith('$userId/')) return;
    final existing = _readPendingAvatarCleanups(prefs, userId);
    if (existing.contains(clean)) return;
    await _writePendingAvatarCleanups(prefs, userId, [...existing, clean]);
  }

  Future<void> _flushPendingAvatarCleanups(
    SharedPreferences prefs,
    String userId, {
    required String? activeDbAvatarPath,
  }) async {
    final pending = _readPendingAvatarCleanups(prefs, userId);
    if (pending.isEmpty) return;

    final remaining = <String>[];
    Object? firstError;
    for (var i = 0; i < pending.length; i++) {
      final oldPath = pending[i];
      if (!oldPath.startsWith('$userId/') || oldPath == activeDbAvatarPath) {
        continue;
      }
      try {
        await _photoGateway.deletePrivatePhoto(oldPath);
      } catch (e) {
        firstError ??= e;
        remaining.addAll(pending.sublist(i));
        break;
      }
    }
    await _writePendingAvatarCleanups(prefs, userId, remaining);
    if (firstError != null) {
      throw firstError;
    }
  }

  Future<bool> _restoreOfflineVaultIfPresent(
    SharedPreferences prefs,
    String userId,
  ) async {
    final vaultKey = '$_offlineVaultPrefix$userId';
    final raw = prefs.getString(vaultKey);
    if (raw == null || raw.trim().isEmpty) return false;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await prefs.remove(vaultKey);
        return false;
      }
      final rawData = decoded['data'];
      if (rawData is Map) {
        for (final entry in rawData.entries) {
          final k = entry.key.toString();
          final v = entry.value?.toString();
          if (syncedLocalKeys.contains(k) && v != null) {
            await prefs.setString(k, v);
          }
        }
      }
      final rawTombstones = decoded['tombstones'];
      if (rawTombstones is List) {
        final restored = rawTombstones
            .map(_DeletionTombstone.fromJson)
            .whereType<_DeletionTombstone>()
            .toList();
        if (restored.isNotEmpty) {
          await _appendTombstones(prefs, userId, restored);
        }
      }
      final rawCleanups = decoded['pendingAvatarCleanups'];
      if (rawCleanups is List) {
        for (final item in rawCleanups) {
          final path = item?.toString().trim() ?? '';
          if (path.isNotEmpty) {
            await _addPendingAvatarCleanup(prefs, userId, path);
          }
        }
      }
      await prefs.setBool('$_dirtyFlagPrefix$userId', true);
      await prefs.remove(vaultKey);
      return true;
    } catch (_) {
      await prefs.remove(vaultKey);
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // PUSH: Tombstone Delete + Foto Storage + Upsert PostgreSQL
  // ---------------------------------------------------------------------------
  Future<({int uploaded, int deleted, int photosUploaded, int photoErrors})>
      _pushAllLocalToCloud(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    var count = 0;
    var deletedCount = 0;
    var photosUploaded = 0;
    var photoErrors = 0;

    // 0. Flush deletion tombstones first (hanya item yang memang dihapus eksplisit)
    final tombstones = _readTombstones(prefs, uid);
    if (tombstones.isNotEmpty) {
      final remaining = <_DeletionTombstone>[];
      Object? firstDeleteError;
      for (var i = 0; i < tombstones.length; i++) {
        final tombstone = tombstones[i];
        try {
          await _gateway.deleteRow(
            userId: uid,
            table: tombstone.table,
            clientId: tombstone.clientId,
            planKind: tombstone.planKind,
          );
          deletedCount++;
          for (final photoPath in tombstone.cloudPhotoPaths) {
            if (photoPath.startsWith('$uid/') &&
                !_isPhotoReferencedLocally(prefs, photoPath)) {
              await _photoGateway.deletePrivatePhoto(photoPath);
            }
          }
        } catch (e) {
          firstDeleteError ??= e;
          remaining.addAll(tombstones.sublist(i));
          break;
        }
      }
      await _writeTombstones(prefs, uid, remaining);
      if (firstDeleteError != null) {
        throw firstDeleteError;
      }
    }

    // 1. Profil Pengguna + Sinkronisasi Avatar Privat
    final profileRes = await _pushProfileToCloud(prefs, account);
    count += profileRes.uploaded;
    photosUploaded += profileRes.photosUploaded;
    photoErrors += profileRes.photoErrors;

    // 2. SOLAGROW
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solagrow_records',
      userId: uid,
      table: 'solagrow_plants',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
        'legacy_grow',
        '${item['cropId'] ?? ''}|${item['plantingDate'] ?? ''}|${(item['name'] ?? '').toString().trim().toLowerCase()}',
        dupIndex,
      ),
      toRow: (item) {
        final clientId = item['id']!.toString();
        return {
          'client_id': clientId,
          'name': item['name']?.toString() ?? 'Tanaman',
          'crop_id': item['cropId']?.toString() ?? 'cabaiMerahBesar',
          'planting_date':
              item['plantingDate']?.toString() ?? DateTime.now().toIso8601String(),
          'height_cm': (item['height'] as num?)?.toDouble() ?? 0.0,
          'payload_json': item,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
      },
    );

    // 3. SOLAHARVEST
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaharvest_records',
      userId: uid,
      table: 'solaharvest_records',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) {
        final w = (item['weight'] as num?)?.toDouble() ?? 0.0;
        return _deterministicLegacyId(
          'legacy_harvest',
          '${(item['plantName'] ?? '').toString().trim().toLowerCase()}|${item['harvestDate'] ?? ''}|${w.toStringAsFixed(3)}',
          dupIndex,
        );
      },
      toRow: (item) {
        final clientId = item['id']!.toString();
        return {
          'client_id': clientId,
          'plant_name': item['plantName']?.toString() ?? 'Tanaman',
          'crop_id': item['cropId']?.toString() ?? 'cabaiMerahBesar',
          'harvest_date':
              item['harvestDate']?.toString() ?? DateTime.now().toIso8601String(),
          'weight_kg': (item['weight'] as num?)?.toDouble() ?? 0.0,
          'payload_json': item,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
      },
    );

    // 4. SOLASEED (termasuk upload foto privat bila tersedia lokal & belum ada cloudPhotoPath)
    final seedPhotoRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solaseed_records_v1',
      userId: uid,
      moduleName: 'solaseed',
    );
    photosUploaded += seedPhotoRes.uploaded;
    photoErrors += seedPhotoRes.errors;
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaseed_records_v1',
      userId: uid,
      table: 'solaseed_records',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
        'seed',
        '${item['createdAt'] ?? ''}',
        dupIndex,
      ),
      toRow: (item) {
        final clientId = item['id']!.toString();
        final storagePath = item['cloudPhotoPath']?.toString().trim();
        return {
          'client_id': clientId,
          'plant_type': item['plantType']?.toString() ?? 'Belum dapat dipastikan',
          'sample_type': item['sampleType']?.toString() ?? 'tidak_pasti',
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'photo_storage_path':
              (storagePath != null && storagePath.isNotEmpty) ? storagePath : null,
          'payload_json': item,
          'created_at':
              item['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 5. SOLASOIL
    final soilPhotoRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solasoil_analyses_v1',
      userId: uid,
      moduleName: 'solasoil',
    );
    photosUploaded += soilPhotoRes.uploaded;
    photoErrors += soilPhotoRes.errors;
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solasoil_analyses_v1',
      userId: uid,
      table: 'solasoil_records',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
        'soil',
        '${item['analyzedAtIso'] ?? ''}',
        dupIndex,
      ),
      toRow: (item) {
        final clientId = item['id']!.toString();
        final storagePath = item['cloudPhotoPath']?.toString().trim();
        return {
          'client_id': clientId,
          'is_photo_analysis': item['isPhotoAnalysis'] == true,
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'photo_storage_path':
              (storagePath != null && storagePath.isNotEmpty) ? storagePath : null,
          'payload_json': item,
          'analyzed_at':
              item['analyzedAtIso']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 6. SOLACARE
    final carePhotoRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solacare_records',
      userId: uid,
      moduleName: 'solacare',
    );
    photosUploaded += carePhotoRes.uploaded;
    photoErrors += carePhotoRes.errors;
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solacare_records',
      userId: uid,
      table: 'solacare_records',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
        'care',
        '${item['createdAt'] ?? ''}',
        dupIndex,
      ),
      toRow: (item) {
        final clientId = item['id']!.toString();
        final storagePath = item['cloudPhotoPath']?.toString().trim();
        return {
          'client_id': clientId,
          'plant_type': item['plantType']?.toString() ?? 'Deteksi Otomatis',
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'photo_storage_path':
              (storagePath != null && storagePath.isNotEmpty) ? storagePath : null,
          'payload_json': item,
          'created_at':
              item['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 7. SOLASPACE (Manual, AI Garden, & AI Garden Visualization)
    final gardenPhotoRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solaspace_ai_garden_records',
      userId: uid,
      moduleName: 'solaspace',
    );
    photosUploaded += gardenPhotoRes.uploaded;
    photoErrors += gardenPhotoRes.errors;

    final vizBeforeRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solaspace_ai_garden_visualizations',
      userId: uid,
      moduleName: 'solaspace_viz_before',
      imagePathKey: 'beforeImagePath',
      cloudPathKey: 'cloudBeforePhotoPath',
    );
    photosUploaded += vizBeforeRes.uploaded;
    photoErrors += vizBeforeRes.errors;

    final vizAfterRes = await _syncLocalListPhotos(
      prefs: prefs,
      localKey: 'solaspace_ai_garden_visualizations',
      userId: uid,
      moduleName: 'solaspace_viz_after',
      imagePathKey: 'afterImagePath',
      cloudPathKey: 'cloudAfterPhotoPath',
    );
    photosUploaded += vizAfterRes.uploaded;
    photoErrors += vizAfterRes.errors;

    for (final entry in const [
      ('solaspace_plan_records', 'manual'),
      ('solaspace_ai_garden_records', 'ai_garden'),
      ('solaspace_ai_garden_visualizations', 'ai_garden_visualization'),
    ]) {
      count += await _pushJsonListTable(
        prefs: prefs,
        localKey: entry.$1,
        userId: uid,
        table: 'solaspace_plans',
        planKind: entry.$2,
        onConflict: 'user_id,client_id,plan_kind',
        fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
          'space_${entry.$2}',
          '${item['createdAt'] ?? ''}|${item['title'] ?? ''}',
          dupIndex,
        ),
        toRow: (item) {
          final clientId = item['id']!.toString();
          final storagePath = (item['cloudAfterPhotoPath'] ??
                  item['cloudPhotoPath'] ??
                  item['cloudBeforePhotoPath'])
              ?.toString()
              .trim();
          return {
            'client_id': clientId,
            'plan_kind': entry.$2,
            'photo_storage_path':
                (storagePath != null && storagePath.isNotEmpty) ? storagePath : null,
            'payload_json': item,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        },
      );
    }

    // 8. SOLACLIMATE History
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaclimate_weather_history_v1',
      userId: uid,
      table: 'solaclimate_history',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) {
        final dateKey = item['dateKey']?.toString() ?? '';
        final loc = item['locationLabel']?.toString() ?? '';
        final base = '${dateKey}_${loc.toLowerCase()}'.replaceAll(
          RegExp(r'\s+'),
          '_',
        );
        return dupIndex <= 1 ? base : '${base}_$dupIndex';
      },
      toRow: (item) {
        final dateKey = item['dateKey']?.toString() ?? '';
        final loc = item['locationLabel']?.toString() ?? '';
        return {
          'client_id': item['id']!.toString(),
          'date_key': dateKey,
          'location_label': loc,
          'payload_json': item,
          'recorded_at':
              item['recordedAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 9. SOLALY Conversations
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaly_conversations_v1',
      userId: uid,
      table: 'solaly_messages',
      onConflict: 'user_id,client_id',
      fallbackIdBuilder: (item, dupIndex) => _deterministicLegacyId(
        'solaly',
        '${item['timestamp'] ?? ''}|${item['role'] ?? ''}',
        dupIndex,
      ),
      toRow: (item) {
        final clientId = item['id']!.toString();
        return {
          'client_id': clientId,
          'role': item['role']?.toString() ?? 'user',
          'text_content': item['text']?.toString() ?? '',
          'source': item['source']?.toString() ?? 'userInput',
          'payload_json': item,
          'created_at':
              item['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 10. SOLAFARM State
    final rawFarm = prefs.getString('solafarm_state_v1');
    if (rawFarm != null && rawFarm.trim().isNotEmpty) {
      final decoded = _tryDecodeMap(rawFarm);
      if (decoded != null) {
        await _gateway.upsertRows(
          userId: uid,
          table: 'solafarm_states',
          onConflict: 'user_id',
          rows: [
            {
              'state_json': decoded,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ],
        );
        count++;
      }
    }

    // 11. Auxiliary Module Preferences (KV)
    final kvRows = <Map<String, dynamic>>[];
    for (final key in const [
      'solaterra_active_cultivation_v1',
      'solaclimate_location_prefs',
      'solaclimate_selected_crop',
    ]) {
      final raw = prefs.getString(key);
      if (raw != null && raw.trim().isNotEmpty) {
        kvRows.add({
          'module_key': key,
          'payload_json': {'raw': raw},
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    }
    if (kvRows.isNotEmpty) {
      await _gateway.upsertRows(
        userId: uid,
        table: 'user_module_kv',
        onConflict: 'user_id,module_key',
        rows: kvRows,
      );
      count += kvRows.length;
    }

    try {
      await flushPendingPhotoCleanups();
    } catch (_) {}

    return (
      uploaded: count,
      deleted: deletedCount,
      photosUploaded: photosUploaded,
      photoErrors: photoErrors,
    );
  }

  /// Mengunggah foto lokal yang belum memiliki [cloudPathKey] untuk list modul
  /// tertentu, dan menyimpannya ke item agar tidak diunggah berulang kali.
  Future<({int uploaded, int errors})> _syncLocalListPhotos({
    required SharedPreferences prefs,
    required String localKey,
    required String userId,
    required String moduleName,
    String imagePathKey = 'imagePath',
    String cloudPathKey = 'cloudPhotoPath',
  }) async {
    if (!_photoGateway.isAvailable) return (uploaded: 0, errors: 0);
    final raw = prefs.getString(localKey);
    if (raw == null || raw.trim().isEmpty) return (uploaded: 0, errors: 0);

    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return (uploaded: 0, errors: 0);
    }
    if (decoded is! List || decoded.isEmpty) return (uploaded: 0, errors: 0);

    var uploaded = 0;
    var errors = 0;
    var changed = false;
    final updatedList = <dynamic>[];

    for (var i = 0; i < decoded.length; i++) {
      final entry = decoded[i];
      if (entry is! Map) {
        updatedList.add(entry);
        continue;
      }
      final map = Map<String, dynamic>.from(entry);
      final recordId = (map['id'] ?? '${moduleName}_$i').toString().trim();
      final localPath = (map[imagePathKey] ?? '').toString().trim();
      final existingCloudPath = (map[cloudPathKey] ?? '').toString().trim();

      final cachedEntry = SessionPhotoMemoryCache.instance.getEntry(
        userId: userId,
        moduleName: moduleName,
        recordId: recordId,
      ) ??
          (existingCloudPath.isEmpty
              ? await _persistentPhotoStore.get(
                  userId: userId,
                  moduleName: moduleName,
                  recordId: recordId,
                )
              : null);

      if (existingCloudPath.isNotEmpty) {
        // Foto sudah tersinkron ke cloud: bersihkan salinan offline persisten.
        await _persistentPhotoStore.remove(
          userId: userId,
          moduleName: moduleName,
          recordId: recordId,
        );
      }
      if (existingCloudPath.isEmpty &&
          (localPath.isNotEmpty || cachedEntry != null)) {
        final localBytes = localPath.isNotEmpty
            ? await readLocalPhotoBytesIfExists(localPath)
            : null;
        final bytes = (localBytes != null && localBytes.isNotEmpty)
            ? localBytes
            : cachedEntry?.bytes;
        final uploadFileName = localPath.isNotEmpty
            ? localPath
            : (cachedEntry?.fileName ?? 'photo.jpg');
        if (bytes != null && bytes.isNotEmpty) {
          try {
            final uploadedPath = await _photoGateway.uploadPrivatePhoto(
              userId: userId,
              moduleName: moduleName,
              recordId: recordId,
              bytes: bytes,
              fileName: uploadFileName,
            );
            if (uploadedPath != null && uploadedPath.isNotEmpty) {
              map[cloudPathKey] = uploadedPath;
              changed = true;
              uploaded++;
            } else {
              errors++;
            }
          } catch (_) {
            // Pertahankan localPath/RAM cache; coba ulang pada sync berikutnya.
            errors++;
          }
        }
      }
      updatedList.add(map);
    }

    if (changed) {
      await prefs.setString(localKey, jsonEncode(updatedList));
    }
    return (uploaded: uploaded, errors: errors);
  }

  Future<int> _pushJsonListTable({
    required SharedPreferences prefs,
    required String localKey,
    required String userId,
    required String table,
    String? planKind,
    required String onConflict,
    required String Function(Map<String, dynamic> item, int dupIndex)
        fallbackIdBuilder,
    required Map<String, dynamic> Function(Map<String, dynamic> item) toRow,
  }) async {
    final raw = prefs.getString(localKey);
    if (raw == null || raw.trim().isEmpty) return 0;

    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return 0;
    }
    if (decoded is! List || decoded.isEmpty) return 0;

    final itemsById = <String, Map<String, dynamic>>{};
    final normalizedItems = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    final legacyCounts = <String, int>{};
    var assignedMissingId = false;

    for (final entry in decoded) {
      if (entry is! Map) continue;
      final item = Map<String, dynamic>.from(entry);
      var id = (item['id'] ?? '').toString().trim();
      if (id.isEmpty) {
        final base = fallbackIdBuilder(item, 1);
        final count = (legacyCounts[base] ?? 0) + 1;
        legacyCounts[base] = count;
        id = fallbackIdBuilder(item, count);
        while (!seenIds.add(id)) {
          id = '${base}_${seenIds.length + 1}';
        }
        item['id'] = id;
        assignedMissingId = true;
      } else if (!seenIds.add(id)) {
        // Deduplikasi ID ganda agar batch upsert PostgreSQL tidak melempar 21000.
        continue;
      }
      normalizedItems.add(item);
      itemsById[id] = item;
    }

    if (assignedMissingId && normalizedItems.isNotEmpty) {
      await prefs.setString(localKey, jsonEncode(normalizedItems));
    }
    if (itemsById.isEmpty) return 0;

    // Resolusi konflik & anti-resurrection berbasis manifest per akun:
    // - Jika record pernah disinkronkan dan tidak diubah lokal namun sudah dihapus
    //   di cloud oleh perangkat lain, jangan unggah ulang (cegah resurrection).
    // - Jika cloud memiliki pembaruan lebih baru sedangkan lokal tidak berubah
    //   (atau cloud timestamp lebih baru dari updatedAt lokal), pertahankan cloud.
    final cloudRows = await _gateway.fetchRows(userId: userId, table: table);
    final cloudById = <String, Map<String, dynamic>>{};
    for (final row in cloudRows) {
      if (planKind != null && row['plan_kind']?.toString() != planKind) {
        continue;
      }
      final cid = row['client_id']?.toString().trim() ?? '';
      if (cid.isNotEmpty) {
        cloudById[cid] = row;
      }
    }

    final manifest = _readSyncManifest(prefs, userId);
    final rowsToPush = <Map<String, dynamic>>[];
    final pushedIds = <String, ({String hash, String ts})>{};

    for (final entry in itemsById.entries) {
      final id = entry.key;
      final item = entry.value;
      final mKey = _manifestRecordKey(table, planKind, id);
      final mEntry = manifest[mKey];
      final localHash = _stablePayloadHash(item);
      final cloudRow = cloudById[id];

      if (mEntry != null && mEntry['hash'] == localHash) {
        if (cloudRow == null) {
          // Dihapus di perangkat lain saat perangkat ini tidak mengubah record ini.
          continue;
        }
        final cloudTs = _extractCloudTimestamp(cloudRow);
        final knownTs = mEntry['cloudUpdatedAt']?.toString() ?? '';
        if (cloudTs.isNotEmpty && knownTs.isNotEmpty && cloudTs != knownTs) {
          // Diperbarui di perangkat lain; jangan timpa dengan salinan lokal lama.
          continue;
        }
      } else if (cloudRow != null) {
        final cloudTs = _extractCloudTimestamp(cloudRow);
        final localUpdatedAt = DateTime.tryParse(
          (item['updatedAt'] ?? item['updated_at'] ?? '').toString(),
        );
        final cloudUpdatedAt = DateTime.tryParse(cloudTs);
        if (localUpdatedAt != null &&
            cloudUpdatedAt != null &&
            cloudUpdatedAt.isAfter(localUpdatedAt)) {
          // Konflik Last-Write-Wins: versi cloud lebih baru.
          continue;
        }
      }

      final row = toRow(item);
      rowsToPush.add(row);
      pushedIds[id] = (hash: localHash, ts: _extractCloudTimestamp(row));
    }

    if (rowsToPush.isEmpty) return 0;

    // Tidak menelan exception jaringan / DB agar caller menerima error sebenarnya.
    await _gateway.upsertRows(
      userId: userId,
      table: table,
      rows: rowsToPush,
      onConflict: onConflict,
    );

    for (final entry in pushedIds.entries) {
      manifest[_manifestRecordKey(table, planKind, entry.key)] = {
        'hash': entry.value.hash,
        if (entry.value.ts.isNotEmpty) 'cloudUpdatedAt': entry.value.ts,
      };
    }
    await _writeSyncManifest(prefs, userId, manifest);
    return rowsToPush.length;
  }

  // ---------------------------------------------------------------------------
  // PULL: Supabase PostgreSQL -> Lokal Cache (SharedPreferences)
  // ---------------------------------------------------------------------------
  Future<int> _pullAllCloudToLocal(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    final tombstones = _readTombstones(prefs, uid);
    var count = 0;

    // 1. Profil Pengguna (mempertahankan avatarBase64 lokal jika storage path sama)
    if (await _pullProfileFromCloud(prefs, account)) {
      count++;
    }

    // 2-6, 8-9: List tables
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solagrow_plants',
      localKey: 'solagrow_records',
      orderBy: 'updated_at',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaharvest_records',
      localKey: 'solaharvest_records',
      orderBy: 'harvest_date',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaseed_records',
      localKey: 'solaseed_records_v1',
      orderBy: 'created_at',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solasoil_records',
      localKey: 'solasoil_analyses_v1',
      orderBy: 'analyzed_at',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solacare_records',
      localKey: 'solacare_records',
      orderBy: 'created_at',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaclimate_history',
      localKey: 'solaclimate_weather_history_v1',
      orderBy: 'recorded_at',
      tombstones: tombstones,
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaly_messages',
      localKey: 'solaly_conversations_v1',
      orderBy: 'created_at',
      ascending: true,
      tombstones: tombstones,
    );

    // 7. SOLASPACE (3 plan_kind dipetakan kembali ke 3 key lokal)
    final spaceRows = await _gateway.fetchRows(
      userId: uid,
      table: 'solaspace_plans',
      orderBy: 'updated_at',
    );
    final blockedSpaceKeys = tombstones
        .where((t) => t.table == 'solaspace_plans')
        .map((t) => '${t.planKind ?? ''}|${t.clientId}')
        .toSet();
    final byKind = <String, List<dynamic>>{
      'manual': [],
      'ai_garden': [],
      'ai_garden_visualization': [],
    };
    final manifest = _readSyncManifest(prefs, uid);
    manifest.removeWhere((k, _) => k.startsWith('solaspace_plans|'));
    for (final row in spaceRows) {
      final clientId = row['client_id']?.toString().trim() ?? '';
      final kind = row['plan_kind']?.toString() ?? '';
      if (clientId.isNotEmpty &&
          (blockedSpaceKeys.contains('$kind|$clientId') ||
              blockedSpaceKeys.contains('|$clientId'))) {
        continue;
      }
      final rawPayload = row['payload_json'];
      if (byKind.containsKey(kind) && rawPayload is Map) {
        final payload = Map<String, dynamic>.from(rawPayload);
        if (clientId.isNotEmpty && (payload['id']?.toString().isEmpty ?? true)) {
          payload['id'] = clientId;
        }
        final storagePath = row['photo_storage_path']?.toString().trim() ?? '';
        if (storagePath.isNotEmpty) {
          if (kind == 'ai_garden' &&
              (payload['cloudPhotoPath']?.toString().isEmpty ?? true)) {
            payload['cloudPhotoPath'] = storagePath;
          } else if (kind == 'ai_garden_visualization' &&
              (payload['cloudAfterPhotoPath']?.toString().isEmpty ?? true)) {
            payload['cloudAfterPhotoPath'] = storagePath;
          }
        }
        byKind[kind]!.add(payload);
        if (clientId.isNotEmpty) {
          final ts = _extractCloudTimestamp(row);
          manifest[_manifestRecordKey('solaspace_plans', kind, clientId)] = {
            'hash': _stablePayloadHash(payload),
            if (ts.isNotEmpty) 'cloudUpdatedAt': ts,
          };
        }
      }
    }
    await _writeSyncManifest(prefs, uid, manifest);
    for (final entry in const [
      ('solaspace_plan_records', 'manual'),
      ('solaspace_ai_garden_records', 'ai_garden'),
      ('solaspace_ai_garden_visualizations', 'ai_garden_visualization'),
    ]) {
      final list = byKind[entry.$2]!;
      if (list.isNotEmpty || prefs.containsKey(entry.$1)) {
        await prefs.setString(entry.$1, jsonEncode(list));
      }
    }
    count += spaceRows.length;

    // 10. SOLAFARM
    final farmRow = await _gateway.fetchSingle(
      userId: uid,
      table: 'solafarm_states',
    );
    if (farmRow != null && farmRow['state_json'] is Map) {
      await prefs.setString(
        'solafarm_state_v1',
        jsonEncode(farmRow['state_json']),
      );
      count++;
    }

    // 11. Auxiliary KV
    final kvRows = await _gateway.fetchRows(
      userId: uid,
      table: 'user_module_kv',
    );
    for (final row in kvRows) {
      final key = row['module_key']?.toString() ?? '';
      final payload = row['payload_json'];
      if (key.isNotEmpty && payload is Map && payload['raw'] is String) {
        await prefs.setString(key, payload['raw'] as String);
        count++;
      }
    }

    return count;
  }

  Future<int> _pullListTable({
    required SharedPreferences prefs,
    required String userId,
    required String table,
    required String localKey,
    String? orderBy,
    bool ascending = false,
    required List<_DeletionTombstone> tombstones,
  }) async {
    final rows = await _gateway.fetchRows(
      userId: userId,
      table: table,
      orderBy: orderBy,
      ascending: ascending,
    );
    final blockedIds = tombstones
        .where((t) => t.table == table)
        .map((t) => t.clientId)
        .toSet();

    final manifest = _readSyncManifest(prefs, userId);
    manifest.removeWhere((k, _) => k.startsWith('$table||'));

    final payloads = <Map<String, dynamic>>[];
    for (final row in rows) {
      final clientId = row['client_id']?.toString().trim() ?? '';
      if (clientId.isNotEmpty && blockedIds.contains(clientId)) continue;
      final rawPayload = row['payload_json'];
      if (rawPayload is! Map) continue;
      final payload = Map<String, dynamic>.from(rawPayload);
      if (clientId.isNotEmpty && (payload['id']?.toString().isEmpty ?? true)) {
        payload['id'] = clientId;
      }
      final storagePath = row['photo_storage_path']?.toString().trim() ?? '';
      if (storagePath.isNotEmpty &&
          (payload['cloudPhotoPath']?.toString().isEmpty ?? true)) {
        payload['cloudPhotoPath'] = storagePath;
      }
      payloads.add(payload);
      if (clientId.isNotEmpty) {
        final ts = _extractCloudTimestamp(row);
        manifest[_manifestRecordKey(table, null, clientId)] = {
          'hash': _stablePayloadHash(payload),
          if (ts.isNotEmpty) 'cloudUpdatedAt': ts,
        };
      }
    }
    await _writeSyncManifest(prefs, userId, manifest);

    if (payloads.isNotEmpty || prefs.containsKey(localKey)) {
      await prefs.setString(localKey, jsonEncode(payloads));
    }
    return payloads.length;
  }

  Future<({int uploaded, int photosUploaded, int photoErrors})>
      _pushProfileToCloud(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    var count = 0;
    var photosUploaded = 0;
    var photoErrors = 0;
    String? activeDbAvatarPath;
    var hasCommittedProfileUpsert = false;

    final rawProfile = prefs.getString('solaterra_user_profile_v1');
    if (rawProfile != null && rawProfile.trim().isNotEmpty) {
      final decoded = _tryDecodeMap(rawProfile);
      if (decoded != null) {
        final name = (decoded['displayName']?.toString().trim() ?? '').isNotEmpty
            ? decoded['displayName'].toString().trim()
            : account.displayName;

        var avatarStoragePath =
            (decoded['avatarStoragePath'] ?? '').toString().trim();
        var avatarSyncHash =
            (decoded['avatarSyncHash'] ?? '').toString().trim();
        final avatarBase64 = (decoded['avatarBase64'] ?? '').toString().trim();
        var avatarUploadFailed = false;

        var resolvedUsername = account.username
            .trim()
            .replaceAll(RegExp(r'\s+'), ' ')
            .toLowerCase();
        Map<String, dynamic>? existingProfileRow;
        if (resolvedUsername.isEmpty || avatarStoragePath.isEmpty) {
          existingProfileRow = await _gateway.fetchSingle(
            userId: uid,
            table: 'user_profiles',
          );
        }
        final rawServerAvatar =
            existingProfileRow?['avatar_storage_path']?.toString().trim() ?? '';
        final existingServerAvatarPath =
            rawServerAvatar.startsWith('$uid/') ? rawServerAvatar : '';
        final knownPreviousAvatarPath = avatarStoragePath.startsWith('$uid/')
            ? avatarStoragePath
            : existingServerAvatarPath;

        if (avatarBase64.isNotEmpty && _photoGateway.isAvailable) {
          try {
            final bytes = base64Decode(avatarBase64);
            final currentHash =
                CloudPhotoStorageService.computePhotoFingerprint(bytes);
            if (avatarStoragePath.isEmpty || avatarSyncHash != currentHash) {
              final newPath = await _photoGateway.uploadPrivatePhoto(
                userId: uid,
                moduleName: 'avatar',
                recordId: 'avatar_$currentHash',
                bytes: bytes,
                fileName: 'avatar.jpg',
              );
              if (newPath != null && newPath.isNotEmpty) {
                if (knownPreviousAvatarPath.isNotEmpty &&
                    knownPreviousAvatarPath != newPath &&
                    knownPreviousAvatarPath.startsWith('$uid/')) {
                  await _addPendingAvatarCleanup(
                    prefs,
                    uid,
                    knownPreviousAvatarPath,
                  );
                }
                avatarStoragePath = newPath;
                avatarSyncHash = currentHash;
                decoded['avatarStoragePath'] = newPath;
                decoded['avatarSyncHash'] = currentHash;
                await prefs.setString(
                  'solaterra_user_profile_v1',
                  jsonEncode(decoded),
                );
                photosUploaded++;
              } else {
                avatarUploadFailed = true;
                photoErrors++;
              }
            }
          } catch (_) {
            avatarUploadFailed = true;
            photoErrors++;
          }
        }

        if (resolvedUsername.isEmpty) {
          final existingUser =
              existingProfileRow?['username']?.toString().trim() ?? '';
          resolvedUsername = existingUser.isNotEmpty
              ? existingUser
              : 'user_${uid.replaceAll('-', '').substring(0, 8)}';
        }
        if (avatarBase64.isEmpty &&
            avatarStoragePath.isEmpty &&
            !avatarUploadFailed &&
            existingServerAvatarPath.isNotEmpty) {
          await _addPendingAvatarCleanup(prefs, uid, existingServerAvatarPath);
        }

        final dbAvatarStoragePath = avatarStoragePath.isNotEmpty
            ? avatarStoragePath
            : (avatarUploadFailed && existingServerAvatarPath.isNotEmpty
                ? existingServerAvatarPath
                : null);

        await _gateway.upsertRows(
          userId: uid,
          table: 'user_profiles',
          onConflict: 'user_id',
          rows: [
            {
              'full_name': name.length >= 2 ? name : 'Pengguna SOLATERRA',
              'username': resolvedUsername,
              'email': account.email,
              'role': decoded['role']?.toString() ?? 'Petani',
              'location': decoded['location']?.toString() ?? '',
              'farming_focus': decoded['farmingFocus']?.toString() ?? '',
              'avatar_preset': decoded['avatarPreset']?.toString() ?? 'leaf',
              'avatar_storage_path': dbAvatarStoragePath,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ],
        );
        hasCommittedProfileUpsert = true;
        activeDbAvatarPath = dbAvatarStoragePath;
        count++;
      }
    }

    if (hasCommittedProfileUpsert &&
        _readPendingAvatarCleanups(prefs, uid).isNotEmpty) {
      await _flushPendingAvatarCleanups(
        prefs,
        uid,
        activeDbAvatarPath: activeDbAvatarPath,
      );
    } else if (_readPendingAvatarCleanups(prefs, uid).isNotEmpty) {
      final serverRow = await _gateway.fetchSingle(
        userId: uid,
        table: 'user_profiles',
      );
      if (serverRow != null) {
        final serverAvatar =
            serverRow['avatar_storage_path']?.toString().trim() ?? '';
        await _flushPendingAvatarCleanups(
          prefs,
          uid,
          activeDbAvatarPath: serverAvatar.isNotEmpty ? serverAvatar : null,
        );
      }
    }

    return (
      uploaded: count,
      photosUploaded: photosUploaded,
      photoErrors: photoErrors,
    );
  }

  Future<bool> _pullProfileFromCloud(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    final profileRow = await _gateway.fetchSingle(
      userId: uid,
      table: 'user_profiles',
    );
    if (profileRow == null) return false;

    final existingRaw = prefs.getString('solaterra_user_profile_v1');
    final existingMap =
        existingRaw != null ? _tryDecodeMap(existingRaw) : null;
    final serverAvatarPath =
        profileRow['avatar_storage_path']?.toString().trim() ?? '';
    final localAvatarPath =
        existingMap?['avatarStoragePath']?.toString().trim() ?? '';
    final localAvatarBase64 =
        existingMap?['avatarBase64']?.toString().trim() ?? '';
    final localAvatarHash =
        existingMap?['avatarSyncHash']?.toString().trim() ?? '';

    final hasUnsyncedLocalChanges =
        prefs.getBool('$_dirtyFlagPrefix$uid') == true;
    final keepLocalBase64 = localAvatarBase64.isNotEmpty &&
        (hasUnsyncedLocalChanges ||
            serverAvatarPath.isEmpty ||
            localAvatarPath == serverAvatarPath);

    final localProfile = <String, dynamic>{
      'displayName':
          profileRow['full_name']?.toString() ?? account.displayName,
      'role': profileRow['role']?.toString() ?? 'Petani',
      'location': profileRow['location']?.toString() ?? '',
      'farmingFocus': profileRow['farming_focus']?.toString() ?? '',
      'avatarPreset': profileRow['avatar_preset']?.toString() ?? 'leaf',
      if (serverAvatarPath.isNotEmpty) 'avatarStoragePath': serverAvatarPath,
      if (keepLocalBase64) 'avatarBase64': localAvatarBase64,
      if (keepLocalBase64 && localAvatarHash.isNotEmpty)
        'avatarSyncHash': localAvatarHash,
      'updatedAt':
          profileRow['updated_at']?.toString() ??
          DateTime.now().toIso8601String(),
    };
    await prefs.setString(
      'solaterra_user_profile_v1',
      jsonEncode(localProfile),
    );
    return true;
  }

  String _manifestRecordKey(String table, String? planKind, String clientId) =>
      '$table|${planKind ?? ''}|$clientId';

  Map<String, Map<String, dynamic>> _readSyncManifest(
    SharedPreferences prefs,
    String userId,
  ) {
    final raw = prefs.getString('$_manifestPrefix$userId');
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          out[entry.key.toString()] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeSyncManifest(
    SharedPreferences prefs,
    String userId,
    Map<String, Map<String, dynamic>> manifest,
  ) async {
    final key = '$_manifestPrefix$userId';
    if (manifest.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, jsonEncode(manifest));
  }

  String _extractCloudTimestamp(Map<String, dynamic> row) {
    for (final key in const [
      'updated_at',
      'created_at',
      'analyzed_at',
      'recorded_at',
    ]) {
      final val = row[key]?.toString().trim() ?? '';
      if (val.isNotEmpty) return val;
    }
    return '';
  }

  String _stablePayloadHash(Map<String, dynamic> item) {
    final normalized = Map<String, dynamic>.from(item)
      ..remove('cloudPhotoPath')
      ..remove('cloudBeforePhotoPath')
      ..remove('cloudAfterPhotoPath');
    return _deterministicLegacyId('h', jsonEncode(normalized), 1);
  }

  Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  String _deterministicLegacyId(String prefix, String raw, int dupIndex) {
    var hash = 0x811c9dc5;
    for (final code in raw.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final base = '${prefix}_${hash.toRadixString(16).padLeft(8, '0')}';
    return dupIndex <= 1 ? base : '${base}_$dupIndex';
  }
}
