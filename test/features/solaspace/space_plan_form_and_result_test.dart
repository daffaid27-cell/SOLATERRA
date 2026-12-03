import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_plan_form_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

Widget _wrapApp(Widget home) {
  return MaterialApp(home: home);
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  const planner = SpacePlannerService();
  const storage = SpaceStorageService();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. SolaspacePlanFormPage — input, kebijakan agronomi & validasi', () {
    testWidgets(
        'membuka form, memilih komoditas & metode, dan mengevaluasi kebijakan agronomi',
        (tester) async {
      await tester.pumpWidget(_wrapApp(const SolaspacePlanFormPage()));

      expect(find.text('Buat Rencana SOLASPACE'), findsOneWidget);
      expect(find.byKey(const Key('space_form_length_m_field')), findsOneWidget);
      expect(find.byKey(const Key('space_form_width_m_field')), findsOneWidget);

      // Default Cabai Merah Besar + Bedengan + Lahan Terbuka -> DIREKOMENDASIKAN
      expect(
        find.textContaining('Kebijakan Metode: DIREKOMENDASIKAN'),
        findsOneWidget,
      );

      // Pilih komoditas Cabai Rawit, metode Polybag, lingkungan Tidak Disebutkan
      // -> MEMERLUKAN LINGKUNGAN TERTENTU (screenhouse)
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_crop_dropdown')),
      );
      await tester.tap(find.text('Cabai Rawit').last);
      await tester.pumpAndSettle();

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_method_polybag')),
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_env_dropdown')),
      );
      await tester.tap(find.text('Tidak Disebutkan').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Kebijakan Metode: MEMERLUKAN LINGKUNGAN TERTENTU'),
        findsOneWidget,
      );
    });

    testWidgets(
        'menolak metode yang tidak direkomendasikan dan tidak menyimpan record',
        (tester) async {
      await tester.pumpWidget(_wrapApp(const SolaspacePlanFormPage()));

      await tester.enterText(
        find.byKey(const Key('space_form_length_m_field')),
        '4',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_width_m_field')),
        '3',
      );

      // Pilih Terong Ungu + Rak / Vertical Garden -> TIDAK DIREKOMENDASIKAN
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_crop_dropdown')),
      );
      await tester.tap(find.text('Terong Ungu').last);
      await tester.pumpAndSettle();

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_method_rakVertical')),
      );

      expect(
        find.textContaining('Kebijakan Metode: TIDAK DIREKOMENDASIKAN'),
        findsOneWidget,
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      expect(find.byKey(const Key('space_form_error_banner')), findsOneWidget);
      expect(find.text('Hasil SOLASPACE'), findsNothing);
      expect(await storage.loadRecords(), isEmpty);
    });

    testWidgets(
        'validasi dimensi kosong atau tidak valid menolak pengiriman tanpa menyimpan',
        (tester) async {
      await tester.pumpWidget(_wrapApp(const SolaspacePlanFormPage()));

      // Submit dengan panjang dan lebar kosong
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      expect(find.byKey(const Key('space_form_error_banner')), findsOneWidget);
      expect(
        find.textContaining('Panjang lahan (meter) wajib diisi'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Lebar lahan (meter) wajib diisi'),
        findsOneWidget,
      );
      expect(await storage.loadRecords(), isEmpty);

      // Isi dimensi 0 dan teks tidak valid
      await tester.scrollUntilVisible(
        find.byKey(const Key('space_form_length_m_field')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('space_form_length_m_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_width_m_field')),
        'abc',
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      expect(
        find.textContaining('Lebar lahan (m) harus berupa angka yang valid'),
        findsOneWidget,
      );
      expect(await storage.loadRecords(), isEmpty);
    });

    testWidgets(
        'membuat rencana kentang bedengan (Hamdani 2016), menyimpan ke SpaceStorageService, dan menavigasi ke SolaspaceResultPage',
        (tester) async {
      await tester.pumpWidget(_wrapApp(const SolaspacePlanFormPage()));

      await tester.enterText(
        find.byKey(const Key('space_form_title_field')),
        'Blok Kentang Atlantik',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_length_m_field')),
        '4',
      );
      await tester.enterText(
        find.byKey(const Key('space_form_width_m_field')),
        '2.8',
      );

      // Pilih Kentang Konsumsi + Bedengan + Lahan Terbuka
      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_crop_dropdown')),
      );
      await tester.tap(find.text('Kentang Konsumsi').last);
      await tester.pumpAndSettle();

      // Pastikan studi Hamdani 2016 terpilih
      await _scrollAndTap(
        tester,
        find.byKey(
          const Key(
            'space_form_spec_kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          ),
        ),
      );

      // Lengkapi lebar parit manual 40 cm (tidak ada pada studi Hamdani 2016)
      await tester.scrollUntilVisible(
        find.byKey(const Key('space_form_furrow_width_field')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('space_form_furrow_width_field')),
        '40',
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('space_form_submit_button')),
      );

      // Berhasil navigasi ke SolaspaceResultPage
      expect(find.text('Hasil SOLASPACE'), findsOneWidget);
      expect(find.text('Blok Kentang Atlantik'), findsOneWidget);
      expect(find.text('40 tanaman'), findsOneWidget);
      expect(find.text('2 bedengan'), findsOneWidget);
      expect(find.text('11,2 m²'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byType(SpaceLayoutCanvas),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(SpaceLayoutCanvas), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);

      // Pastikan record tersimpan ke SpaceStorageService dengan ID dari service
      final saved = await storage.loadRecords();
      expect(saved, hasLength(1));
      expect(saved.first.id, isNotEmpty);
      expect(saved.first.title, 'Blok Kentang Atlantik');
      expect(saved.first.result?.estimatedPlantCapacity, 40);
      expect(saved.first.result?.bedCount, 2);
      expect(
        saved.first.specId,
        'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
      );
    });
  });

  group('2. SolaspaceResultPage — Yield Guard, provenance, sitasi & isolasi ekonomi',
      () {
    testWidgets(
        'menampilkan siklus penuh (min/ref/max), sumber, provenance, asumsi, peringatan, dan tab ekonomi terkunci tidak mengubah kapasitas',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Kentang Siklus Penuh',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
        id: 'rec-full-cycle',
      );
      final originalCapacity = record.result!.estimatedPlantCapacity;

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      // Kapasitas & denah
      expect(find.text('40 tanaman'), findsOneWidget);
      expect(find.text('2 bedengan'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(SpaceLayoutCanvas),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(InteractiveViewer), findsOneWidget);

      // Yield Guard: Siklus Penuh (Minimum, Referensi, Maksimum)
      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Satu Siklus Penuh'), findsOneWidget);
      expect(find.text('Minimum'), findsOneWidget);
      expect(find.text('Referensi'), findsOneWidget);
      expect(find.text('Maksimum'), findsOneWidget);
      expect(find.text('18,03 kg'), findsOneWidget); // 40 * 450.8 g
      expect(find.text('24,32 kg'), findsOneWidget); // 40 * 608.0 g
      expect(find.text('28,08 kg'), findsOneWidget); // 40 * 702.1 g

      // Asumsi, Provenance, dan Sitasi
      await tester.scrollUntilVisible(
        find.text('Asal Parameter (Katalog vs Input Manual)'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dari studi katalog'), findsWidgets);
      expect(find.text('Input manual pengguna'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Sumber Studi & Sitasi'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Hamdani'), findsWidgets);

      // Pindah ke tab Analisis Ekonomi dan kembali lagi tanpa mengubah kapasitas
      await tester.tap(find.byKey(const Key('space_result_tab_economics')));
      await tester.pumpAndSettle();
      expect(find.text('Status Keandalan & Ringkasan Biaya'), findsOneWidget);
      expect(find.text('BIAYA KOSONG'), findsOneWidget);

      await tester.tap(find.byKey(const Key('space_result_tab_capacity')));
      await tester.pumpAndSettle();
      expect(record.result!.estimatedPlantCapacity, originalCapacity);
      expect(find.text('40 tanaman'), findsOneWidget);
    });

    testWidgets(
        'menampilkan panen parsial (Rismayanti 2024) dengan jumlah panen dan catatan keterbatasan',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Cabai Polibag Parsial',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'cabai_merah_besar_polybag_rismayanti_2024',
          containerLengthCm: 30,
          containerWidthCm: 30,
          gapBetweenContainersCm: 20,
        ),
        id: 'rec-partial',
      );

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.textContaining('Panen Parsial'), findsWidgets);
      expect(find.text('Satu Siklus Penuh'), findsNothing);
      expect(find.text('Asumsi & Batasan Hasil Panen'), findsOneWidget);
    });

    testWidgets(
        'menampilkan batas bawah saja (Paprika Supriatna 2021) dengan simbol >= tanpa referensi/maksimum',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Paprika Screenhouse Batas Bawah',
          cropId: SpaceCropId.paprika,
          method: SpaceCultivationMethod.greenhouseSubstrat,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          specId: 'paprika_screenhouse_substrat_supriatna_2021',
          columnGapCm: 10,
          rowGapCm: 40,
        ),
        id: 'rec-lower-bound',
      );

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      // 21 wadah, 42 tanaman
      expect(find.text('42 tanaman'), findsOneWidget);
      expect(find.text('21 wadah'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Batas Bawah Observasi'), findsOneWidget);
      expect(find.textContaining('≥ '), findsOneWidget);
      expect(find.text('Referensi'), findsNothing);
      expect(find.text('Maksimum'), findsNothing);
    });

    testWidgets(
        'menampilkan siklus panen belum diketahui (Nurshanti 2026) tanpa menyebut siklus penuh',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Terong Bedengan Siklus Tak Diketahui',
          cropId: SpaceCropId.terongUngu,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 500, widthCm: 300),
          specId: 'terong_ungu_bedengan_yupita_nurshanti_2026',
          bedWidthCm: 100,
          furrowWidthCm: 40,
        ),
        id: 'rec-unknown-cycle',
      );

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Siklus Panen Belum Diketahui'), findsOneWidget);
      expect(find.text('Satu Siklus Penuh'), findsNothing);
      expect(
        find.textContaining('tidak dapat dianggap sebagai hasil satu musim penuh'),
        findsOneWidget,
      );
    });

    testWidgets(
        'menampilkan data ton/ha (Maftuah 2019) sesuai sumber tanpa konversi ke luas lahan',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Cabai Gambut Maftuah',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 500, widthCm: 300),
          specId: 'cabai_merah_besar_bedengan_maftuah_2019',
        ),
        id: 'rec-ton-ha',
      );

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Data Sumber per Hektare (ton/ha)'), findsOneWidget);
      expect(find.text('4,5 ton/ha'), findsOneWidget);
      expect(find.text('9,8 ton/ha'), findsOneWidget);
      expect(
        find.textContaining('tidak dikonversi atau diekstrapolasi'),
        findsOneWidget,
      );
    });

    testWidgets(
        'menampilkan unavailable pada mode manual murni dengan info simulasi tahap berikutnya',
        (tester) async {
      final record = planner.createPlanRecord(
        const SpacePlanRequest(
          title: 'Rencana Manual Murni',
          cropId: SpaceCropId.cabaiMerahBesar,
          method: SpaceCultivationMethod.polybag,
          dimensions: SpaceDimensions(lengthCm: 300, widthCm: 200),
          containerLengthCm: 30,
          containerWidthCm: 30,
          gapBetweenContainersCm: 20,
        ),
        id: 'rec-unavailable',
      );

      await tester.pumpWidget(_wrapApp(SolaspaceResultPage(record: record)));

      await tester.scrollUntilVisible(
        find.text('Estimasi Hasil Panen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Data hasil panen tidak tersedia'), findsOneWidget);
      expect(
        find.textContaining('Simulasi panen manual akan tersedia di tab Analisis Ekonomi'),
        findsOneWidget,
      );
    });
  });
}
