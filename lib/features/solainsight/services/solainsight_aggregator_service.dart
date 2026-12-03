import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solainsight/models/cultivation_activity_item.dart';
import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';

/// Layanan agregasi READ-ONLY lintas modul untuk Beranda dan SOLAINSIGHT.
///
/// Seluruh operasi hanya memanggil metode baca (`getString`, `loadRecords`,
/// `loadHistory`) tanpa pernah menulis, menghapus, atau memigrasikan key
/// [SharedPreferences] milik modul mana pun, tanpa membaca file gambar dari
/// disk, dan tanpa memicu panggilan GPS maupun HTTP.
class SolainsightAggregatorService {
  static const String solagrowStorageKey = 'solagrow_records';
  static const String solaharvestStorageKey = 'solaharvest_records';

  final Future<SharedPreferences> Function() _prefsProvider;
  final SoilStorageService _soilStorage;
  final SeedStorageService _seedStorage;
  final CareStorageService _careStorage;
  final SpaceStorageService _spaceStorage;
  final GardenStorageService _gardenStorage;
  final ClimateHistoryService _climateHistory;
  final DateTime Function() _clock;

  SolainsightAggregatorService({
    Future<SharedPreferences> Function()? prefsProvider,
    SoilStorageService? soilStorage,
    SeedStorageService? seedStorage,
    CareStorageService? careStorage,
    SpaceStorageService? spaceStorage,
    GardenStorageService? gardenStorage,
    ClimateHistoryService? climateHistory,
    DateTime Function()? clock,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       _soilStorage =
           soilStorage ?? SoilStorageService(prefsProvider: prefsProvider),
       _seedStorage =
           seedStorage ?? SeedStorageService(prefsProvider: prefsProvider),
       _careStorage = careStorage ?? CareStorageService(),
       _spaceStorage = spaceStorage ?? const SpaceStorageService(),
       _gardenStorage = gardenStorage ?? const GardenStorageService(),
       _climateHistory =
           climateHistory ??
           ClimateHistoryService(prefsProvider: prefsProvider),
       _clock = clock ?? DateTime.now;

  /// Membaca seluruh sumber data modul yang tersedia secara paralel dan
  /// membentuk [DashboardSnapshot] read-only.
  Future<DashboardSnapshot> loadSnapshot() async {
    final results = await Future.wait<Object>([
      _loadGrowPlantsReadOnly(),
      _loadHarvestEntriesReadOnly(),
      _safeLoad(_soilStorage.loadRecords),
      _safeLoad(_careStorage.loadRecords),
      _safeLoad(_spaceStorage.loadRecords),
      _safeLoad(_gardenStorage.loadRecords),
      _safeLoad(_climateHistory.loadHistory),
      _safeLoad(_seedStorage.loadRecords),
    ]);

    final growPlants = results[0] as List<InsightGrowPlant>;
    final harvestEntries = results[1] as List<InsightHarvestEntry>;
    final soilAnalyses = List<SoilAnalysisRecord>.from(
      results[2] as List<SoilAnalysisRecord>,
    )..sort((a, b) => b.analyzedAt.compareTo(a.analyzedAt));

    final careRecords = List<CareRecord>.from(results[3] as List<CareRecord>)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final manualSpacePlans = List<SpacePlanRecord>.from(
      results[4] as List<SpacePlanRecord>,
    )..sort((a, b) {
        final aTime = a.updatedAt ?? a.createdAt;
        final bTime = b.updatedAt ?? b.createdAt;
        return bTime.compareTo(aTime);
      });

    final aiGardenPlans = List<GardenPlanRecord>.from(
      results[5] as List<GardenPlanRecord>,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final climateHistory = List<WeatherHistoryEntry>.from(
      results[6] as List<WeatherHistoryEntry>,
    )..sort((a, b) {
        final dateCompare = b.date.compareTo(a.date);
        if (dateCompare != 0) return dateCompare;
        return b.recordedAt.compareTo(a.recordedAt);
      });

    final seedAnalyses = List<SeedAnalysisRecord>.from(
      results[7] as List<SeedAnalysisRecord>,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final growHarvest = GrowHarvestSummary(
      monitoredPlants: List<InsightGrowPlant>.unmodifiable(growPlants),
      harvestEntries: List<InsightHarvestEntry>.unmodifiable(harvestEntries),
      harvestByPlant: GrowHarvestSummary.aggregateHarvestByPlant(
        harvestEntries,
      ),
    );

    final activityLog = _buildActivityLog(
      growPlants: growPlants,
      harvestEntries: harvestEntries,
      soilAnalyses: soilAnalyses,
      careRecords: careRecords,
      manualSpacePlans: manualSpacePlans,
      aiGardenPlans: aiGardenPlans,
      seedAnalyses: seedAnalyses,
      climateHistory: climateHistory,
    );

    return DashboardSnapshot(
      loadedAt: _clock(),
      growHarvest: growHarvest,
      manualSpacePlans: List<SpacePlanRecord>.unmodifiable(manualSpacePlans),
      aiGardenPlans: List<GardenPlanRecord>.unmodifiable(aiGardenPlans),
      seedAnalyses: List<SeedAnalysisRecord>.unmodifiable(seedAnalyses),
      soilAnalyses: List<SoilAnalysisRecord>.unmodifiable(soilAnalyses),
      careRecords: List<CareRecord>.unmodifiable(careRecords),
      climateHistory: List<WeatherHistoryEntry>.unmodifiable(climateHistory),
      activityLog: List<CultivationActivityItem>.unmodifiable(activityLog),
    );
  }

  Future<List<T>> _safeLoad<T>(Future<List<T>> Function() loader) async {
    try {
      return await loader();
    } catch (_) {
      return const [];
    }
  }

  /// Pembacaan defensif read-only `solagrow_records` per item.
  Future<List<InsightGrowPlant>> _loadGrowPlantsReadOnly() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(solagrowStorageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final plants = <InsightGrowPlant>[];
      for (final item in decoded) {
        final parsed = InsightGrowPlant.fromJson(item);
        if (parsed != null) {
          plants.add(parsed);
        }
      }
      plants.sort((a, b) => b.latestActivityAt.compareTo(a.latestActivityAt));
      return plants;
    } catch (_) {
      return const [];
    }
  }

  /// Pembacaan defensif read-only `solaharvest_records` per item.
  Future<List<InsightHarvestEntry>> _loadHarvestEntriesReadOnly() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(solaharvestStorageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final entries = <InsightHarvestEntry>[];
      for (final item in decoded) {
        final parsed = InsightHarvestEntry.fromJson(item);
        if (parsed != null) {
          entries.add(parsed);
        }
      }
      entries.sort((a, b) => b.harvestDate.compareTo(a.harvestDate));
      return entries;
    } catch (_) {
      return const [];
    }
  }

  List<CultivationActivityItem> _buildActivityLog({
    required List<InsightGrowPlant> growPlants,
    required List<InsightHarvestEntry> harvestEntries,
    required List<SoilAnalysisRecord> soilAnalyses,
    required List<CareRecord> careRecords,
    required List<SpacePlanRecord> manualSpacePlans,
    required List<GardenPlanRecord> aiGardenPlans,
    required List<SeedAnalysisRecord> seedAnalyses,
    required List<WeatherHistoryEntry> climateHistory,
  }) {
    final items = <CultivationActivityItem>[];

    // 1. SOLAGROW
    for (var pIdx = 0; pIdx < growPlants.length; pIdx++) {
      final plant = growPlants[pIdx];
      if (plant.history.isEmpty) {
        items.add(
          CultivationActivityItem(
            id: 'grow_init_${pIdx}_${plant.plantingDate.microsecondsSinceEpoch}',
            module: CultivationActivityModule.solagrow,
            title: 'SOLAGROW • ${plant.name}',
            subtitle: plant.note.isNotEmpty
                ? plant.note
                : 'Tinggi tercatat ${plant.currentHeightCm.toStringAsFixed(1)} cm',
            timestamp: plant.plantingDate,
            badgeLabel: '${plant.currentHeightCm.toStringAsFixed(1)} cm',
          ),
        );
      } else {
        for (var hIdx = 0; hIdx < plant.history.length; hIdx++) {
          final point = plant.history[hIdx];
          items.add(
            CultivationActivityItem(
              id: 'grow_${pIdx}_${hIdx}_${point.recordedAt.microsecondsSinceEpoch}',
              module: CultivationActivityModule.solagrow,
              title:
                  'SOLAGROW • ${plant.name} (${point.newHeightCm.toStringAsFixed(1)} cm)',
              subtitle: point.note.isNotEmpty
                  ? point.note
                  : 'Pembaruan tinggi dari ${point.previousHeightCm.toStringAsFixed(1)} cm',
              timestamp: point.recordedAt,
              badgeLabel: '${point.newHeightCm.toStringAsFixed(1)} cm',
            ),
          );
        }
      }
    }

    // 2. SOLAHARVEST (mempertahankan nama tanaman bebas)
    for (var i = 0; i < harvestEntries.length; i++) {
      final entry = harvestEntries[i];
      items.add(
        CultivationActivityItem(
          id: 'harvest_${i}_${entry.harvestDate.microsecondsSinceEpoch}',
          module: CultivationActivityModule.solaharvest,
          title:
              'SOLAHARVEST • Panen ${entry.plantName} (${entry.weightKg.toStringAsFixed(1)} kg)',
          subtitle: entry.note.isNotEmpty
              ? entry.note
              : 'Pencatatan hasil panen',
          timestamp: entry.harvestDate,
          badgeLabel: '${entry.weightKg.toStringAsFixed(1)} kg',
        ),
      );
    }

    // 3. SOLASOIL (menjaga skor null sebagai Belum Dapat Dinilai)
    for (final soil in soilAnalyses) {
      final statusBadge = DashboardSnapshot.formatSoilStatus(soil);
      final phText = soil.input.soilPh != null
          ? 'pH ${soil.input.soilPh!.toStringAsFixed(1)}'
          : 'pH belum diisi';
      final texText = soil.input.soilTexture?.label ?? 'Tekstur belum diisi';
      items.add(
        CultivationActivityItem(
          id: 'soil_${soil.id}',
          module: CultivationActivityModule.solasoil,
          title: 'SOLASOIL • ${soil.cropId.displayName}',
          subtitle: '$phText • $texText',
          timestamp: soil.analyzedAt,
          badgeLabel: statusBadge,
        ),
      );
    }

    // 4. SOLACARE (memakai confidenceLevel kualitatif / analysisStatus, tanpa % buatan)
    for (final care in careRecords) {
      final detected = care.analysisResult?.detectedPlantType?.trim();
      final plantLabel = (detected != null && detected.isNotEmpty)
          ? detected
          : care.plantType;
      final subtitle = care.analysisResult != null
          ? care.analysisResult!.conditionName
          : care.analysisStatus;
      items.add(
        CultivationActivityItem(
          id: 'care_${care.id}',
          module: CultivationActivityModule.solacare,
          title: 'SOLACARE • $plantLabel',
          subtitle: subtitle,
          timestamp: care.createdAt,
          badgeLabel: DashboardSnapshot.formatCareStatus(care),
        ),
      );
    }

    // 5. SOLASPACE Manual
    for (final plan in manualSpacePlans) {
      final capacity = plan.result?.estimatedPlantCapacity;
      final capText = capacity != null ? ' • $capacity tanaman' : '';
      items.add(
        CultivationActivityItem(
          id: 'space_manual_${plan.id}',
          module: CultivationActivityModule.solaspaceManual,
          title: 'SOLASPACE • ${plan.title}',
          subtitle:
              '${plan.cropId.displayName} • ${plan.method.displayName}$capText',
          timestamp: plan.updatedAt ?? plan.createdAt,
          badgeLabel: plan.lifecycleStatus.displayName,
        ),
      );
    }

    // 6. SOLASPACE AI Garden (dipisahkan dari SOLASPACE Manual)
    for (final garden in aiGardenPlans) {
      final systemName = garden.result?.recommendedSystem.name;
      items.add(
        CultivationActivityItem(
          id: 'space_ai_${garden.id}',
          module: CultivationActivityModule.solaspaceAiGarden,
          title: 'SOLASPACE AI • ${garden.title}',
          subtitle: (systemName != null && systemName.isNotEmpty)
              ? systemName
              : garden.analysisStatus,
          timestamp: garden.createdAt,
          badgeLabel: garden.analysisStatus,
        ),
      );
    }

    // 7. SOLACLIMATE (riwayat observasi aktual terakhir, tanpa simulasi)
    for (var i = 0; i < climateHistory.length; i++) {
      final entry = climateHistory[i];
      items.add(
        CultivationActivityItem(
          id: 'climate_${entry.dateKey}_$i',
          module: CultivationActivityModule.solaclimate,
          title: 'SOLACLIMATE • ${entry.locationLabel}',
          subtitle:
              '${entry.temperatureC.toStringAsFixed(1)}°C • ${entry.conditionLabel}',
          timestamp: entry.recordedAt,
          badgeLabel: '${entry.humidityPercent}% RH',
        ),
      );
    }

    // 8. SOLASEED (evaluasi visual benih & bibit, tanpa imagePath maupun klaim daya kecambah)
    for (final seed in seedAnalyses) {
      items.add(
        CultivationActivityItem(
          id: 'seed_${seed.id}',
          module: CultivationActivityModule.solaseed,
          title: 'SOLASEED • ${seed.plantType}',
          subtitle: seed.sampleType.displayName,
          timestamp: seed.createdAt,
          badgeLabel: DashboardSnapshot.formatSeedStatus(seed),
        ),
      );
    }

    items.sort((a, b) {
      final timeCompare = b.timestamp.compareTo(a.timestamp);
      if (timeCompare != 0) return timeCompare;
      return a.id.compareTo(b.id);
    });

    return items;
  }
}
