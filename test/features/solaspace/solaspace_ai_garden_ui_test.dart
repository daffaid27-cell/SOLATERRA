import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_plan_form_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

Future<void> _settleWithRealIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollToAndTap(
  WidgetTester tester,
  Finder finder, {
  double delta = 240,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settleWithRealIo(tester);
}

Map<String, dynamic> _mockAiResponseJson() {
  return {
    'isPhotoSufficient': true,
    'photoQualityNotes': <String>[],
    'locationSummary': 'Balkon semi-terbuka dengan lantai keramik dan cahaya parsial.',
    'locationPotentials': ['Sirkulasi udara alami baik'],
    'locationConstraints': ['Lebar balkon terbatas'],
    'recommendedSystem': {
      'name': 'Rak Pot Bertingkat dengan Tatakan Drainase',
      'category': 'rak_pot',
      'suitabilityReason': 'Hemat ruang lantai dan tidak memerlukan pompa listrik.',
      'difficultyLevel': 'pemula',
      'spaceUsageNote': 'Pasang merapat ke satu sisi dinding.',
    },
    'alternativeSystems': [
      {
        'name': 'Wick System',
        'reason': 'Frekuensi siram lebih jarang.',
        'tradeOff': 'Perlu wadah bervolume cukup untuk akar Cabai Rawit.',
      },
    ],
    'suitablePlants': [
      {
        'name': 'Cabai Rawit',
        'reason': 'Cocok di planter bag 15L.',
        'careNote': 'Letakkan di sisi paling terang.',
      },
    ],
    'rackAndContainerNeeds': {
      'summary': 'Rak galvanis 2 tingkat dan planter bag 15L.',
      'items': ['Rak besi tahan karat', 'Planter bag 15L'],
    },
    'growLightNeeds': {
      'isRequired': false,
      'summary': 'Opsional bila sinar matahari langsung cukup.',
      'specifications': ['LED full-spectrum tahan percikan bila ditambah'],
      'placementNote': 'Gantung 30 cm di atas tajuk.',
    },
    'electricalNeeds': {
      'isElectricityRequired': false,
      'summary': 'Tidak wajib listrik untuk rak pot manual.',
      'requirements': ['Tidak butuh stopkontak permanen'],
      'safetyNotes': ['Gunakan proteksi RCD/ELCB bila memakai listrik.'],
    },
    'waterAndPumpNeeds': {
      'isPumpRequired': false,
      'irrigationType': 'Penyiraman manual',
      'summary': 'Cukup disiram manual memakai gembor.',
      'items': ['Gembor berujung halus'],
    },
    'supportingEquipment': ['Meteran', 'Tatakan drainase', 'Sekop tangan'],
    'safetyNotes': [
      'Pastikan kapasitas beban struktur balkon sebelum memasang rak berat.',
      'Pisahkan instalasi listrik dari area air dan gunakan RCD/ELCB.',
    ],
    'installationSteps': [
      'Ukur ulang dimensi balkon dengan meteran.',
      'Tempatkan rak di sisi dinding yang tidak menghalangi akses.',
    ],
    'assumptions': ['Perkiraan ukuran mengikuti input pengguna.'],
    'dimensionDisclaimer': kGardenDimensionDisclaimer,
    'generalDisclaimer': kGardenDefaultGeneralDisclaimer,
  };
}

void main() {
  late Directory tempDir;
  late File samplePhoto;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('solaspace_garden_ui_test_');
    samplePhoto = File('${tempDir.path}${Platform.pathSeparator}balkon.jpg');
    // Minimal 1x1 PNG bytes so Image.file decodes cleanly in widget tests.
    await samplePhoto.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
  });

  tearDown(() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {
        // Di Windows, file handle Image.file kadang dilepas setelah frame selesai.
      }
    }
  });

  group('Navigasi SOLASPACE & regresi mode manual + SOLACARE', () {
    testWidgets(
        'SolaspacePage menampilkan tombol Perencanaan Manual dan AI Smart Garden Planner serta menavigasi dengan benar',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SolaspacePage()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('solaspace_create_plan_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('solaspace_ai_garden_planner_button')),
        findsOneWidget,
      );

      // 1. Masuk ke AI Smart Garden Planner
      await tester.tap(
        find.byKey(const Key('solaspace_ai_garden_planner_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SolaspaceAiGardenPage), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Regresi mode manual tetap langsung membuka SolaspacePlanFormPage
      await tester.tap(find.byKey(const Key('solaspace_create_plan_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SolaspacePlanFormPage), findsOneWidget);
    });

    testWidgets('Regresi SOLACARE tetap dapat dirender tanpa gangguan',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SolacarePage()));
      await tester.pumpAndSettle();
      expect(find.text('SOLACARE'), findsOneWidget);
    });
  });

  group('Alur Form, Upload Foto, Request AI, Rendering Hasil & Riwayat', () {
    testWidgets(
        'validasi form menolak submit tanpa foto & ukuran, lalu berhasil submit dengan foto dan menampilkan semua bagian hasil',
        (tester) async {
      final storage =
          GardenStorageService(baseDirectoryProvider: () async => tempDir);
      final aiService = GardenAiService(
        endpointUrl: 'https://worker.test/garden-analyze',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(_mockAiResponseJson()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceAiGardenPage(
            storageService: storage,
            aiService: aiService,
            imagePickerOverride: (_) async => XFile(samplePhoto.path),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Submit kosong -> error validasi tampil
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('garden_form_submit_button')),
      );
      expect(find.byKey(const Key('garden_form_errors_box')), findsOneWidget);
      expect(
        find.textContaining('Foto lokasi wajib diambil'),
        findsOneWidget,
      );

      // 2. Pilih foto via Galeri -> preview tampil, bisa dihapus lalu pilih lagi
      await _scrollToAndTap(
        tester,
        find.byKey(const Key('garden_form_gallery_button')),
        delta: -200,
      );
      expect(find.byKey(const Key('garden_form_photo_preview')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('garden_form_remove_photo_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_form_remove_photo_button')));
      await _settleWithRealIo(tester);
      expect(find.byKey(const Key('garden_form_photo_preview')), findsNothing);

      await _scrollToAndTap(
        tester,
        find.byKey(const Key('garden_form_camera_button')),
        delta: -200,
      );
      expect(find.byKey(const Key('garden_form_photo_preview')), findsOneWidget);

      // 3. Pastikan TIDAK ada input teknis manual di halaman awal AI
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilterChip), findsNothing);

      // 4. Submit analisis langsung cukup dengan foto -> navigasi ke halaman hasil
      await tester.ensureVisible(
        find.byKey(const Key('garden_form_submit_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('garden_form_submit_button')));
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byType(SolaspaceAiGardenResultPage).evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
      final resultVerticalScrollable = find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      );
      expect(
        find.byKey(const Key('garden_result_dimension_disclaimer')),
        findsOneWidget,
      );
      expect(find.text(kGardenDimensionDisclaimer), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_recommended_system_card')),
        220,
        scrollable: resultVerticalScrollable,
      );
      expect(
        find.text('Rak Pot Bertingkat dengan Tatakan Drainase'),
        findsAtLeastNWidgets(1),
      );

      // Verifikasi diagram skematik, peralatan, keselamatan, dan langkah pemasangan ter-render
      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_schematic_card')),
        220,
        scrollable: resultVerticalScrollable,
      );
      expect(
        find.byKey(const Key('garden_result_schematic_card')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('garden_result_safety_card')),
        240,
        scrollable: resultVerticalScrollable,
      );
      expect(find.byKey(const Key('garden_result_safety_card')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Langkah Pemasangan'),
        240,
        scrollable: resultVerticalScrollable,
      );
      expect(find.text('Langkah Pemasangan'), findsOneWidget);

      // 5. Kembali ke halaman form -> riwayat tersimpan dan dapat dibuka kembali
      await tester.pageBack();
      await tester.pumpAndSettle();

      final savedRecords = await storage.loadRecords();
      expect(savedRecords, hasLength(1));
      expect(savedRecords.first.analysisStatus, GardenAnalysisStatus.completed);

      await _scrollToAndTap(
        tester,
        find.byKey(Key('garden_history_card_${savedRecords.first.id}')),
      );
      expect(find.byType(SolaspaceAiGardenResultPage), findsOneWidget);
    });
  });
}
