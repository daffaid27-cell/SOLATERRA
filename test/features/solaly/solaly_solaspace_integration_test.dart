// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaly/services/solaly_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_site_condition.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';

SpacePlanRecord _sampleManualPlan({bool withResult = true}) {
  return SpacePlanRecord(
    id: 'manual_1',
    title: 'Kebun Cabai Teras',
    cropId: SpaceCropId.cabaiMerahBesar,
    method: SpaceCultivationMethod.polybag,
    dimensions: const SpaceDimensions(lengthCm: 300, widthCm: 200),
    createdAt: DateTime(2026, 12, 2, 10, 0),
    siteCondition: const SpaceSiteCondition(
      locationType: SpaceLocationType.balkon,
      lightCondition: SpaceLightCondition.penuh,
      waterAvailability: SpaceWaterAvailability.dekatKeran,
    ),
    result: withResult
        ? const SpacePlanResult(
            totalAreaSqm: 6.0,
            effectiveAreaSqm: 4.8,
            effectiveLengthCm: 300,
            effectiveWidthCm: 160,
            estimatedPlantCapacity: 16,
          )
        : null,
  );
}

GardenPlanRecord _sampleAiGardenPlan({
  required String status,
  bool withResult = true,
}) {
  return GardenPlanRecord(
    id: 'garden_1',
    title: 'Balkon Selatan',
    imagePath: '/private/storage/secret_garden_photo.jpg',
    createdAt: DateTime(2026, 12, 2, 11, 0),
    input: const GardenPlannerInput(),
    analysisStatus: status,
    result: withResult
        ? GardenAnalysisResult.fromJson({
            'isPhotoSufficient': true,
            'detectedLocationType': 'balkon',
            'detectedLocationConfidence': 'tinggi',
            'locationSummary': 'Balkon terbuka dengan pencahayaan baik.',
            'recommendedSystem': {
              'name': 'Rak Bertingkat Polibag',
              'category': 'Vertical',
              'suitabilityReason': 'Memaksimalkan ruang balkon sempit',
              'difficultyLevel': 'Mudah',
              'spaceUsageNote': 'Cocok untuk sisi dinding balkon',
            },
            'suitablePlants': [
              {
                'name': 'Cabai Rawit',
                'reason': 'Toleran hangat',
                'careNote': 'Siram teratur',
              },
            ],
            'rackAndContainerNeeds': {
              'summary': '2 rak besi 3 tingkat dan 12 polibag 30 cm',
              'items': ['Rak besi', 'Polibag 30 cm'],
            },
            'electricalNeeds': {
              'isElectricityRequired': false,
              'summary': 'Tidak wajib listrik tambahan karena cukup cahaya.',
            },
            'waterAndPumpNeeds': {
              'isPumpRequired': false,
              'irrigationType': 'Manual / Tetes sederhana',
              'summary': 'Penyiraman manual memadai.',
            },
          })
        : null,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    '1. Manual Planner result menampilkan tombol Tanya SOLALY, mempertahankan riwayat lama, dan mengirim konteks rencana',
    (tester) async {
      const storage = SolalyStorageService();
      await storage.saveMessages([
        SolalyMessage(
          id: 'old_1',
          role: SolalyMessageRole.user,
          text: 'Riwayat lama tetap ada',
          timestamp: DateTime(2026, 12, 1, 8, 0),
          source: SolalyAnswerSource.userInput,
        ),
      ]);

      final manualPlan = _sampleManualPlan(withResult: true);
      final focusCtx = SolalyContextBuilder.buildManualPlanFocusContext(
        manualPlan,
      );
      expect(focusCtx, isNotNull);
      expect(focusCtx!['cropName'], 'Cabai Merah Besar');
      expect(focusCtx['effectiveAreaSqm'], 4.8);
      expect(focusCtx['estimatedPlantCapacity'], 16);
      // Nilai yang tidak dihitung (ekonomi / hasil panen) tidak dikarang
      expect(focusCtx.containsKey('economics'), isFalse);
      expect(focusCtx.containsKey('estimatedYieldGramRange'), isFalse);

      await tester.pumpWidget(
        MaterialApp(home: SolaspaceResultPage(record: manualPlan)),
      );
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('space_result_ask_solaly_button'));
      expect(btn, findsOneWidget);
      expect(find.text('Tanya SOLALY tentang Rencana Ini'), findsOneWidget);

      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.byType(SolalyPage), findsOneWidget);
      // Riwayat lama tidak terhapus
      expect(find.text('Riwayat lama tetap ada'), findsOneWidget);
      // Pertanyaan awal & evaluasi lokal berbasis konteks rencana tampil
      expect(
        find.textContaining('Tolong jelaskan dan evaluasi rencana kebun'),
        findsOneWidget,
      );
      expect(find.textContaining('Cabai Merah Besar'), findsAtLeastNWidgets(1));
      expect(find.textContaining('16 tanaman'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    '1b. Manual Planner tanpa result tidak menampilkan tombol Tanya SOLALY',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SolaspaceResultPage(record: _sampleManualPlan(withResult: false)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('space_result_ask_solaly_button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    '2. AI Garden selesai + punya result menampilkan tombol Tanya SOLALY dan mengirim konteks tanpa imagePath',
    (tester) async {
      final aiPlan = _sampleAiGardenPlan(
        status: GardenAnalysisStatus.completed,
        withResult: true,
      );
      final focusCtx = SolalyContextBuilder.buildAiGardenFocusContext(aiPlan);
      expect(focusCtx, isNotNull);
      expect(focusCtx!['recommendedSystem'], 'Rak Bertingkat Polibag');
      expect(focusCtx['suitablePlants'], ['Cabai Rawit']);
      expect(
        focusCtx.toString().contains('secret_garden_photo.jpg'),
        isFalse,
      );

      await tester.pumpWidget(
        MaterialApp(home: SolaspaceAiGardenResultPage(record: aiPlan)),
      );
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('garden_result_ask_solaly_button'));
      await tester.scrollUntilVisible(
        btn,
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            )
            .first,
      );
      expect(btn, findsOneWidget);

      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.byType(SolalyPage), findsOneWidget);
      expect(
        find.textContaining('Tolong jelaskan dan evaluasi hasil rencana AI Garden'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Rak Bertingkat Polibag'),
        findsAtLeastNWidgets(1),
      );
    },
  );

  testWidgets(
    '3. AI Garden gagal / photoInsufficient / analyzing / tanpa result tidak menampilkan tombol Tanya SOLALY',
    (tester) async {
      for (final scenario in [
        _sampleAiGardenPlan(
          status: GardenAnalysisStatus.failed,
          withResult: false,
        ),
        _sampleAiGardenPlan(
          status: GardenAnalysisStatus.photoInsufficient,
          withResult: false,
        ),
        _sampleAiGardenPlan(
          status: GardenAnalysisStatus.analyzing,
          withResult: false,
        ),
        _sampleAiGardenPlan(
          status: GardenAnalysisStatus.completed,
          withResult: false,
        ),
      ]) {
        expect(
          SolalyContextBuilder.buildAiGardenFocusContext(scenario),
          isNull,
        );

        await tester.pumpWidget(
          MaterialApp(home: SolaspaceAiGardenResultPage(record: scenario)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('garden_result_ask_solaly_button')),
          findsNothing,
        );
      }
    },
  );
}
