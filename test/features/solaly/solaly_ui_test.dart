import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_service.dart';
import 'package:solaterra/features/solaly/services/solaly_controller.dart';
import 'package:solaterra/features/solaly/services/solaly_storage_service.dart';
import 'package:solaterra/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    '1, 2, 3, 4, 5, 7. Halaman SOLALY terbuka, empty state & quick prompt tampil, loading & jawaban Gemini ditampilkan',
    (tester) async {
      final completer = Completer<http.Response>();
      final controller = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: MockClient((_) => completer.future),
        ),
        clock: () => DateTime(2026, 12, 2, 14, 15),
      );

      await tester.pumpWidget(
        MaterialApp(home: SolalyPage(controller: controller)),
      );
      await tester.pumpAndSettle();

      // 1 & 2. Header & empty state
      expect(find.text('SOLALY'), findsOneWidget);
      expect(find.text('Halo! Saya SOLALY'), findsOneWidget);
      expect(
        find.text('Bagaimana panduan perawatan Cabai?'),
        findsOneWidget,
      );

      // Tombol kirim tidak aktif saat input kosong
      final sendBtnBefore = tester.widget<IconButton>(
        find.byKey(const Key('solaly_send_button')),
      );
      expect(sendBtnBefore.onPressed, isNull);

      // 3 & 7. Pilih quick prompt -> tampil pesan user & loading state
      await tester.tap(find.text('Bagaimana panduan perawatan Cabai?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.text('Bagaimana panduan perawatan Cabai?'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('solaly_loading_indicator')),
        findsOneWidget,
      );
      expect(find.text('SOLALY sedang menyiapkan jawaban...'), findsOneWidget);

      // 5. Jawaban Gemini diterima & label sumber Gemini tampil
      completer.complete(
        http.Response(
          jsonEncode({
            'reply': 'Siram cabai secara teratur dan pastikan drainase baik.',
            'model': 'gemini-3.8-flash',
            'usedFallback': false,
            'hasModuleContext': false,
            'processedHistoryCount': 0,
            'historyTruncated': false,
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('solaly_loading_indicator')),
        findsNothing,
      );
      expect(
        find.text('Siram cabai secara teratur dan pastikan drainase baik.'),
        findsOneWidget,
      );
      expect(find.text('Gemini'), findsOneWidget);
      expect(find.text('14:15'), findsAtLeastNWidgets(1));

      // 4. Kirim pesan manual lewat input field
      final completer2 = Completer<http.Response>();
      final controller2 = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: MockClient((_) => completer2.future),
        ),
        clock: () => DateTime(2026, 12, 2, 14, 20),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: SolalyPage(
            key: const ValueKey('solaly_page_2'),
            controller: controller2,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('solaly_input_field')),
        'Kapan waktu pemupukan tomat?',
      );
      await tester.pump();

      final sendBtnAfter = tester.widget<IconButton>(
        find.byKey(const Key('solaly_send_button')),
      );
      expect(sendBtnAfter.onPressed, isNotNull);
      await tester.tap(find.byKey(const Key('solaly_send_button')));
      await tester.pump();

      completer2.complete(
        http.Response(
          jsonEncode({'reply': 'Pemupukan susulan dilakukan bertahap.'}),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kapan waktu pemupukan tomat?'), findsOneWidget);
      expect(
        find.text('Pemupukan susulan dilakukan bertahap.'),
        findsOneWidget,
      );

      controller.dispose();
      controller2.dispose();
    },
  );

  testWidgets(
    '6 & 8. Fallback Asisten Lokal, banner error, dan tombol retry berfungsi',
    (tester) async {
      var shouldFail = true;
      final controller = SolalyController(
        aiService: SolalyAiService(
          endpointUrl: 'https://worker.test/solaly-chat',
          client: MockClient((_) async {
            if (shouldFail) {
              throw const SocketException('Offline');
            }
            return http.Response(
              jsonEncode({'reply': 'Jawaban Gemini setelah retry berhasil.'}),
              200,
            );
          }),
        ),
        clock: () => DateTime(2026, 12, 2, 15, 0),
      );

      await tester.pumpWidget(
        MaterialApp(home: SolalyPage(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('solaly_input_field')),
        'Jelaskan hasil SOLASOIL saya',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('solaly_send_button')));
      await tester.pumpAndSettle();

      expect(find.text('Asisten Lokal'), findsOneWidget);
      expect(find.byKey(const Key('solaly_error_banner')), findsOneWidget);
      expect(find.byKey(const Key('solaly_retry_button')), findsOneWidget);

      // Retry setelah koneksi pulih -> Gemini berhasil
      shouldFail = false;
      await tester.tap(find.byKey(const Key('solaly_retry_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Jawaban Gemini setelah retry berhasil.'),
        findsOneWidget,
      );
      expect(find.text('Gemini'), findsOneWidget);
      expect(find.byKey(const Key('solaly_error_banner')), findsNothing);

      controller.dispose();
    },
  );

  testWidgets(
    '9 & 10. Riwayat percakapan dimuat dan hapus riwayat memerlukan konfirmasi',
    (tester) async {
      const storage = SolalyStorageService();
      await storage.saveMessages([
        SolalyMessage(
          id: 'u1',
          role: SolalyMessageRole.user,
          text: 'Pertanyaan lama saya',
          timestamp: DateTime(2026, 12, 1, 9, 0),
          source: SolalyAnswerSource.userInput,
        ),
        SolalyMessage(
          id: 'a1',
          role: SolalyMessageRole.assistant,
          text: 'Jawaban tersimpan sebelumnya',
          timestamp: DateTime(2026, 12, 1, 9, 1),
          source: SolalyAnswerSource.gemini,
        ),
      ]);

      final controller = SolalyController(
        aiService: SolalyAiService(endpointUrl: ''),
      );
      await tester.pumpWidget(
        MaterialApp(home: SolalyPage(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pertanyaan lama saya'), findsOneWidget);
      expect(find.text('Jawaban tersimpan sebelumnya'), findsOneWidget);

      // Tekan hapus -> batal -> riwayat tetap ada
      await tester.tap(find.byKey(const Key('solaly_clear_history_button')));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Riwayat Percakapan?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('solaly_clear_cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Pertanyaan lama saya'), findsOneWidget);

      // Tekan hapus -> konfirmasi -> kembali ke empty state
      await tester.tap(find.byKey(const Key('solaly_clear_history_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solaly_clear_confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Pertanyaan lama saya'), findsNothing);
      expect(find.text('Halo! Saya SOLALY'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets(
    '11 & 12. Keyboard tidak menutupi input dan layout 360x640 tidak overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = SolalyController(
        aiService: SolalyAiService(endpointUrl: ''),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: SolalyPage(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final inputRect = tester.getRect(
        find.byKey(const Key('solaly_input_field')),
      );
      // Area terlihat berada di atas keyboard (640 - 240 = 400)
      expect(inputRect.bottom, lessThanOrEqualTo(400));

      controller.dispose();
    },
  );

  testWidgets(
    '13. Navigasi dari FAB SOLALY Beranda ke SolalyPage dan kembali ke Beranda berfungsi',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_solaly_fab')), findsOneWidget);
      expect(find.text('SOLALY'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('home_solaly_fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_solaly_fab')));
      await tester.pumpAndSettle();

      expect(find.byType(SolalyPage), findsOneWidget);
      expect(find.text('Halo! Saya SOLALY'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SolalyPage), findsNothing);
      expect(find.byKey(const Key('home_solaly_fab')), findsOneWidget);
    },
  );
}
