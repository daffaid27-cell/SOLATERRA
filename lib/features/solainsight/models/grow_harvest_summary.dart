/// Titik pengukuran tinggi tanaman read-only yang dibaca dari `solagrow_records`.
///
/// Format sumber (`GrowthEntry` pada `main.dart`) tetap dipertahankan apa adanya.
class InsightGrowthPoint {
  final DateTime recordedAt;
  final double previousHeightCm;
  final double newHeightCm;
  final String note;

  const InsightGrowthPoint({
    required this.recordedAt,
    required this.previousHeightCm,
    required this.newHeightCm,
    this.note = '',
  });

  /// Parser defensif per item untuk satu entri `history` milik `PlantRecord`.
  static InsightGrowthPoint? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final recordedAt = DateTime.tryParse(
        (raw['recordedAt'] ?? '').toString().trim(),
      );
      final prev = (raw['previousHeight'] as num?)?.toDouble();
      final next = (raw['newHeight'] as num?)?.toDouble();
      if (recordedAt == null ||
          prev == null ||
          !prev.isFinite ||
          prev < 0 ||
          next == null ||
          !next.isFinite ||
          next < 0) {
        return null;
      }
      final note = (raw['note'] ?? '').toString().trim();
      return InsightGrowthPoint(
        recordedAt: recordedAt,
        previousHeightCm: prev,
        newHeightCm: next,
        note: note,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Representasi read-only satu tanaman terpantau dari `solagrow_records`.
class InsightGrowPlant {
  final String name;
  final DateTime plantingDate;
  final double currentHeightCm;
  final String note;
  final List<InsightGrowthPoint> history;

  const InsightGrowPlant({
    required this.name,
    required this.plantingDate,
    required this.currentHeightCm,
    this.note = '',
    this.history = const [],
  });

  /// Waktu aktivitas terakhir tanaman (pengukuran terbaru atau tanggal tanam).
  DateTime get latestActivityAt =>
      history.isEmpty ? plantingDate : history.last.recordedAt;

  /// Parser defensif per item untuk satu `PlantRecord` di `solagrow_records`.
  ///
  /// Jika satu entri di dalam `history` rusak, entri rusak dilewati tanpa
  /// membuang keseluruhan catatan tanaman yang valid.
  static InsightGrowPlant? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final name = (raw['name'] ?? '').toString().trim();
      final plantingDate = DateTime.tryParse(
        (raw['plantingDate'] ?? '').toString().trim(),
      );
      final height = (raw['height'] as num?)?.toDouble();

      if (name.isEmpty ||
          plantingDate == null ||
          height == null ||
          !height.isFinite ||
          height < 0) {
        return null;
      }

      final parsedHistory = <InsightGrowthPoint>[];
      final rawHistory = raw['history'];
      if (rawHistory is List) {
        for (final entry in rawHistory) {
          final point = InsightGrowthPoint.fromJson(entry);
          if (point != null) {
            parsedHistory.add(point);
          }
        }
      }
      parsedHistory.sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

      final note = (raw['note'] ?? '').toString().trim();
      return InsightGrowPlant(
        name: name,
        plantingDate: plantingDate,
        currentHeightCm: height,
        note: note,
        history: List<InsightGrowthPoint>.unmodifiable(parsedHistory),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Representasi read-only satu catatan panen dari `solaharvest_records`.
///
/// Mempertahankan [plantName] teks bebas pengguna tanpa membatasinya ke enum.
class InsightHarvestEntry {
  final String plantName;
  final DateTime harvestDate;
  final double weightKg;
  final String note;

  const InsightHarvestEntry({
    required this.plantName,
    required this.harvestDate,
    required this.weightKg,
    this.note = '',
  });

  /// Parser defensif per item untuk satu `HarvestRecord` di `solaharvest_records`.
  static InsightHarvestEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final plantName = (raw['plantName'] ?? '').toString().trim();
      final harvestDate = DateTime.tryParse(
        (raw['harvestDate'] ?? '').toString().trim(),
      );
      final weight = (raw['weight'] as num?)?.toDouble();

      if (plantName.isEmpty ||
          harvestDate == null ||
          weight == null ||
          !weight.isFinite ||
          weight < 0) {
        return null;
      }

      final note = (raw['note'] ?? '').toString().trim();
      return InsightHarvestEntry(
        plantName: plantName,
        harvestDate: harvestDate,
        weightKg: weight,
        note: note,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Agregasi total panen per nama tanaman (mendukung nama bebas dari pengguna).
class HarvestByPlantSummary {
  final String plantName;
  final double totalWeightKg;
  final int harvestCount;

  const HarvestByPlantSummary({
    required this.plantName,
    required this.totalWeightKg,
    required this.harvestCount,
  });
}

/// Ringkasan read-only gabungan dari SOLAGROW dan SOLAHARVEST.
class GrowHarvestSummary {
  final List<InsightGrowPlant> monitoredPlants;
  final List<InsightHarvestEntry> harvestEntries;
  final List<HarvestByPlantSummary> harvestByPlant;

  const GrowHarvestSummary({
    this.monitoredPlants = const [],
    this.harvestEntries = const [],
    this.harvestByPlant = const [],
  });

  int get monitoredPlantCount => monitoredPlants.length;

  /// Total seluruh entri pengukuran pertumbuhan pada `history` SOLAGROW.
  int get growthMeasurementCount =>
      monitoredPlants.fold(0, (sum, plant) => sum + plant.history.length);

  /// Total berat hasil panen (kg) dari seluruh catatan SOLAHARVEST yang valid.
  double get totalHarvestKg {
    final sum = harvestEntries.fold<double>(
      0.0,
      (acc, entry) => acc + entry.weightKg,
    );
    return double.parse(sum.toStringAsFixed(3));
  }

  int get harvestRecordCount => harvestEntries.length;

  /// Mengelompokkan hasil panen berdasarkan nama tanaman teks bebas secara
  /// case-insensitive sambil mempertahankan label asli pengguna.
  static List<HarvestByPlantSummary> aggregateHarvestByPlant(
    List<InsightHarvestEntry> entries,
  ) {
    final labels = <String, String>{};
    final weights = <String, double>{};
    final counts = <String, int>{};

    for (final entry in entries) {
      final trimmed = entry.plantName.trim();
      final key = trimmed.toLowerCase();
      if (key.isEmpty) continue;
      final existingLabel = labels[key];
      if (existingLabel == null ||
          (existingLabel == existingLabel.toLowerCase() &&
              trimmed != trimmed.toLowerCase())) {
        labels[key] = trimmed;
      }
      weights[key] = (weights[key] ?? 0.0) + entry.weightKg;
      counts[key] = (counts[key] ?? 0) + 1;
    }

    final summaries = <HarvestByPlantSummary>[
      for (final key in labels.keys)
        HarvestByPlantSummary(
          plantName: labels[key]!,
          totalWeightKg: double.parse((weights[key] ?? 0.0).toStringAsFixed(3)),
          harvestCount: counts[key] ?? 0,
        ),
    ];

    summaries.sort((a, b) {
      final weightCompare = b.totalWeightKg.compareTo(a.totalWeightKg);
      if (weightCompare != 0) return weightCompare;
      return a.plantName.toLowerCase().compareTo(b.plantName.toLowerCase());
    });

    return List<HarvestByPlantSummary>.unmodifiable(summaries);
  }
}
