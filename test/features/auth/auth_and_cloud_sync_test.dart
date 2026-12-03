import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_gate.dart';
import 'package:solaterra/features/auth/pages/auth_page.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/main.dart';

/// Backend cloud in-memory yang menegakkan isolasi `user_id` (simulasi RLS PostgreSQL)
/// dan upsert idempoten pada `(user_id, client_id)` untuk pengujian lintas perangkat.
class _InMemoryRlsCloudDatabase implements CloudDatabaseGateway {
  final Map<String, List<Map<String, dynamic>>> _tables = {};

  @override
  bool get isAvailable => true;

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    final list = _tables.putIfAbsent(table, () => []);
    final conflictCols = onConflict.split(',').map((s) => s.trim()).toList();
    for (final rawRow in rows) {
      final row = Map<String, dynamic>.from(rawRow)..['user_id'] = userId;
      final existingIdx = list.indexWhere((existing) {
        if (existing['user_id'] != userId) return false;
        for (final col in conflictCols) {
          if (existing[col] != row[col]) return false;
        }
        return true;
      });
      if (existingIdx >= 0) {
        list[existingIdx] = row;
      } else {
        list.add(row);
      }
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = false,
  }) async {
    // Penegakan RLS: hanya kembalikan baris milik `userId`.
    final list = _tables[table] ?? const [];
    return list
        .where((r) => r['user_id'] == userId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    final rows = await fetchRows(userId: userId, table: table);
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
  }) async {
    _tables[table]?.removeWhere(
      (r) => r['user_id'] == userId && r['client_id'] == clientId,
    );
  }

  int countForUser(String table, String userId) =>
      (_tables[table] ?? const []).where((r) => r['user_id'] == userId).length;
}

/// AuthGateway in-memory dengan daftar akun terdaftar, username unik, dan sesi persisten.
class _InMemoryAuthGateway implements AuthGateway {
  final Map<String, ({AuthAccount account, String password})> _usersByEmail = {};
  final Set<String> _usernames = {};
  final StreamController<AuthAccount?> _controller =
      StreamController<AuthAccount?>.broadcast();

  AuthAccount? _current;
  int _nextId = 1;

  @override
  bool get isConfigured => true;

  @override
  AuthAccount? get currentAccount => _current;

  @override
  Stream<AuthAccount?> get authStateChanges => _controller.stream;

  @override
  Future<bool> isUsernameAvailable(String username) async =>
      !_usernames.contains(username.trim().toLowerCase());

  @override
  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final cleanUser = username.trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();
    if (_usernames.contains(cleanUser)) {
      throw const SolaterraAuthException(
        'Username sudah digunakan. Pilih username unik lainnya.',
      );
    }
    if (_usersByEmail.containsKey(cleanEmail)) {
      throw const SolaterraAuthException('Email sudah terdaftar.');
    }

