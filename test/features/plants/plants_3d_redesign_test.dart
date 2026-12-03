import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/plants/pages/plant_detail_page.dart';
import 'package:solaterra/features/plants/pages/plants_catalog_page.dart';
import 'package:solaterra/features/plants/widgets/plant_growth_visualizer_3d.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    '1. Skala visualisasi 3D tumbuh proporsional 5 cm -> 10 cm -> 20 cm dan tetap aman (clamped)',
    () {
      for (final crop in SpaceCropId.values) {
        final s5 = PlantGrowthScaleModel.computeScale(
          cropId: crop,
          heightCm: 5.0,
        );
        final s10 = PlantGrowthScaleModel.computeScale(
          cropId: crop,
          heightCm: 10.0,
        );
        final s20 = PlantGrowthScaleModel.computeScale(
          cropId: crop,
          heightCm: 20.0,
        );
        final sExtreme = PlantGrowthScaleModel.computeScale(
          cropId: crop,
          heightCm: 500.0,
        );
        final sNull = PlantGrowthScaleModel.computeScale(
          cropId: crop,
          heightCm: null,
        );

        expect(s5, lessThan(s10), reason: '${crop.displayName}: 5cm < 10cm');
        expect(s10, lessThan(s20), reason: '${crop.displayName}: 10cm < 20cm');
        expect(sExtreme, lessThanOrEqualTo(PlantGrowthScaleModel.maxScale));
        expect(s5, greaterThanOrEqualTo(PlantGrowthScaleModel.minScale));
        expect(sNull, PlantGrowthScaleModel.unrecordedScale);
      }
    },
  );

  testWidgets(
    '2. Menu Tanaman tanpa Komoditas Aktif, tampilkan 7 komoditas & status jujur saat tinggi belum tersedia',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const MaterialApp(home: PlantsCatalogPage()));
      await tester.pumpAndSettle();

      // Pastikan tidak ada bagian/kartu "Komoditas Aktif" di menu Tanaman
      expect(find.text('Komoditas Aktif'), findsNothing);
      expect(find.text('KOMODITAS AKTIF'), findsNothing);
      expect(find.text('Katalog Tanaman'), findsOneWidget);

      // Pastikan seluruh 7 komoditas dapat di-scroll dan ditampilkan tanpa overflow
      final scrollable = find.byType(Scrollable).first;
      for (final crop in SolaterraCropCatalog.all) {
        final card = find.byKey(Key('plant_catalog_card_${crop.cropId.name}'));
        await tester.scrollUntilVisible(card, 240, scrollable: scrollable);
        expect(card, findsOneWidget);
        expect(find.text(crop.displayName), findsWidgets);
      }
      expect(find.text('Tinggi belum dicatat'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3. Sinkronisasi tinggi SOLAGROW (5 cm -> 10 cm) memperbarui skala AnimatedScale pada detail & katalog Tanaman',
    (tester) async {
      final plantingDate = DateTime.now().subtract(const Duration(days: 12));
      SharedPreferences.setMockInitialValues({
        'solagrow_records': jsonEncode([
          {
            'name': 'Cabai Merah Besar',
            'cropId': SpaceCropId.cabaiMerahBesar.name,
            'plantingDate': plantingDate.toIso8601String(),
            'height': 5.0,
            'note': 'Bibit baru pindah tanam',
            'history': [],
          },
        ]),
      });

      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: SolaterraPlantDetailPage(
            cropId: SpaceCropId.cabaiMerahBesar,
            stagePageBuilder: (stage) {
              // Simulasikan pengguna membuka SOLAGROW dan memperbarui tinggi 5 cm -> 10 cm
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('mock_update_height_to_10'),
                    onPressed: () async {
                      const storage = SolagrowStorageService();
                      final plants = await storage.loadPlants();
                      final updated = plants.first.copyWith(
                        height: 10.0,
                        history: [
                          SolagrowGrowthEntry(
                            recordedAt: DateTime.now(),
                            previousHeight: 5.0,
                            newHeight: 10.0,
                            note: 'Tumbuh 5 cm minggu ini',
                          ),
                        ],
                      );
                      await storage.savePlants([updated]);
                      if (tester.element(find.byKey(const Key('mock_update_height_to_10'))).mounted) {
                        Navigator.pop(
                          tester.element(
                            find.byKey(const Key('mock_update_height_to_10')),
                          ),
                        );
                      }
                    },
                    child: Text('Update ${stage.moduleName}'),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Kondisi awal 5.0 cm
      expect(find.text('5.0 cm'), findsWidgets);
      final scaleBefore = tester
          .widget<AnimatedScale>(
            find.byKey(const Key('plant_3d_scale_cabaiMerahBesar')),
          )
          .scale;

      // Tekan tombol menuju SOLAGROW untuk memperbarui tinggi menjadi 10 cm
      final solagrowBtn = find.byKey(const Key('plant_detail_start_solagrow'));
      await tester.scrollUntilVisible(
        solagrowBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(solagrowBtn);
      await tester.pump();
      await tester.tap(solagrowBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mock_update_height_to_10')));
      await tester.pumpAndSettle();

      // Setelah kembali dari SOLAGROW, tinggi menjadi 10.0 cm dan skala ilustrasi membesar
      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.text('10.0 cm'), findsWidgets);

      final scaleAfter = tester
          .widget<AnimatedScale>(
            find.byKey(const Key('plant_3d_scale_cabaiMerahBesar')),
          )
          .scale;
      expect(scaleAfter, greaterThan(scaleBefore));

      // Riwayat perubahan tinggi juga tampil
      await tester.scrollUntilVisible(
        find.textContaining('5.0 → 10.0 cm'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('5.0 → 10.0 cm'), findsOneWidget);
    },
  );
}
