import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

String _stableLegacyHash(String input) {
  var hash = 0x811c9dc5;
  for (final code in input.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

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

/// Hasil analisis AI untuk satu entri **Smart Photo Journal** pada SOLAGROW.
class SolagrowAiJournalAnalysis {
  final bool isPhotoSufficient;
  final String visualCondition;
  final String growthObservation;
  final String plantPartsObservation;
  final String stressOrIssueIndication;
  final String comparisonWithPrevious;
  final List<String> careRecommendations;
  final String growthStatus; // 'baik' | 'perlu_perhatian' | 'tidak_dapat_dinilai'
  final String confidenceLevel; // 'tinggi' | 'sedang' | 'rendah'
  final List<String> limitations;
  final String disclaimer;

  const SolagrowAiJournalAnalysis({
    required this.isPhotoSufficient,
    required this.visualCondition,
    required this.growthObservation,
    required this.plantPartsObservation,
    required this.stressOrIssueIndication,
    required this.comparisonWithPrevious,
    required this.careRecommendations,
    required this.growthStatus,
    required this.confidenceLevel,
    required this.limitations,
    required this.disclaimer,
  });

  String get growthStatusLabel {
    switch (growthStatus) {
      case 'baik':
        return 'Kondisi Baik';
      case 'perlu_perhatian':
        return 'Perlu Perhatian';
      default:
        return 'Belum Dapat Dinilai';
    }
  }

  Map<String, dynamic> toJson() => {
        'isPhotoSufficient': isPhotoSufficient,
        'visualCondition': visualCondition,
        'growthObservation': growthObservation,
        'plantPartsObservation': plantPartsObservation,
        'stressOrIssueIndication': stressOrIssueIndication,
        'comparisonWithPrevious': comparisonWithPrevious,
        'careRecommendations': careRecommendations,
        'growthStatus': growthStatus,
        'confidenceLevel': confidenceLevel,
        'limitations': limitations,
        'disclaimer': disclaimer,
      };

  factory SolagrowAiJournalAnalysis.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return SolagrowAiJournalAnalysis(
      isPhotoSufficient: json['isPhotoSufficient'] != false,
      visualCondition: json['visualCondition']?.toString() ?? '',
      growthObservation: json['growthObservation']?.toString() ?? '',
      plantPartsObservation: json['plantPartsObservation']?.toString() ?? '',
      stressOrIssueIndication:
          json['stressOrIssueIndication']?.toString() ?? '',
      comparisonWithPrevious: json['comparisonWithPrevious']?.toString() ?? '',
      careRecommendations: parseList(json['careRecommendations']),
      growthStatus: json['growthStatus']?.toString() ?? 'baik',
      confidenceLevel: json['confidenceLevel']?.toString() ?? 'sedang',
      limitations: parseList(json['limitations']),
      disclaimer: json['disclaimer']?.toString() ?? '',
    );
  }
}

/// Satu entri foto harian pada **Smart Photo Journal** SOLAGROW.
class SolagrowPhotoJournalEntry {
  static int _seq = 0;

  final String id;
  final DateTime recordedAt;
  final String localImagePath;
  final String? cloudPhotoPath;
  final String optionalNote;
  final SolagrowAiJournalAnalysis? aiAnalysis;

  const SolagrowPhotoJournalEntry({
    required this.id,
    required this.recordedAt,
    this.localImagePath = '',
    this.cloudPhotoPath,
    this.optionalNote = '',
    this.aiAnalysis,
  });

  static String generateId() {
    _seq++;
    return 'grow_journal_${DateTime.now().microsecondsSinceEpoch}_$_seq';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recordedAt': recordedAt.toIso8601String(),
        if (localImagePath.isNotEmpty) 'localImagePath': localImagePath,
        if (cloudPhotoPath != null && cloudPhotoPath!.isNotEmpty)
          'cloudPhotoPath': cloudPhotoPath,
        if (optionalNote.isNotEmpty) 'optionalNote': optionalNote,
        if (aiAnalysis != null) 'aiAnalysis': aiAnalysis!.toJson(),
      };

  factory SolagrowPhotoJournalEntry.fromJson(Map<String, dynamic> json) {
    final rawAi = json['aiAnalysis'];
    return SolagrowPhotoJournalEntry(
      id: (json['id'] ?? '').toString().trim().isNotEmpty
          ? json['id'].toString().trim()
          : generateId(),
      recordedAt:
          DateTime.tryParse(json['recordedAt']?.toString() ?? '') ??
          DateTime.now(),
      localImagePath: json['localImagePath']?.toString() ?? '',
      cloudPhotoPath: json['cloudPhotoPath']?.toString(),
      optionalNote: json['optionalNote']?.toString() ?? '',
      aiAnalysis: rawAi is Map
          ? SolagrowAiJournalAnalysis.fromJson(
              rawAi.map((k, v) => MapEntry(k.toString(), v)),
            )
          : null,
    );
  }
}

/// Model tanaman yang dipantau pada SOLAGROW (`solagrow_records`).
///
/// Memiliki [id] persisten yang stabil meskipun nama tanaman, komoditas, atau
/// tanggal tanam diubah, serta tetap kompatibel dengan data lama tanpa `id`.
class SolagrowPlantRecord {
  static int _idSeq = 0;

  final String id;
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
  final List<SolagrowPhotoJournalEntry> photoJournal;

  const SolagrowPlantRecord({
    this.id = '',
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
    this.photoJournal = const [],
  });

  static String generateId() {
    _idSeq++;
    return 'grow_${DateTime.now().microsecondsSinceEpoch}_$_idSeq';
  }

  /// Menghasilkan ID migrasi deterministik untuk data lama yang belum memiliki `id`.
  static String legacyMigrationId({
    required String name,
    required SpaceCropId cropId,
    required DateTime plantingDate,
    int duplicateIndex = 1,
  }) {
    final seed =
        '${cropId.name}|${plantingDate.toIso8601String()}|${name.trim().toLowerCase()}';
    final base = 'legacy_grow_${_stableLegacyHash(seed)}';
    return duplicateIndex <= 1 ? base : '${base}_$duplicateIndex';
  }

  String get effectiveId => id.trim().isNotEmpty
      ? id.trim()
      : legacyMigrationId(
          name: name,
          cropId: cropId,
          plantingDate: plantingDate,
        );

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
    String? id,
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
    List<SolagrowPhotoJournalEntry>? photoJournal,
  }) {
    return SolagrowPlantRecord(
      id: id ?? this.id,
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
      photoJournal: photoJournal ?? this.photoJournal,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.trim().isNotEmpty) 'id': id.trim(),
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
      if (photoJournal.isNotEmpty)
        'photoJournal': photoJournal.map((e) => e.toJson()).toList(),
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

    final rawJournal = json['photoJournal'];
    final journalList = <SolagrowPhotoJournalEntry>[];
    if (rawJournal is List) {
      for (final item in rawJournal) {
        if (item is Map) {
          journalList.add(
            SolagrowPhotoJournalEntry.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
    }

    final rawInterval = (json['wateringIntervalDays'] as num?)?.toInt() ?? 1;

    return SolagrowPlantRecord(
      id: (json['id'] ?? '').toString().trim(),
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
      photoJournal: journalList,
    );
  }
}

/// Catatan panen yang kompatibel penuh dengan key `solaharvest_records`
/// serta memiliki [id] persisten yang stabil.
class SolagrowHarvestRecord {
  static int _idSeq = 0;

  final String id;
  final String plantName;
  final SpaceCropId cropId;
  final DateTime harvestDate;
  final double weight;
  final String note;
  final String? planId;

  const SolagrowHarvestRecord({
    this.id = '',
    required this.plantName,
    required this.cropId,
    required this.harvestDate,
    required this.weight,
    required this.note,
    this.planId,
  });

  static String generateId() {
    _idSeq++;
    return 'harvest_${DateTime.now().microsecondsSinceEpoch}_$_idSeq';
  }

  static String legacyMigrationId({
    required String plantName,
    required DateTime harvestDate,
    required double weight,
    int duplicateIndex = 1,
  }) {
    final seed =
        '${plantName.trim().toLowerCase()}|${harvestDate.toIso8601String()}|${weight.toStringAsFixed(3)}';
    final base = 'legacy_harvest_${_stableLegacyHash(seed)}';
    return duplicateIndex <= 1 ? base : '${base}_$duplicateIndex';
  }

  String get effectiveId => id.trim().isNotEmpty
      ? id.trim()
      : legacyMigrationId(
          plantName: plantName,
          harvestDate: harvestDate,
          weight: weight,
        );

  SolagrowHarvestRecord copyWith({
    String? id,
    String? plantName,
    SpaceCropId? cropId,
    DateTime? harvestDate,
    double? weight,
    String? note,
    String? planId,
  }) {
    return SolagrowHarvestRecord(
      id: id ?? this.id,
      plantName: plantName ?? this.plantName,
      cropId: cropId ?? this.cropId,
      harvestDate: harvestDate ?? this.harvestDate,
      weight: weight ?? this.weight,
      note: note ?? this.note,
      planId: planId ?? this.planId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.trim().isNotEmpty) 'id': id.trim(),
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
      id: (json['id'] ?? '').toString().trim(),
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
/// `solaharvest_records` dengan migrasi ID deterministik dan sinkronisasi aman.
class SolagrowStorageService {
  static const String growKey = 'solagrow_records';
  static const String harvestKey = 'solaharvest_records';

  const SolagrowStorageService();

  /// Menetapkan ID migrasi deterministik jika record lama belum memiliki `id`
  /// agar data tetap kompatibel tanpa menduplikasi data saat edit/sync.
  List<SolagrowPlantRecord> ensurePlantIds(
    List<SolagrowPlantRecord> input, {
    bool assignNewIds = false,
  }) {
    final seen = <String>{};
    final legacyCounts = <String, int>{};
    return input.map((record) {
      var id = record.id.trim();
      if (id.isEmpty) {
        if (assignNewIds) {
          id = SolagrowPlantRecord.generateId();
        } else {
          final base = SolagrowPlantRecord.legacyMigrationId(
            name: record.name,
            cropId: record.cropId,
            plantingDate: record.plantingDate,
          );
          final count = (legacyCounts[base] ?? 0) + 1;
          legacyCounts[base] = count;
          id = SolagrowPlantRecord.legacyMigrationId(
            name: record.name,
            cropId: record.cropId,
            plantingDate: record.plantingDate,
            duplicateIndex: count,
          );
        }
      }
      while (!seen.add(id)) {
        id = SolagrowPlantRecord.generateId();
      }
      return id == record.id ? record : record.copyWith(id: id);
    }).toList();
  }

  List<SolagrowHarvestRecord> ensureHarvestIds(
    List<SolagrowHarvestRecord> input, {
    bool assignNewIds = false,
  }) {
    final seen = <String>{};
    final legacyCounts = <String, int>{};
    return input.map((record) {
      var id = record.id.trim();
      if (id.isEmpty) {
        if (assignNewIds) {
          id = SolagrowHarvestRecord.generateId();
        } else {
          final base = SolagrowHarvestRecord.legacyMigrationId(
            plantName: record.plantName,
            harvestDate: record.harvestDate,
            weight: record.weight,
          );
          final count = (legacyCounts[base] ?? 0) + 1;
          legacyCounts[base] = count;
          id = SolagrowHarvestRecord.legacyMigrationId(
            plantName: record.plantName,
            harvestDate: record.harvestDate,
            weight: record.weight,
            duplicateIndex: count,
          );
        }
      }
      while (!seen.add(id)) {
        id = SolagrowHarvestRecord.generateId();
      }
      return id == record.id ? record : record.copyWith(id: id);
    }).toList();
  }

  Future<List<SolagrowPlantRecord>> loadPlants() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(growKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final out = <SolagrowPlantRecord>[];
      var needsIdMigration = false;
      for (final item in decoded) {
        if (item is Map) {
          final map = item is Map<String, dynamic>
              ? item
              : item.map((k, v) => MapEntry(k.toString(), v));
          final parsed = SolagrowPlantRecord.fromJson(map);
          if (parsed.id.trim().isEmpty) needsIdMigration = true;
          out.add(parsed);
        }
      }
      final normalized = ensurePlantIds(out);
      if (needsIdMigration && normalized.isNotEmpty) {
        await prefs.setString(
          growKey,
          jsonEncode(normalized.map((e) => e.toJson()).toList()),
        );
      }
      return normalized;
    } catch (_) {
      return [];
    }
  }

  Future<void> savePlants(
    List<SolagrowPlantRecord> records, {
    Iterable<String> deletedIds = const [],
  }) async {
    final normalized = ensurePlantIds(records, assignNewIds: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      growKey,
      jsonEncode(normalized.map((e) => e.toJson()).toList()),
    );
    await CloudSyncService.instance.notifyLocalChange(
      localKey: growKey,
      deletedClientIds: deletedIds,
    );
  }

  Future<List<SolagrowHarvestRecord>> loadHarvests() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(harvestKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final out = <SolagrowHarvestRecord>[];
      var needsIdMigration = false;
      for (final item in decoded) {
        if (item is Map) {
          final map = item is Map<String, dynamic>
              ? item
              : item.map((k, v) => MapEntry(k.toString(), v));
          final parsed = SolagrowHarvestRecord.fromJson(map);
          if (parsed.id.trim().isEmpty) needsIdMigration = true;
          out.add(parsed);
        }
      }
      final normalized = ensureHarvestIds(out);
      if (needsIdMigration && normalized.isNotEmpty) {
        await prefs.setString(
          harvestKey,
          jsonEncode(normalized.map((e) => e.toJson()).toList()),
        );
      }
      return normalized;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHarvests(
    List<SolagrowHarvestRecord> records, {
    Iterable<String> deletedIds = const [],
  }) async {
    final normalized = ensureHarvestIds(records, assignNewIds: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      harvestKey,
      jsonEncode(normalized.map((e) => e.toJson()).toList()),
    );
    await CloudSyncService.instance.notifyLocalChange(
      localKey: harvestKey,
      deletedClientIds: deletedIds,
    );
  }
}
