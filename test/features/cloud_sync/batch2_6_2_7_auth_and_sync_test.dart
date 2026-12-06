import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_gate.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/auth/services/supabase_config.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';

class _InMemoryCloudDb implements CloudDatabaseGateway {
  final Map<String, Map<String, Map<String, dynamic>>> _tables = {};
  bool simulateOffline = false;

  @override
  bool get isAvailable => true;

  void _ensureOnline() {
    if (simulateOffline) {
      throw Exception('ClientException: Failed to fetch (offline)');
    }
  }

  String _rowKey(String table, String userId, Map<String, dynamic> row) {
    final cid = row['client_id']?.toString() ?? '';
    if (table == 'user_profiles' || table == 'solafarm_states') {
      return userId;
    }
    if (table == 'user_module_kv') {
      return '$userId|${row['module_key']}';
    }
    if (table == 'solaspace_plans') {
      return '$userId|$cid|${row['plan_kind'] ?? ''}';
    }
    return '$userId|$cid';
  }

  List<Map<String, dynamic>> rawRowsForUser(String table, String userId) {
    final t = _tables[table];
    if (t == null) return const [];
    return t.values
        .where((r) => r['user_id'] == userId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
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
      t[_rowKey(table, userId, copy)] = copy;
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
    return rawRowsForUser(table, userId);
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    _ensureOnline();
    final rows = rawRowsForUser(table, userId);
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {
    _ensureOnline();
    final t = _tables[table];
    if (t == null) return;
    t.removeWhere((_, row) {
      if (row['user_id'] != userId || row['client_id'] != clientId) {
        return false;
      }
      if (planKind != null &&
          planKind.isNotEmpty &&
          row['plan_kind'] != planKind) {
        return false;
      }
      return true;
    });
  }
}

class _NoopPhotoGateway implements CloudPhotoGateway {
  @override
  bool get isAvailable => false;

  @override
  Future<String?> uploadPrivatePhoto({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async =>
      null;

  @override
  Future<Uint8List?> downloadPrivatePhotoBytes(String storagePath) async => null;

  @override
  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  }) async =>
      null;

  @override
  Future<void> deletePrivatePhoto(String storagePath) async {}
}

class _FakeUserRecord {
  final AuthAccount account;
  final String password;
  _FakeUserRecord(this.account, this.password);
}

class _FakeAuthGateway implements AuthGateway {
  final Map<String, _FakeUserRecord> _usersByEmail = {};
  final Map<String, String> _uidByNormalizedUsername = {};
  final StreamController<AuthAccount?> _controller =
      StreamController<AuthAccount?>.broadcast();
  AuthAccount? _current;

  _FakeAuthGateway({AuthAccount? initialAccount}) : _current = initialAccount;

  @override
  bool get isConfigured => true;

  @override
  AuthAccount? get currentAccount => _current;

  @override
  Stream<AuthAccount?> get authStateChanges => _controller.stream;

  void emitExternalSwitch(AuthAccount? account) {
    _current = account;
    _controller.add(account);
  }

  @override
  Future<AuthAccount?> resolveCurrentAccount() async => _current;

  @override
  Future<bool> isUsernameAvailable(String username) async {
    final clean = AuthValidators.normalizeUsername(username);
    if (AuthValidators.validateUsername(clean) != null) return false;
    return !_uidByNormalizedUsername.containsKey(clean);
  }

  @override
  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final cleanUsername = AuthValidators.normalizeUsername(username);
    final cleanEmail = email.trim().toLowerCase();

    if (!(await isUsernameAvailable(cleanUsername))) {
      throw const SolaterraAuthException(
        'Username sudah digunakan. Pilih username unik lainnya.',
        type: SolaterraAuthErrorType.validation,
      );
    }
    if (_usersByEmail.containsKey(cleanEmail)) {
      throw const SolaterraAuthException(
        'Email sudah terdaftar. Silakan masuk atau gunakan fitur Lupa Password.',
      );
    }

    final uid = 'uid_${_usersByEmail.length + 1}';
    final account = AuthAccount(
      userId: uid,
      email: cleanEmail,
      fullName: cleanName,
      username: cleanUsername,
    );
    _usersByEmail[cleanEmail] = _FakeUserRecord(account, password);
    _uidByNormalizedUsername[cleanUsername] = uid;
    _current = account;
    _controller.add(account);
    return AuthSignUpOutcome(
      account: account,
      requiresEmailVerification: false,
      message: 'Akun berhasil dibuat!',
    );
  }

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    final record = _usersByEmail[email.trim().toLowerCase()];
    if (record == null || record.password != password) {
      throw const SolaterraAuthException(
        'Email atau password salah. Silakan periksa kembali.',
      );
    }
    _current = record.account;
    _controller.add(record.account);
    return record.account;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  void dispose() {
    _controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BATCH 2.6 — Stabilisasi Supabase & Autentikasi', () {
    test('RPC username tersedia vs sudah digunakan (normalisasi spasi & huruf)', () async {
      final auth = _FakeAuthGateway();
      addTearDown(auth.dispose);

      expect(await auth.isUsernameAvailable('dadangwahyu_test'), isTrue);
      await auth.signUp(
        fullName: 'Dadang Wahyu',
        username: 'Dadang  Wahyu',
        email: 'dadang@example.com',
        password: 'password123',
      );
      expect(await auth.isUsernameAvailable('dadang wahyu'), isFalse);
      expect(await auth.isUsernameAvailable('  DADANG   WAHYU  '), isFalse);
      expect(await auth.isUsernameAvailable('user_baru_123'), isTrue);
    });

    test('Registrasi berhasil, registrasi duplikat ditolak, login & logout stabil', () async {
      final auth = _FakeAuthGateway();
      addTearDown(auth.dispose);

      final outcome = await auth.signUp(
        fullName: 'Petani A',
        username: 'petani_a',
        email: 'a@example.com',
        password: 'secret123',
      );
      expect(outcome.account, isNotNull);
      expect(outcome.account!.userId, 'uid_1');

      await expectLater(
        () => auth.signUp(
          fullName: 'Petani A2',
          username: 'petani_a',
          email: 'a2@example.com',
          password: 'secret123',
        ),
        throwsA(isA<SolaterraAuthException>()),
      );

      await auth.signOut();
      expect(auth.currentAccount, isNull);

      await expectLater(
        () => auth.signIn(email: 'a@example.com', password: 'wrong'),
        throwsA(isA<SolaterraAuthException>()),
      );

      final loggedIn = await auth.signIn(
        email: 'a@example.com',
        password: 'secret123',
      );
      expect(loggedIn.userId, 'uid_1');
      expect(loggedIn.username, 'petani_a');
    });

    test('Deteksi format key sb_publishable_ vs Legacy JWT & klasifikasi PostgrestException', () {
      expect(SupabaseConfig.isNewPublishableKey('sb_publishable_abc123'), isTrue);
      expect(SupabaseConfig.isLegacyJwtAnonKey('sb_publishable_abc123'), isFalse);
      expect(
        SupabaseConfig.isLegacyJwtAnonKey('eyJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJzdXBhYmFzZSJ9.sig'),
        isTrue,
      );

      final uniqueErr = AuthErrorClassifier.classify(
        const PostgrestException(
          message: 'duplicate key value violates unique constraint "user_profiles_username"',
          code: '23505',
        ),
      );
      expect(uniqueErr.type, SolaterraAuthErrorType.validation);

      final jwtErr = AuthErrorClassifier.classify(
        const PostgrestException(message: 'Invalid JWT', code: 'PGRST301'),
      );
      expect(jwtErr.type, SolaterraAuthErrorType.configuration);
    });

    testWidgets('AuthGate: session restoration, error sync tidak macet, logout & switch akun', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = _InMemoryCloudDb();
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      final userA = const AuthAccount(
        userId: 'uid_a',
        email: 'a@example.com',
        fullName: 'User A',
        username: 'user_a',
      );
      final userB = const AuthAccount(
        userId: 'uid_b',
        email: 'b@example.com',
        fullName: 'User B',
        username: 'user_b',
      );
      final auth = _FakeAuthGateway(initialAccount: userA);
      addTearDown(auth.dispose);

      // Simulasikan cold-start dengan sesi persisten User A
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            authGateway: auth,
            cloudSyncService: sync,
            authenticatedBuilder: (context, account, onLogout) {
              return Scaffold(
                body: Column(
                  children: [
                    Text('ACTIVE:${account.userId}:${account.username}'),
                    ElevatedButton(
                      onPressed: onLogout,
                      child: const Text('Keluar'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ACTIVE:uid_a:user_a'), findsOneWidget);

      // Perpindahan akun langsung ke User B
      auth.emitExternalSwitch(userB);
      await tester.pumpAndSettle();
      expect(find.text('ACTIVE:uid_b:user_b'), findsOneWidget);

      // Logout membersihkan sesi & kembali ke AuthPage
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('ACTIVE:uid_b:user_b'), findsNothing);
    });
  });

  group('BATCH 2.7 — Cloud Data Synchronization & Multi-Device', () {
    const userA = AuthAccount(
      userId: 'uid_a',
      email: 'a@example.com',
      fullName: 'User A',
      username: 'user_a',
    );
    const userB = AuthAccount(
      userId: 'uid_b',
      email: 'b@example.com',
      fullName: 'User B',
      username: 'user_b',
    );

    test('Sinkronisasi lokal->cloud, cloud->lokal, idempoten tanpa duplikasi, & isolasi antar akun', () async {
      final db = _InMemoryCloudDb();

      // Perangkat 1 (User A)
      SharedPreferences.setMockInitialValues({
        'solagrow_records': jsonEncode([
          {
            'id': 'grow_1',
            'name': 'Cabai Merah 1',
            'cropId': 'cabaiMerahBesar',
            'plantingDate': '2026-12-01T00:00:00.000Z',
            'height': 12.5,
            'note': 'Sehat',
            'history': [],
          }
        ]),
      });
      final syncDev1 = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );

      final report1 = await syncDev1.syncOnLogin(userA);
      expect(report1.success, isTrue);
      expect(db.rawRowsForUser('solagrow_plants', 'uid_a').length, 1);

      // Sinkronisasi berulang tidak menduplikasi
      await syncDev1.syncNow(userA);
      await syncDev1.syncNow(userA);
      expect(db.rawRowsForUser('solagrow_plants', 'uid_a').length, 1);

      // Perangkat 2 (User A login pada perangkat baru dengan storage kosong)
      SharedPreferences.setMockInitialValues({});
      final syncDev2 = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      final report2 = await syncDev2.syncOnLogin(userA);
      expect(report2.success, isTrue);

      final prefs2 = await SharedPreferences.getInstance();
      final list2 = jsonDecode(prefs2.getString('solagrow_records')!) as List;
      expect(list2.length, 1);
      expect(list2.first['id'], 'grow_1');
      expect(list2.first['height'], 12.5);

      // User B login -> terisolasi total dari data User A
      SharedPreferences.setMockInitialValues({});
      final syncUserB = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await syncUserB.syncOnLogin(userB);
      final prefsB = await SharedPreferences.getInstance();
      expect(prefsB.getString('solagrow_records'), isNull);
      expect(db.rawRowsForUser('solagrow_plants', 'uid_b'), isEmpty);
    });

    test('Sinkronisasi antarperangkat: update di Device B terlihat di Device A, delete tidak bangkit lagi', () async {
      final db = _InMemoryCloudDb();
      final prefsMapA = <String, Object>{};
      final prefsMapB = <String, Object>{};

      Future<SharedPreferences> prefsProviderA() async {
        SharedPreferences.setMockInitialValues(prefsMapA);
        return SharedPreferences.getInstance();
      }

      // 1. Device A membuat record grow_1
      prefsMapA['solagrow_records'] = jsonEncode([
        {
          'id': 'grow_1',
          'name': 'Tomat A',
          'cropId': 'tomatDeterminate',
          'plantingDate': '2026-12-01T00:00:00.000Z',
          'height': 10.0,
          'note': 'Awal',
          'history': [],
        }
      ]);
      SharedPreferences.setMockInitialValues(prefsMapA);
      final syncA = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await syncA.syncOnLogin(userA);
      // Simpan snapshot prefs A
      final spA = await SharedPreferences.getInstance();
      for (final k in spA.getKeys()) {
        prefsMapA[k] = spA.get(k)!;
      }

      // 2. Device B login dan memuat grow_1
      SharedPreferences.setMockInitialValues(prefsMapB);
      final syncB = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await syncB.syncOnLogin(userA);
      final spB = await SharedPreferences.getInstance();
      expect((jsonDecode(spB.getString('solagrow_records')!) as List).length, 1);

      // 3. Device B memperbarui grow_1 (height: 28.0) -> push ke cloud
      await spB.setString(
        'solagrow_records',
        jsonEncode([
          {
            'id': 'grow_1',
            'name': 'Tomat A',
            'cropId': 'tomatDeterminate',
            'plantingDate': '2026-12-01T00:00:00.000Z',
            'height': 28.0,
            'note': 'Tumbuh subur',
            'history': [],
          }
        ]),
      );
      await syncB.notifyLocalChange(localKey: 'solagrow_records', pushImmediately: false);
      await syncB.syncNow(userA);
      for (final k in spB.getKeys()) {
        prefsMapB[k] = spB.get(k)!;
      }

      // 4. Device A membuat record baru grow_2 sambil tetap memiliki grow_1 versi lama (height: 10.0),
      //    lalu syncNow -> conflict resolution harus mempertahankan edit baru Device B (28.0) untuk grow_1!
      await prefsProviderA();
      final spA2 = await SharedPreferences.getInstance();
      final listA = List<Map<String, dynamic>>.from(
        jsonDecode(spA2.getString('solagrow_records')!) as List,
      );
      listA.add({
        'id': 'grow_2',
        'name': 'Terong B',
        'cropId': 'terongUngu',
        'plantingDate': '2026-12-02T00:00:00.000Z',
        'height': 15.0,
        'note': 'Baru',
        'history': [],
      });
      await spA2.setString('solagrow_records', jsonEncode(listA));
      await syncA.notifyLocalChange(localKey: 'solagrow_records', pushImmediately: false);
      await syncA.syncNow(userA);

      final afterMergeA = List<Map<String, dynamic>>.from(
        jsonDecode(spA2.getString('solagrow_records')!) as List,
      );
      expect(afterMergeA.length, 2);
      final grow1OnA = afterMergeA.firstWhere((e) => e['id'] == 'grow_1');
      expect(grow1OnA['height'], 28.0);
      for (final k in spA2.getKeys()) {
        prefsMapA[k] = spA2.get(k)!;
      }

      // 5. Device B menghapus grow_1 -> sync ke cloud
      SharedPreferences.setMockInitialValues(prefsMapB);
      final spB2 = await SharedPreferences.getInstance();
      await spB2.setString('solagrow_records', jsonEncode([]));
      await syncB.notifyLocalChange(
        localKey: 'solagrow_records',
        deletedClientIds: const ['grow_1'],
        pushImmediately: false,
      );
      await syncB.syncNow(userA);
      expect(
        db.rawRowsForUser('solagrow_plants', 'uid_a').where((r) => r['client_id'] == 'grow_1'),
        isEmpty,
      );

      // 6. Device A sync kembali -> grow_1 tidak dibangkitkan ulang (anti-resurrection)
      SharedPreferences.setMockInitialValues(prefsMapA);
      final spA3 = await SharedPreferences.getInstance();
      await syncA.notifyLocalChange(localKey: 'solagrow_records', pushImmediately: false);
      await syncA.syncNow(userA);
      expect(
        db.rawRowsForUser('solagrow_plants', 'uid_a').where((r) => r['client_id'] == 'grow_1'),
        isEmpty,
      );
      final finalListA = jsonDecode(spA3.getString('solagrow_records')!) as List;
      expect(finalListA.any((e) => e['id'] == 'grow_1'), isFalse);
      expect(finalListA.any((e) => e['id'] == 'grow_2'), isTrue);
    });

    test('Pemulihan koneksi terputus & proteksi tidak menghapus cloud saat lokal kosong', () async {
      final db = _InMemoryCloudDb();
      SharedPreferences.setMockInitialValues({
        'solaharvest_records': jsonEncode([
          {
            'id': 'harv_1',
            'plantName': 'Cabai Rawit',
            'cropId': 'cabaiRawit',
            'harvestDate': '2026-12-03T00:00:00.000Z',
            'weight': 4.5,
          }
        ]),
      });
      final sync = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await sync.syncOnLogin(userA);
      expect(db.rawRowsForUser('solaharvest_records', 'uid_a').length, 1);

      // Simulasikan koneksi terputus saat ada perubahan lokal baru
      db.simulateOffline = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'solaharvest_records',
        jsonEncode([
          {
            'id': 'harv_1',
            'plantName': 'Cabai Rawit',
            'cropId': 'cabaiRawit',
            'harvestDate': '2026-12-03T00:00:00.000Z',
            'weight': 4.5,
          },
          {
            'id': 'harv_2',
            'plantName': 'Tomat',
            'cropId': 'tomatDeterminate',
            'harvestDate': '2026-12-04T00:00:00.000Z',
            'weight': 3.2,
          },
        ]),
      );
      await sync.notifyLocalChange(localKey: 'solaharvest_records', pushImmediately: false);
      final failedReport = await sync.syncNow(userA);
      expect(failedReport.success, isFalse);
      expect(await sync.hasPendingLocalChanges('uid_a'), isTrue);

      // Koneksi pulih -> syncNow berhasil mengunggah harv_2
      db.simulateOffline = false;
      final recovered = await sync.syncNow(userA);
      expect(recovered.success, isTrue);
      expect(await sync.hasPendingLocalChanges('uid_a'), isFalse);
      expect(db.rawRowsForUser('solaharvest_records', 'uid_a').length, 2);

      // Cache lokal kosong pada perangkat baru TIDAK pernah menghapus data cloud
      SharedPreferences.setMockInitialValues({});
      final syncFresh = CloudSyncService(
        gateway: db,
        photoGateway: _NoopPhotoGateway(),
        persistentPhotoStore: InMemoryPersistentPhotoStore(),
      );
      await syncFresh.syncOnLogin(userA);
      expect(db.rawRowsForUser('solaharvest_records', 'uid_a').length, 2);
    });
  });
}
