import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';

/// Penyimpanan riwayat analisis SOLASEED pada SharedPreferences (`solaseed_records_v1`).
class SeedStorageService {
  static const String storageKey = 'solaseed_records_v1';
  static const int maxStoredRecords = 30;

  final Future<SharedPreferences> Function() _prefsProvider;

  const SeedStorageService({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  Future<List<SeedAnalysisRecord>> loadRecords() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final records = <SeedAnalysisRecord>[];
      for (final item in decoded) {
        final parsed = SeedAnalysisRecord.fromJson(item);
        if (parsed != null) {
          records.add(parsed);
        }
      }
      records.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return records.take(maxStoredRecords).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<List<SeedAnalysisRecord>> saveRecords(
    List<SeedAnalysisRecord> records,
  ) async {
    final sorted = List<SeedAnalysisRecord>.from(records)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final bounded = sorted.take(maxStoredRecords).toList(growable: false);

    final prefs = await _prefsProvider();
    await prefs.setString(
      storageKey,
      jsonEncode(bounded.map((r) => r.toJson()).toList()),
    );
    return bounded;
  }

  Future<List<SeedAnalysisRecord>> upsertRecord(
    SeedAnalysisRecord record,
  ) async {
    final existing = await loadRecords();
    final updated = existing.where((r) => r.id != record.id).toList()
      ..insert(0, record);
    return saveRecords(updated);
  }

  Future<List<SeedAnalysisRecord>> deleteRecord(String id) async {
    final existing = await loadRecords();
    final updated = existing.where((r) => r.id != id).toList();
    return saveRecords(updated);
  }
}
