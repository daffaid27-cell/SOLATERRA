import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Entri catatan pertumbuhan tinggi tanaman pada SOLAGROW.
///
/// Format JSON mempertahankan 100% kompatibilitas dengan `GrowthEntry` lama.
class SolagrowGrowthEntry {
  final DateTime recordedAt;
  final double previousHeight;
  final double newHeight;
  final String note;

  const SolagrowGrowthEntry({
    required this.recordedAt,
    required this.previousHeight,
    required this.newHeight,
    required this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'recordedAt': recordedAt.toIso8601String(),
      'previousHeight': previousHeight,
      'newHeight': newHeight,
      'note': note,
    };
  }

  factory SolagrowGrowthEntry.fromJson(Map<String, dynamic> json) {
    return SolagrowGrowthEntry(
      recordedAt:
          DateTime.tryParse(json['recordedAt']?.toString() ?? '') ??
          DateTime.now(),
      previousHeight: (json['previousHeight'] as num?)?.toDouble() ?? 0.0,
      newHeight: (json['newHeight'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString() ?? '',
    );
  }
}

/// Model tanaman yang dipantau pada SOLAGROW (`solagrow_records`).
///
/// Mempertahankan seluruh field lama (`name`, `plantingDate`, `height`, `note`,
/// `history`) dan menambahkan penghubung opsional (`cropId`, `planId`,
/// `planTitle`, `wateringIntervalDays`, `lastWateredAt`) tanpa merusak data lama.
class SolagrowPlantRecord {
  final String name;
  final SpaceCropId cropId;
  final DateTime plantingDate;
  final double height;
  final String note;
  final List<SolagrowGrowthEntry> history;
  final String? planId;
  final String? planTitle;
  final int wateringIntervalDays;
  final DateTime? lastWateredAt;

  const SolagrowPlantRecord({
    required this.name,
    required this.cropId,
    required this.plantingDate,
    required this.height,
    required this.note,
    required this.history,
    this.planId,
    this.planTitle,
    this.wateringIntervalDays = 1,
    this.lastWateredAt,
  });

  int get ageDays {
    final diff = DateTime.now().difference(plantingDate).inDays;
    return diff < 0 ? 0 : diff;
  }

  SolaterraCropProfile get cropProfile => SolaterraCropCatalog.byId(cropId);

  bool get isWateringDueToday {
    if (lastWateredAt == null) return true;
    final daysSince = DateTime.now().difference(lastWateredAt!).inDays;
    return daysSince >= wateringIntervalDays;
  }

  SolagrowPlantRecord copyWith({
    String? name,
    SpaceCropId? cropId,
    DateTime? plantingDate,
    double? height,
    String? note,
    List<SolagrowGrowthEntry>? history,
    String? planId,
    bool clearPlan = false,
    String? planTitle,
    int? wateringIntervalDays,
    DateTime? lastWateredAt,
  }) {
    return SolagrowPlantRecord(
      name: name ?? this.name,
      cropId: cropId ?? this.cropId,
      plantingDate: plantingDate ?? this.plantingDate,
      height: height ?? this.height,
      note: note ?? this.note,
      history: history ?? this.history,
      planId: clearPlan ? null : (planId ?? this.planId),
      planTitle: clearPlan ? null : (planTitle ?? this.planTitle),
      wateringIntervalDays: wateringIntervalDays ?? this.wateringIntervalDays,
      lastWateredAt: lastWateredAt ?? this.lastWateredAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'cropId': cropId.name,
      'plantingDate': plantingDate.toIso8601String(),
      'height': height,
      'note': note,
      'history': history.map((e) => e.toJson()).toList(),
      if (planId != null && planId!.isNotEmpty) 'planId': planId,
      if (planTitle != null && planTitle!.isNotEmpty) 'planTitle': planTitle,
      'wateringIntervalDays': wateringIntervalDays,
      if (lastWateredAt != null)
        'lastWateredAt': lastWateredAt!.toIso8601String(),
    };
  }

  factory SolagrowPlantRecord.fromJson(Map<String, dynamic> json) {
    final rawName = json['name']?.toString().trim() ?? 'Cabai Merah Besar';
    final resolvedCropId = SolaterraCropCatalog.resolveCropId(
      json['cropId']?.toString() ?? rawName,
    );
    final rawHistory = json['history'];
    final historyList = <SolagrowGrowthEntry>[];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map<String, dynamic>) {
          historyList.add(SolagrowGrowthEntry.fromJson(item));
        } else if (item is Map) {
          historyList.add(
            SolagrowGrowthEntry.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
    }

    final rawInterval = (json['wateringIntervalDays'] as num?)?.toInt() ?? 1;

    return SolagrowPlantRecord(
      name: rawName,
      cropId: resolvedCropId,
      plantingDate:
          DateTime.tryParse(json['plantingDate']?.toString() ?? '') ??
          DateTime.now(),
      height: (json['height'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString() ?? '',
      history: historyList,
      planId: json['planId']?.toString(),
      planTitle: json['planTitle']?.toString(),
      wateringIntervalDays: rawInterval < 1 ? 1 : rawInterval,
      lastWateredAt: json['lastWateredAt'] != null
          ? DateTime.tryParse(json['lastWateredAt'].toString())
          : null,
    );
  }
}

/// Catatan panen yang kompatibel penuh dengan key `solaharvest_records`.
class SolagrowHarvestRecord {
  final String plantName;
  final SpaceCropId cropId;
  final DateTime harvestDate;
  final double weight;
  final String note;
  final String? planId;

  const SolagrowHarvestRecord({
    required this.plantName,
    required this.cropId,
    required this.harvestDate,
    required this.weight,
    required this.note,
    this.planId,
  });

  Map<String, dynamic> toJson() {
    return {
      'plantName': plantName,
      'cropId': cropId.name,
      'harvestDate': harvestDate.toIso8601String(),
      'weight': weight,
      'note': note,
      if (planId != null && planId!.isNotEmpty) 'planId': planId,
    };
  }

  factory SolagrowHarvestRecord.fromJson(Map<String, dynamic> json) {
    final rawName = json['plantName']?.toString().trim() ?? 'Cabai Merah Besar';
    return SolagrowHarvestRecord(
      plantName: rawName,
      cropId: SolaterraCropCatalog.resolveCropId(
        json['cropId']?.toString() ?? rawName,
      ),
      harvestDate:
          DateTime.tryParse(json['harvestDate']?.toString() ?? '') ??
          DateTime.now(),
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString() ?? '',
      planId: json['planId']?.toString(),
    );
  }
}

/// Helper baca/tulis pada key penyimpanan asli `solagrow_records` dan
/// `solaharvest_records` tanpa menduplikasi storage.
class SolagrowStorageService {
  static const String growKey = 'solagrow_records';
  static const String harvestKey = 'solaharvest_records';

  const SolagrowStorageService();

  Future<List<SolagrowPlantRecord>> loadPlants() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(growKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final out = <SolagrowPlantRecord>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          out.add(SolagrowPlantRecord.fromJson(item));
        } else if (item is Map) {
          out.add(
            SolagrowPlantRecord.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> savePlants(List<SolagrowPlantRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      growKey,
      jsonEncode(records.map((e) => e.toJson()).toList()),
    );
    if (CloudSyncService.instance.isCloudReady) {
      unawaited(CloudSyncService.instance.pushLocalChanges());
    }
  }

  Future<List<SolagrowHarvestRecord>> loadHarvests() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(harvestKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final out = <SolagrowHarvestRecord>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          out.add(SolagrowHarvestRecord.fromJson(item));
        } else if (item is Map) {
          out.add(
            SolagrowHarvestRecord.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHarvests(List<SolagrowHarvestRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      harvestKey,
      jsonEncode(records.map((e) => e.toJson()).toList()),
    );
    if (CloudSyncService.instance.isCloudReady) {
      unawaited(CloudSyncService.instance.pushLocalChanges());
    }
  }
}
