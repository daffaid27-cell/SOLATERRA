// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/pages/auth_gate.dart';
import 'package:solaterra/features/auth/pages/auth_page.dart';
import 'package:solaterra/features/splash/pages/solaterra_splash_page.dart';
import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';
import 'package:solaterra/features/splash/widgets/solaterra_logo_mark.dart';
import 'package:solaterra/features/splash/widgets/solaterra_splash_decorations.dart';
import 'package:solaterra/features/splash/widgets/solaterra_splash_loader.dart';
import 'package:solaterra/features/welcome/pages/solaterra_welcome_page.dart';
import 'package:solaterra/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SolaterraSplashPage & SolaterraSplashGate', () {
    testWidgets('Menampilkan logo, dekorasi floating, loader colorful, font Montserrat, dan selesai sesuai durasi', (
      tester,
    ) async {
      var completedCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: SolaterraSplashPage(
            displayDuration: const Duration(milliseconds: 1600),
            onCompleted: () => completedCalls++,
          ),
        ),
      );

      expect(find.byType(SolaterraLogoMark), findsOneWidget);
      expect(find.byType(SolaterraFloatingDecorations), findsOneWidget);
      expect(find.byType(SolaterraSplashLoader), findsOneWidget);

      final titleWidget = tester.widget<Text>(
        find.byKey(const Key('splash_brand_title')),
      );
      expect(titleWidget.data, 'SOLATERRA');
      expect(titleWidget.style?.fontFamily, SolaterraBrandPalette.fontFamily);
      expect(titleWidget.style?.fontFamily, 'Montserrat');

      // Pada frame awal (t = 0), logo mulai fade & scale dari nilai awal
      final logoFadeStart = tester.widget<FadeTransition>(
        find.ancestor(
          of: find.byKey(const Key('solaterra_splash_logo')),
          matching: find.byType(FadeTransition),
        ).first,
      );
      expect(logoFadeStart.opacity.value, lessThan(0.5));
      expect(completedCalls, 0);

      // Setelah animasi masuk (~1.1s), logo sudah tampil penuh dan elemen masih berjalan
      await tester.pump(const Duration(milliseconds: 1200));
      expect(logoFadeStart.opacity.value, closeTo(1.0, 0.01));
      expect(completedCalls, 0);

      // Setelah melewati displayDuration (1.6s total), callback onCompleted dipanggil tepat satu kali
      await tester.pump(const Duration(milliseconds: 500));
      expect(completedCalls, 1);
    });

    testWidgets('Layout Splash Screen responsif tanpa overflow pada 360x640 dan 1280x800', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final size in const [Size(360, 640), Size(1280, 800)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: SolaterraSplashPage(
              displayDuration: const Duration(milliseconds: 1500),
              onCompleted: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.byKey(const Key('solaterra_splash_scaffold')), findsOneWidget);
        expect(find.byKey(const Key('splash_brand_title')), findsOneWidget);
        expect(find.byKey(const Key('solaterra_splash_loader')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('SolaterraApp memulai dari Splash Screen lalu bertransisi halus ke Welcome Screen -> AuthPage', (
      tester,
    ) async {
      await tester.pumpWidget(const SolaterraApp());
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SolaterraSplashPage), findsOneWidget);
      expect(find.byType(AuthGate), findsNothing);

      // Selesaikan durasi splash (2200ms) + transisi AnimatedSwitcher (480ms)
      await tester.pump(const Duration(milliseconds: 2400));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(SolaterraSplashPage), findsNothing);
      expect(find.byType(AuthGate), findsOneWidget);
      expect(find.byType(SolaterraWelcomePage), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('welcome_login_button')));
      await tester.tap(find.byKey(const Key('welcome_login_button')));
      await tester.pumpAndSettle();

      expect(find.byType(AuthPage), findsOneWidget);
    });
  });
}