    final account = AuthAccount(
      userId: 'uid_${_nextId++}',
      email: cleanEmail,
      fullName: fullName.trim(),
      username: cleanUser,
    );
    _usernames.add(cleanUser);
    _usersByEmail[cleanEmail] = (account: account, password: password);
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
    final entry = _usersByEmail[email.trim().toLowerCase()];
    if (entry == null || entry.password != password) {
      throw const SolaterraAuthException('Email atau password salah.');
    }
    _current = entry.account;
    _controller.add(entry.account);
    return entry.account;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (!_usersByEmail.containsKey(email.trim().toLowerCase())) {
      throw const SolaterraAuthException('Email tidak ditemukan.');
    }
  }

  void dispose() => _controller.close();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('0. SolaterraApp tanpa konfigurasi Supabase tetap menampilkan AuthPage (tidak bypass ke Beranda)', () {
    testWidgets('SolaterraApp selalu membuka AuthGate -> AuthPage saat belum login / Supabase belum dikonfigurasi', (
      tester,
    ) async {
      await tester.pumpWidget(const SolaterraApp());
      await tester.pumpAndSettle();

      expect(find.byType(AuthGate), findsOneWidget);
      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.byKey(const Key('auth_unconfigured_banner')), findsOneWidget);
      expect(find.byType(MainNavigation), findsNothing);
    });
  });

  group('1-2, 8-9. AuthGate & AuthPage: Daftar, Logout, Login Ulang, Sesi Persisten', () {
    testWidgets('Daftar akun baru -> masuk Beranda -> logout -> login ulang -> sesi persisten saat reopen', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = _InMemoryAuthGateway();
      addTearDown(auth.dispose);
      final cloudDb = _InMemoryRlsCloudDatabase();
      final syncService = CloudSyncService(gateway: cloudDb);

      Future<void> Function()? capturedLogout;

      Widget buildApp() => MaterialApp(
        home: AuthGate(
          authGateway: auth,
          cloudSyncService: syncService,
          authenticatedBuilder: (context, account, onLogout) {
            capturedLogout = onLogout;
            return Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('BERANDA: ${account.displayName} (${account.handleLabel})'),
                  ElevatedButton(
                    key: const Key('test_logout_btn'),
                    onPressed: onLogout,
                    child: const Text('Keluar'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // 1. Belum login -> tampil halaman AuthPage
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);

      // Pindah ke tab Daftar Akun & daftar
      await tester.tap(find.byKey(const Key('auth_tab_register')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('auth_fullname_field')),
        'Budi Petani',
      );
      await tester.enterText(
        find.byKey(const Key('auth_username_field')),
        'budi_tani',
      );
      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'budi@solaterra.id',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'rahasia123',
      );
      await tester.enterText(
        find.byKey(const Key('auth_confirm_password_field')),
        'rahasia123',
      );
      await tester.dragUntilVisible(
        find.byKey(const Key('auth_submit_button')),
        find.byType(SingleChildScrollView),
        const Offset(0, -150),
      );
      await tester.tap(find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      // Berhasil daftar -> langsung masuk Beranda
      expect(find.text('BERANDA: Budi Petani (@budi_tani)'), findsOneWidget);

      // 8. Simulasi tutup & buka ulang browser/aplikasi -> sesi tetap aktif, langsung ke Beranda
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(find.text('BERANDA: Budi Petani (@budi_tani)'), findsOneWidget);

      // 2 & 9. Logout -> kembali ke AuthPage
      expect(capturedLogout, isNotNull);
      await tester.tap(find.byKey(const Key('test_logout_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);

      // Login kembali dengan email & password yang sama
      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'budi@solaterra.id',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'rahasia123',
      );
      await tester.tap(find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('BERANDA: Budi Petani (@budi_tani)'), findsOneWidget);
    });
  });

  group('3-7, 9. Sinkronisasi Lintas Perangkat, Isolasi Akun (RLS), & Migrasi Anti-Duplikasi', () {
    test('Data HP 1 muncul di HP 2, perubahan HP 2 tersinkron ke HP 1, akun lain terisolasi, logout aman, migrasi idempoten', () async {
      final cloudDb = _InMemoryRlsCloudDatabase();

      const accountA = AuthAccount(
        userId: 'user_a',
        email: 'usera@solaterra.id',
        fullName: 'Petani A',
        username: 'petani_a',
      );
      const accountB = AuthAccount(
        userId: 'user_b',
        email: 'userb@solaterra.id',
        fullName: 'Petani B',
        username: 'petani_b',
      );

      // 5 (Migrasi): HP 1 memiliki data lokal lama sebelum login
      SharedPreferences.setMockInitialValues({
        'solagrow_records': jsonEncode([
          {
            'name': 'Cabai Merah Blok A',
            'cropId': 'cabaiMerahBesar',
            'plantingDate': '2026-11-20T00:00:00.000',
            'height': 12.0,
            'note': 'Data awal HP 1',
            'history': [],
          },
        ]),
        'solaseed_records_v1': jsonEncode([
          {
            'id': 'seed_hp1_001',
            'plantType': 'Cabai Merah Besar',
            'sampleType': 'benih_kering',
            'imagePath': '',
            'createdAt': '2026-12-01T08:00:00.000',
            'analysisStatus': 'Selesai',
          },
        ]),
      });

      final syncDevice1 = CloudSyncService(gateway: cloudDb);

      // 3. Login User A di HP 1 -> migrasi lokal lama ke cloud
      final report1 = await syncDevice1.syncOnLogin(accountA);
      expect(report1.success, isTrue);
      expect(report1.migratedLocalData, isTrue);
      expect(cloudDb.countForUser('solagrow_plants', 'user_a'), 1);
      expect(cloudDb.countForUser('solaseed_records', 'user_a'), 1);

      // Uji migrasi idempoten: menjalankan sync/push ulang TIDAK boleh menduplikasi data
      await syncDevice1.pushLocalChanges(accountA);
      await syncDevice1.syncOnLogin(accountA);
      expect(cloudDb.countForUser('solagrow_plants', 'user_a'), 1);
      expect(cloudDb.countForUser('solaseed_records', 'user_a'), 1);

      // 4 & 5. Simulasi HP 2 (storage lokal benar-benar kosong!) login dengan akun yang sama (User A)
      SharedPreferences.setMockInitialValues({});
      final syncDevice2 = CloudSyncService(gateway: cloudDb);
      final report2 = await syncDevice2.syncOnLogin(accountA);
      expect(report2.success, isTrue);

      final prefsDevice2 = await SharedPreferences.getInstance();
      final growDevice2 =
          jsonDecode(prefsDevice2.getString('solagrow_records')!) as List;
      final seedDevice2 =
          jsonDecode(prefsDevice2.getString('solaseed_records_v1')!) as List;
      expect(growDevice2.length, 1);
      expect(growDevice2.first['name'], 'Cabai Merah Blok A');
      expect(seedDevice2.length, 1);
      expect(seedDevice2.first['id'], 'seed_hp1_001');

      // 6. Perubahan data di HP 2 (tinggi naik dari 12 -> 20 cm) disinkronkan ke cloud lalu muncul di HP 1
      growDevice2.first['height'] = 20.0;
      await prefsDevice2.setString('solagrow_records', jsonEncode(growDevice2));
      await syncDevice2.pushLocalChanges(accountA);

      final pullDevice1 = await syncDevice1.syncNow(accountA);
      expect(pullDevice1.success, isTrue);
      final updatedGrow =
          jsonDecode((await SharedPreferences.getInstance()).getString('solagrow_records')!)
              as List;
      expect(updatedGrow.first['height'], 20.0);

      // 9. Logout menghapus cache lokal TANPA menghapus data cloud
      await syncDevice2.clearLocalSessionCacheOnLogout();
      expect(
        (await SharedPreferences.getInstance()).getString('solagrow_records'),
        isNull,
      );
      expect(cloudDb.countForUser('solagrow_plants', 'user_a'), 1);

      // 7. Akun berbeda (User B) login di perangkat yang sama -> TIDAK boleh melihat data User A!
      final reportB = await syncDevice2.syncOnLogin(accountB);
      expect(reportB.success, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getString('solagrow_records'),
        isNull,
      );
      expect(cloudDb.countForUser('solagrow_plants', 'user_b'), 0);
      expect(cloudDb.countForUser('solagrow_plants', 'user_a'), 1);
    });
  });
}
