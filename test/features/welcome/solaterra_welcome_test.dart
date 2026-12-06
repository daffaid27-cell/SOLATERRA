import 'dart:async';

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
import 'package:solaterra/features/splash/pages/solaterra_splash_page.dart';
import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';
import 'package:solaterra/features/splash/widgets/solaterra_logo_mark.dart';
import 'package:solaterra/features/welcome/pages/solaterra_welcome_page.dart';
import 'package:solaterra/features/welcome/widgets/solaterra_welcome_illustration.dart';
import 'package:solaterra/main.dart';

class _StubCloudDatabase implements CloudDatabaseGateway {
  @override
  bool get isAvailable => false;

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {}

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = false,
  }) async =>
      const [];

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async =>
      null;

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {}
}

class _StubAuthGateway implements AuthGateway {
  AuthAccount? _account;
  final _controller = StreamController<AuthAccount?>.broadcast();

  _StubAuthGateway({AuthAccount? initialAccount}) : _account = initialAccount;

  @override
  bool get isConfigured => true;

  @override
  AuthAccount? get currentAccount => _account;

  @override
  Future<AuthAccount?> resolveCurrentAccount() async => _account;

  @override
  Stream<AuthAccount?> get authStateChanges => _controller.stream;

  @override
  Future<bool> isUsernameAvailable(String username) async => true;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    return _account!;
  }

  @override
  Future<void> signOut() async {
    _account = null;
    _controller.add(null);
  }

  @override
  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    return const AuthSignUpOutcome(
      requiresEmailVerification: false,
      message: 'ok',
    );
  }

  void dispose() => _controller.close();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SolaterraWelcomePage UI, Responsivitas & Navigasi', () {
    testWidgets('Menampilkan logo, ilustrasi farming modern, judul, deskripsi Solanaceae, font Montserrat, dan tombol Masuk & Daftar Akun', (
      tester,
    ) async {
      var loginTapped = 0;
      var registerTapped = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: SolaterraWelcomePage(
            onLoginPressed: () => loginTapped++,
            onRegisterPressed: () => registerTapped++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1000));

      expect(find.byType(SolaterraLogoMark), findsOneWidget);
      expect(find.byType(SolaterraWelcomeIllustration), findsOneWidget);

      final titleWidget = tester.widget<Text>(
        find.byKey(const Key('welcome_title')),
      );
      expect(titleWidget.data, 'Selamat Datang di SOLATERRA');
      expect(titleWidget.style?.fontFamily, SolaterraBrandPalette.fontFamily);

      expect(find.textContaining('Solanaceae'), findsWidgets);

      final loginBtn = find.byKey(const Key('welcome_login_button'));
      final registerBtn = find.byKey(const Key('welcome_register_button'));
      expect(loginBtn, findsOneWidget);
      expect(registerBtn, findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Daftar Akun'), findsOneWidget);

      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pump();
      expect(loginTapped, 1);

      await tester.ensureVisible(registerBtn);
      await tester.tap(registerBtn);
      await tester.pump();
      expect(registerTapped, 1);
    });

    testWidgets('Responsif tanpa overflow di smartphone (360x640), tablet (768x1024), dan desktop (1280x800)', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final viewport in const [
        Size(360, 640),
        Size(768, 1024),
        Size(1280, 800),
      ]) {
        await tester.binding.setSurfaceSize(viewport);
        await tester.pumpWidget(
          MaterialApp(
            home: SolaterraWelcomePage(
              onLoginPressed: () {},
              onRegisterPressed: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 950));

        expect(find.byKey(const Key('solaterra_welcome_scaffold')), findsOneWidget);
        expect(find.byKey(const Key('welcome_title')), findsOneWidget);
        expect(find.byKey(const Key('welcome_login_button')), findsOneWidget);
        expect(find.byKey(const Key('welcome_register_button')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Alur Splash -> Welcome -> Login & Register serta tombol kembali ke Welcome', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = _StubAuthGateway();
      addTearDown(auth.dispose);
      final syncService = CloudSyncService(gateway: _StubCloudDatabase());

      await tester.pumpWidget(
        SolaterraApp(
          authGateway: auth,
          cloudSyncService: syncService,
          splashDuration: const Duration(milliseconds: 400),
        ),
      );

      // 1. Mulai di Splash Screen
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SolaterraSplashPage), findsOneWidget);

      // 2. Transisi halus ke Welcome Screen
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(SolaterraWelcomePage), findsOneWidget);

      // 3. Pilih Daftar Akun -> AuthPage langsung di mode Daftar Akun
      await tester.ensureVisible(find.byKey(const Key('welcome_register_button')));
      await tester.tap(find.byKey(const Key('welcome_register_button')));
      await tester.pumpAndSettle();

      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.text('Buat Akun SOLATERRA'), findsOneWidget);
      expect(find.byKey(const Key('auth_fullname_field')), findsOneWidget);

      // 4. Kembali ke Welcome Screen lalu pilih Masuk -> mode Login
      await tester.tap(find.byKey(const Key('auth_back_to_welcome_button')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SolaterraWelcomePage), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('welcome_login_button')));
      await tester.tap(find.byKey(const Key('welcome_login_button')));
      await tester.pumpAndSettle();

      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    });

    testWidgets('Jika pengguna sudah memiliki sesi valid, tidak kembali ke Welcome atau Login', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = _StubAuthGateway(
        initialAccount: const AuthAccount(
          userId: 'uid_valid_1',
          email: 'petani@solaterra.id',
          fullName: 'Petani Aktif',
          username: 'petani aktif',
        ),
      );
      addTearDown(auth.dispose);
      final syncService = CloudSyncService(gateway: _StubCloudDatabase());

      await tester.pumpWidget(
        SolaterraApp(
          authGateway: auth,
          cloudSyncService: syncService,
          splashDuration: const Duration(milliseconds: 400),
        ),
      );

      // Splash tampil singkat lalu langsung masuk MainNavigation (melewati Welcome & AuthPage)
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SolaterraSplashPage), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(SolaterraWelcomePage), findsNothing);
      expect(find.byType(AuthPage), findsNothing);
      expect(find.byType(AuthGate), findsOneWidget);
      expect(find.byType(MainNavigation), findsOneWidget);
    });
  });
}
