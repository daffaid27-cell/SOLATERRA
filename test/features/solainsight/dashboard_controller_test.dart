import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solainsight/services/dashboard_controller.dart';

DashboardSnapshot _snapshotWithHarvest(double kg, DateTime loadedAt) {
  return DashboardSnapshot(
    loadedAt: loadedAt,
    growHarvest: GrowHarvestSummary(
      harvestEntries: [
        InsightHarvestEntry(
          plantName: 'Cabai Kebun',
          harvestDate: loadedAt,
          weightKg: kg,
        ),
      ],
      harvestByPlant: [
        HarvestByPlantSummary(
          plantName: 'Cabai Kebun',
          totalWeightKg: kg,
          harvestCount: 1,
        ),
      ],
    ),
    manualSpacePlans: const [],
    aiGardenPlans: const [],
    soilAnalyses: const [],
    careRecords: const [],
    climateHistory: const [],
    activityLog: const [],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'handles repeated refresh calls without race condition overwriting newer snapshot with slower older response',
    () async {
      final firstCompleter = Completer<DashboardSnapshot>();
      final secondCompleter = Completer<DashboardSnapshot>();
      var callCount = 0;

      final controller = DashboardController(
        snapshotLoader: () {
          callCount++;
          if (callCount == 1) return firstCompleter.future;
          return secondCompleter.future;
        },
      );

      final firstRefresh = controller.refresh();
      expect(controller.isLoading, isTrue);

      final secondRefresh = controller.refresh();
      expect(controller.isLoading, isTrue);

      // Respons kedua (lebih baru) selesai lebih cepat.
      secondCompleter.complete(
        _snapshotWithHarvest(12.5, DateTime(2026, 12, 2, 15, 2)),
      );
      await secondRefresh;

      expect(controller.isLoading, isFalse);
      expect(controller.hasLoadedOnce, isTrue);
      expect(controller.snapshot.totalHarvestKg, 12.5);

      // Respons pertama (basi) datang belakangan -> harus diabaikan.
      firstCompleter.complete(
        _snapshotWithHarvest(3.0, DateTime(2026, 12, 2, 15, 1)),
      );
      await firstRefresh;

      expect(controller.isLoading, isFalse);
      expect(controller.snapshot.totalHarvestKg, 12.5);

      controller.dispose();
    },
  );

  test(
    'disposing controller while async loading is in flight does not notify listeners or throw use-after-dispose',
    () async {
      final completer = Completer<DashboardSnapshot>();
      final controller = DashboardController(
        snapshotLoader: () => completer.future,
      );

      var listenerCalls = 0;
      controller.addListener(() => listenerCalls++);

      final loadFuture = controller.initialize();
      expect(controller.isLoading, isTrue);

      controller.dispose();
      final callsAtDispose = listenerCalls;

      completer.complete(
        _snapshotWithHarvest(8.0, DateTime(2026, 12, 2, 15, 10)),
      );
      await loadFuture;

      expect(listenerCalls, callsAtDispose);
    },
  );

  test(
    'preserves previous snapshot and exposes errorMessage when refresh fails',
    () async {
      var shouldFail = false;
      final controller = DashboardController(
        snapshotLoader: () async {
          if (shouldFail) {
            throw Exception('Simulated read failure');
          }
          return _snapshotWithHarvest(5.0, DateTime(2026, 12, 2, 15, 0));
        },
      );

      await controller.initialize();
      expect(controller.snapshot.totalHarvestKg, 5.0);
      expect(controller.errorMessage, isNull);

      shouldFail = true;
      await controller.refresh();

      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNotNull);
      // Snapshot terakhir yang valid tetap dipertahankan.
      expect(controller.snapshot.totalHarvestKg, 5.0);

      controller.dispose();
    },
  );
}
