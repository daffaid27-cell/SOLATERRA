import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';
import 'package:solaterra/features/profile/models/user_profile.dart';
import 'package:solaterra/features/profile/services/user_profile_service.dart';

class _InMemoryProfileDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, dynamic>>> _tables = {};
  bool simulateOffline = false;

  @override
  bool get isAvailable => true;

  void _ensureOnline() {
    if (simulateOffline) {
      throw Exception('ClientException: Failed to fetch');
    }
  }

  Map<String, dynamic>? rawProfile(String userId) {
    final row = _tables['user_profiles']?[userId];
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  int profileCountForUser(String userId) {
    final t = _tables['user_profiles'];
    if (t == null) return 0;
    return t.values.where((r) => r['user_id'] == userId).length;
  }

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    _ensureOnline();
    final t = _tables.putIfAbsent(table, () => {});
    for (final row in rows) {
      final copy = Map<String, dynamic>.from(row)..['user_id'] = userId;
      final key = table == 'user_profiles'
          ? userId
          : '$userId|${copy['client_id'] ?? copy['module_key'] ?? ''}';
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
    _ensureOnline();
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
    _ensureOnline();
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

class _InMemoryPhotoStorage implements CloudPhotoGateway {
  final Map<String, Uint8List> files = {};
  bool simulateOffline = false;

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
    if (simulateOffline) {
      throw Exception('ClientException: Failed to fetch');
    }
    final path = '$userId/$moduleName/$recordId.jpg';
    files[path] = bytes;
    return path;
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

  const userA = AuthAccount(
    userId: 'uid_user_a',
    email: 'a@example.com',
    fullName: 'Dadang Wahyu',
    username: 'dadangwahyu_test',
  );
  const userB = AuthAccount(
    userId: 'uid_user_b',
    email: 'b@example.com',
    fullName: 'Siti Aminah',
    username: 'siti_aminah',
  );

  test('BATCH 2.7.1 — Sinkronisasi profil penuh lintas Browser A & Browser B + avatar Storage', () async {
    final db = _InMemoryProfileDb();
    final storage = _InMemoryPhotoStorage();
    final prefsA = <String, Object>{};
    final prefsB = <String, Object>{};

    // 1. Browser A login & simpan profil lengkap + avatar foto
    SharedPreferences.setMockInitialValues(prefsA);
    final syncA = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    final serviceA = UserProfileService(syncService: syncA);
    await syncA.syncOnLogin(userA);

    final avatarBytes = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3, 4]);
    final savedA = await serviceA.saveProfile(
      UserProfile(
        displayName: 'Dadang Wahyu',
        role: 'Petani',
        location: 'Lembang, Bandung Barat',
        farmingFocus: 'Cabai Merah & Tomat',
        avatarPreset: UserAvatarPreset.harvest,
        avatarBase64: base64Encode(avatarBytes),
      ),
    );
    expect(savedA.avatarStoragePath, isNotNull);
    expect(savedA.avatarStoragePath!.startsWith('uid_user_a/avatar/'), isTrue);
    expect(storage.files.containsKey(savedA.avatarStoragePath), isTrue);

    // Pastikan tersimpan di Supabase user_profiles tanpa duplikat
    final cloudRow1 = db.rawProfile('uid_user_a');
    expect(cloudRow1, isNotNull);
    expect(cloudRow1!['full_name'], 'Dadang Wahyu');
    expect(cloudRow1['location'], 'Lembang, Bandung Barat');
    expect(cloudRow1['farming_focus'], 'Cabai Merah & Tomat');
    expect(cloudRow1['avatar_preset'], 'harvest');
    expect(db.profileCountForUser('uid_user_a'), 1);

    // Simpan state prefs Browser A
    final spA = await SharedPreferences.getInstance();
    for (final k in spA.getKeys()) {
      prefsA[k] = spA.get(k)!;
    }

    // 2. Browser B login dengan akun sama -> seluruh informasi profil muncul
    SharedPreferences.setMockInitialValues(prefsB);
    final syncB = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    final serviceB = UserProfileService(syncService: syncB);
    await syncB.syncOnLogin(userA);

    final loadedB = await serviceB.loadProfile();
    expect(loadedB.displayName, 'Dadang Wahyu');
    expect(loadedB.role, 'Petani');
    expect(loadedB.location, 'Lembang, Bandung Barat');
    expect(loadedB.farmingFocus, 'Cabai Merah & Tomat');
    expect(loadedB.avatarPreset, UserAvatarPreset.harvest);
    expect(loadedB.avatarStoragePath, savedA.avatarStoragePath);

    // 3. Ubah lokasi melalui Browser B -> refresh Browser B -> perubahan tetap tersimpan
    await serviceB.saveProfile(
      loadedB.copyWith(location: 'Garut, Jawa Barat'),
    );
    final spB = await SharedPreferences.getInstance();
    for (final k in spB.getKeys()) {
      prefsB[k] = spB.get(k)!;
    }
    // Simulasikan refresh Browser B
    SharedPreferences.setMockInitialValues(prefsB);
    final syncBRefresh = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncBRefresh.syncOnLogin(userA);
    final refreshedB =
        await UserProfileService(syncService: syncBRefresh).loadProfile();
    expect(refreshedB.location, 'Garut, Jawa Barat');
    expect(db.profileCountForUser('uid_user_a'), 1);

    // 4. Buka kembali Browser A -> perubahan lokasi dari Browser B dimuat otomatis
    SharedPreferences.setMockInitialValues(prefsA);
    final loadedBackA = await serviceA.loadProfile();
    expect(loadedBackA.location, 'Garut, Jawa Barat');
  });

  test('BATCH 2.7.1 — Isolasi antar akun & keamanan offline / cache kosong', () async {
    final db = _InMemoryProfileDb();
    final storage = _InMemoryPhotoStorage();

    // User A simpan profil
    SharedPreferences.setMockInitialValues({});
    final syncA = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncA.syncOnLogin(userA);
    await UserProfileService(syncService: syncA).saveProfile(
      const UserProfile(
        displayName: 'Dadang Wahyu',
        location: 'Bandung',
      ),
    );

    // User B login -> tidak pernah melihat profil User A
    SharedPreferences.setMockInitialValues({});
    final syncB = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncB.syncOnLogin(userB);
    final profileB = await UserProfileService(syncService: syncB).loadProfile();
    expect(profileB.displayName, isNot('Dadang Wahyu'));
    expect(profileB.location, isNot('Bandung'));

    // Offline pada Browser A -> loadProfile tidak menimpa data lokal dengan profil kosong
    SharedPreferences.setMockInitialValues({
      UserProfileService.storageKey: jsonEncode(
        const UserProfile(
          displayName: 'Dadang Offline',
          location: 'Subang',
        ).toJson(),
      ),
    });
    db.simulateOffline = true;
    final syncOffline = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncOffline.syncOnLogin(userA);
    final offlineLoaded =
        await UserProfileService(syncService: syncOffline).loadProfile();
    expect(offlineLoaded.displayName, 'Dadang Offline');
    expect(offlineLoaded.location, 'Subang');

    // Cache lokal kosong saat online TIDAK menghapus profil User A di cloud
    db.simulateOffline = false;
    SharedPreferences.setMockInitialValues({});
    final syncFresh = CloudSyncService(
      gateway: db,
      photoGateway: storage,
      persistentPhotoStore: InMemoryPersistentPhotoStore(),
    );
    await syncFresh.syncOnLogin(userA);
    expect(db.rawProfile('uid_user_a')?['location'], 'Bandung');
  });
}
