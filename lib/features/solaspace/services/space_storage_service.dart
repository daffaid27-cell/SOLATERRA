import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';

/// Layanan penyimpanan lokal untuk riwayat rencana lahan SOLASPACE.
///
/// Menggunakan key [SharedPreferences] tersendiri (`solaspace_plan_records`)
/// agar sepenuhnya terisolasi dari penyimpanan SOLAGROW, SOLAHARVEST,
/// dan SOLACARE.
class SpaceStorageService {
  static const String _storageKey = 'solaspace_plan_records';

  const SpaceStorageService();

  /// Memuat seluruh catatan [SpacePlanRecord] yang tersimpan secara lokal.
  ///
  /// Parsing dilakukan secara defensif per item sehingga satu entri rusak atau
  /// bukan Map valid akan dilewati tanpa menghapus seluruh riwayat valid lainnya.
  Future<List<SpacePlanRecord>> loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_storageKey);
    if (rawJson == null || rawJson.isEmpty) {
      return [];
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      return [];
    }

    if (decoded is! List) return [];

    final seenIds = <String>{};
    final records = <SpacePlanRecord>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(item);
        final rawId = map['id'];
        if (rawId == null || rawId.toString().trim().isEmpty) continue;
        final parsed = SpacePlanRecord.fromJson(map);
        if (parsed.id.trim().isEmpty) continue;
        if (seenIds.add(parsed.id)) {
          records.add(parsed);
        }
      } catch (_) {
        // Lewati item rusak agar record valid lainnya tetap dimuat.
        continue;
      }
    }
    return records;
  }

  /// Menghapus record ber-ID kosong/spasi serta ID duplikat sambil
  /// mempertahankan kemunculan pertama, nilai ID asli, dan urutan relatif.
  List<SpacePlanRecord> _deduplicateRecords(List<SpacePlanRecord> records) {
    final seenIds = <String>{};
    final deduplicated = <SpacePlanRecord>[];
    for (final record in records) {
      if (record.id.trim().isEmpty) continue;
      if (seenIds.add(record.id)) {
        deduplicated.add(record);
      }
    }
    return deduplicated;
  }

  /// Memuat hanya rencana berstatus [SpacePlanLifecycleStatus.active]
  /// yang sudah terdeduplikasi.
  Future<List<SpacePlanRecord>> loadActiveRecords() async {
    final records = await loadRecords();
    return records.where((record) => record.isActivePlan).toList();
  }

  /// Memuat rencana arsip/historis ([SpacePlanLifecycleStatus.completed] dan
  /// [SpacePlanLifecycleStatus.archived]) yang sudah terdeduplikasi.
  Future<List<SpacePlanRecord>> loadArchivedRecords() async {
    final records = await loadRecords();
    return records.where((record) => !record.isActivePlan).toList();
  }

  /// Menyimpan daftar [SpacePlanRecord] ke [SharedPreferences] setelah
  /// memastikan tidak ada ID kosong maupun ID duplikat.
  Future<void> saveRecords(
    List<SpacePlanRecord> records, {
    Iterable<String> deletedIds = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final deduplicated = _deduplicateRecords(records);
    final encoded =
        jsonEncode(deduplicated.map((item) => item.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
    await CloudSyncService.instance.notifyLocalChange(
      localKey: _storageKey,
      deletedClientIds: deletedIds,
    );
  }

  /// Menyimpan atau memperbarui [record] berdasarkan `id`:
  /// - Menolak `record.id` kosong atau hanya spasi dengan [ArgumentError].
  /// - Jika `id` sudah ada, mengganti record lama di posisinya.
  /// - Jika `id` belum ada, menyisipkan di indeks teratas.
  /// - Membersihkan seluruh duplikasi ID historis secara menyeluruh sambil
  ///   mempertahankan urutan relatif record valid yang tidak diperbarui.
  Future<List<SpacePlanRecord>> upsertRecord(SpacePlanRecord record) async {
    if (record.id.trim().isEmpty) {
      throw ArgumentError.value(
        record.id,
        'record.id',
        'ID rencana tidak boleh kosong atau hanya berisi spasi.',
      );
    }

    final records = await loadRecords();
    final updated = <SpacePlanRecord>[];
    var replaced = false;

    for (final existing in records) {
      if (existing.id == record.id) {
        if (!replaced) {
          updated.add(record);
          replaced = true;
        }
      } else {
        updated.add(existing);
      }
    }

    if (!replaced) {
      updated.insert(0, record);
    }

    final deduplicated = _deduplicateRecords(updated);
    await saveRecords(deduplicated);
    return deduplicated;
  }

  /// Menambahkan satu [SpacePlanRecord] baru di urutan teratas lalu menyimpan,
  /// sekaligus mencegah duplikasi ID melalui [upsertRecord].
  Future<List<SpacePlanRecord>> addRecord(SpacePlanRecord record) {
    return upsertRecord(record);
  }

  /// Memperbarui status siklus hidup rencana berdasarkan [id] tanpa menghapus
  /// `economicsInput` maupun `economicsResult`.
  ///
  /// - Selalu memperbarui `updatedAt`.
  /// - Saat berubah menjadi [SpacePlanLifecycleStatus.archived] pertama kali,
  ///   mengisi `archivedAt` dengan timestamp saat itu.
  /// - Saat record sudah [SpacePlanLifecycleStatus.archived] dan diarsipkan
  ///   kembali, mempertahankan `archivedAt` sebelumnya secara idempoten.
  /// - Menghapus `archivedAt` (`null`) saat status menjadi
  ///   [SpacePlanLifecycleStatus.active] atau [SpacePlanLifecycleStatus.completed].
  Future<List<SpacePlanRecord>> updateLifecycleStatus(
    String id,
    SpacePlanLifecycleStatus status, {
    DateTime? changedAt,
  }) async {
    final records = await loadRecords();
    final timestamp = changedAt ?? DateTime.now();
    var changed = false;

    final updated = records.map((record) {
      if (record.id != id) return record;
      changed = true;
      final DateTime? nextArchivedAt;
      if (status == SpacePlanLifecycleStatus.archived) {
        nextArchivedAt =
            record.lifecycleStatus == SpacePlanLifecycleStatus.archived
                ? (record.archivedAt ?? timestamp)
                : timestamp;
      } else {
        nextArchivedAt = null;
      }
      return record.copyWith(
        lifecycleStatus: status,
        updatedAt: timestamp,
        archivedAt: nextArchivedAt,
        clearArchivedAt: status != SpacePlanLifecycleStatus.archived,
      );
    }).toList();

    if (!changed) return records;
    await saveRecords(updated);
    return updated;
  }

  /// Menghapus catatan rencana berdasarkan [id].
  Future<List<SpacePlanRecord>> deleteRecord(String id) async {
    final records = await loadRecords();
    final updated = records.where((item) => item.id != id).toList();
    if (updated.length == records.length) return records;

    await saveRecords(updated, deletedIds: [id]);
    return updated;
  }
}
