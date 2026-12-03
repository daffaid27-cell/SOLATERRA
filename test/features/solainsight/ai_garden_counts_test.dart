import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';
import 'package:solaterra/features/solainsight/widgets/home_kpi_section.dart';
import 'package:solaterra/features/solainsight/widgets/insight_module_history_cards.dart';
import 'package:solaterra/features/solainsight/widgets/insight_summary_section.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';

GardenPlanRecord _record(
  String id,
  String status, {
  bool withResult = false,
  int minute = 0,
}) {
  return GardenPlanRecord(
    id: id,
    title: 'Kebun $id',
    imagePath: '/nonexistent/$id.jpg',
    createdAt: DateTime(2026, 12, 2, 10, minute),
    input: const GardenPlannerInput(),
    analysisStatus: status,
    result: withResult ? GardenAnalysisResult.fromJson(const {}) : null,
  );
}

DashboardSnapshot _snapshot(List<GardenPlanRecord> plans) {
  return DashboardSnapshot(
    loadedAt: DateTime(2026, 12, 2, 15),
    growHarvest: DashboardSnapshot.empty().growHarvest,
    manualSpacePlans: const [],
    aiGardenPlans: plans,
    soilAnalyses: const [],
    careRecords: const [],
    climateHistory: const [],
    activityLog: const [],
  );
}

List<GardenPlanRecord> _onSuccessThreeFailed() => [
  _record('ok', GardenAnalysisStatus.completed, withResult: true, minute: 4),
  _record('f1', GardenAnalysisStatus.failed, minute: 3),
  _record('f2', GardenAnalysisStatus.failed, minute: 2),
  _record('f3', GardenAnalysisStatus.failed, minute: 1),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('DashboardSnapshot AI Garden counts', () {
    test('1 berhasil + 3 gagal menghasilkan hitungan berhasil 1', () {
      final s = _snapshot(_onSuccessThreeFailed());
      expect(s.aiGardenPlanCount, 1);
    });

    test('status analyzing tidak dihitung berhasil', () {
      final s = _snapshot([
        _record('a', GardenAnalysisStatus.analyzing),
        _record(
          'a2',
          GardenAnalysisStatus.analyzing,
          withResult: true,
        ),
      ]);
      expect(s.aiGardenPlanCount, 0);
      expect(s.failedAiGardenPlanCount, 0);
    });

    test('status photoInsufficient tidak dihitung berhasil maupun gagal', () {
      final s = _snapshot([
        _record('p', GardenAnalysisStatus.photoInsufficient),
        _record(
          'p2',
          GardenAnalysisStatus.photoInsufficient,
          withResult: true,
        ),
      ]);
      expect(s.aiGardenPlanCount, 0);
      expect(s.failedAiGardenPlanCount, 0);
    });

    test('completed tanpa result tidak dihitung berhasil', () {
      final s = _snapshot([_record('c', GardenAnalysisStatus.completed)]);
      expect(s.aiGardenPlanCount, 0);
      expect(s.totalAiGardenRecordCount, 1);
    });

    test('total record tetap menghitung seluruh proses', () {
      final s = _snapshot([
        ..._onSuccessThreeFailed(),
        _record('an', GardenAnalysisStatus.analyzing),
        _record('ph', GardenAnalysisStatus.photoInsufficient),
      ]);
      expect(s.totalAiGardenRecordCount, 6);
      expect(s.aiGardenPlanCount, 1);
    });

    test('jumlah gagal dihitung terpisah', () {
      final s = _snapshot(_onSuccessThreeFailed());
      expect(s.failedAiGardenPlanCount, 3);
      expect(s.totalAiGardenRecordCount, 4);
      expect(
        DashboardSnapshot.gardenFailureSummary(s.aiGardenPlans),
        '1 berhasil • 3 gagal analisis',
      );
    });

    test('data kosong tidak menyebabkan error', () {
      final s = DashboardSnapshot.empty();
      expect(s.aiGardenPlanCount, 0);
      expect(s.totalAiGardenRecordCount, 0);
      expect(s.failedAiGardenPlanCount, 0);
      expect(s.isCompletelyEmpty, isTrue);
      expect(DashboardSnapshot.gardenFailureSummary(const []), isNull);
    });
  });

  test(
    'aktivitas gagal tetap masuk riwayat dan data lokal tidak berubah',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        GardenStorageService.storageKey,
        jsonEncode(_onSuccessThreeFailed().map((e) => e.toJson()).toList()),
      );
      final keysBefore = prefs.getKeys().toList()..sort();
      final valuesBefore = {for (final k in keysBefore) k: prefs.get(k)};

      final snapshot = await SolainsightAggregatorService(
        clock: () => DateTime(2026, 12, 2, 15),
      ).loadSnapshot();

      expect(snapshot.aiGardenPlanCount, 1);
      expect(snapshot.totalAiGardenRecordCount, 4);
      expect(snapshot.failedAiGardenPlanCount, 3);

      final aiActivities = snapshot.activityLog
          .where((a) => a.module == CultivationActivityModule.solaspaceAiGarden)
          .toList();
      expect(aiActivities.length, 4);
      expect(
        aiActivities.where(
          (a) => a.badgeLabel == GardenAnalysisStatus.failed,
        ),
        hasLength(3),
      );

      final prefsAfter = await SharedPreferences.getInstance();
      final keysAfter = prefsAfter.getKeys().toList()..sort();
      expect(keysAfter, keysBefore);
      for (final k in keysAfter) {
        expect(prefsAfter.get(k), valuesBefore[k]);
      }
    },
  );

  testWidgets('Beranda dan SOLAINSIGHT menampilkan hitungan konsisten', (
    tester,
  ) async {
    final snapshot = _snapshot(_onSuccessThreeFailed());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                HomeKpiSection(snapshot: snapshot),
                InsightSummarySection(snapshot: snapshot),
                InsightSpaceSummaryCard(
                  manualPlans: const [],
                  aiGardenPlans: snapshot.aiGardenPlans,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Beranda.
    expect(
      find.text(
        'SOLASPACE Manual • AI Garden: 1 berhasil • 3 gagal analisis',
      ),
      findsOneWidget,
    );
    // Ringkasan evaluasi SOLAINSIGHT.
    expect(
      find.textContaining('1 rencana AI Garden berhasil (3 gagal analisis)'),
      findsOneWidget,
    );
    // Kartu ringkasan SOLASPACE.
    expect(
      find.descendant(
        of: find.byKey(const Key('space_summary_ai_garden')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('space_summary_ai_garden_failed')),
      findsOneWidget,
    );
    expect(
      find.text('AI Garden: 1 berhasil • 3 gagal analisis'),
      findsOneWidget,
    );
  });

  testWidgets('data kosong merender UI tanpa error', (tester) async {
    final snapshot = DashboardSnapshot.empty();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                HomeKpiSection(snapshot: snapshot),
                InsightSummarySection(snapshot: snapshot),
                const InsightSpaceSummaryCard(
                  manualPlans: [],
                  aiGardenPlans: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
