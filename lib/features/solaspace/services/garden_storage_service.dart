import 'dart:convert';
import 'dart:io' show Directory;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';

/// Layanan penyimpanan lokal terpisah untuk AI Smart Garden Planner (SOLASPACE).
///
/// - Key [SharedPreferences]: `solaspace_ai_garden_records`
/// - Direktori foto permanen (non-Web): `solaspace_garden_images`
/// - Tidak pernah menyimpan Base64 gambar di [SharedPreferences].
/// - Sepenuhnya terisolasi dari `solaspace_plan_records` dan `solacare_records`.
class GardenStorageService {
  static const String storageKey = 'solaspace_ai_garden_records';
  static const String imageDirName = 'solaspace_garden_images';

  final Future<Directory> Function()? baseDirectoryProvider;

  const GardenStorageService({
    this.baseDirectoryProvider,
  });

  /// Menyalin foto lokasi dari [sourcePath] ke direktori permanen aplikasi pada platform non-Web.
  /// Pada Flutter Web mengembalikan string kosong tanpa memakai `dart:io File`.
  Future<String> saveImagePermanently(String sourcePath) async {
    if (kIsWeb || sourcePath.trim().isEmpty) return '';
    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    return copyPhotoToPermanentDir(
      sourcePath: sourcePath,
      folderName: imageDirName,
      prefix: 'solaspace_garden',
      baseDirectory: baseDir,
    );
  }

  /// Menyimpan bytes foto (mis. hasil kompresi) ke direktori permanen non-Web.
  /// Pada Flutter Web mengembalikan string kosong.
  Future<String> saveImageBytesPermanently(
    Uint8List bytes, {
    String fileName = 'photo.jpg',
  }) async {
    if (kIsWeb || bytes.isEmpty) return '';
    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    return writeBytesToPermanentDir(
      bytes: bytes,
      folderName: imageDirName,
      fileName: 'solaspace_garden_${DateTime.now().microsecondsSinceEpoch}.jpg',
      baseDirectory: baseDir,
    );
  }

  /// Memuat seluruh riwayat [GardenPlanRecord] dengan parsing defensif per item
  /// dan deduplikasi ID.
  Future<List<GardenPlanRecord>> loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(storageKey);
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
    final records = <GardenPlanRecord>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(item);
        final rawId = map['id'];
        if (rawId == null || rawId.toString().trim().isEmpty) continue;
        final parsed = GardenPlanRecord.fromJson(map);
        if (parsed.id.trim().isEmpty) continue;
        if (seenIds.add(parsed.id)) {
          records.add(parsed);
        }
      } catch (_) {
        // Lewati entri rusak agar riwayat valid lain tetap terjaga.
        continue;
      }
    }
    return records;
  }

  List<GardenPlanRecord> _deduplicateRecords(List<GardenPlanRecord> records) {
    final seenIds = <String>{};
    final result = <GardenPlanRecord>[];
    for (final record in records) {
      if (record.id.trim().isEmpty) continue;
      if (seenIds.add(record.id)) {
        result.add(record);
      }
    }
    return result;
  }

  /// Menyimpan daftar [GardenPlanRecord] ke [SharedPreferences].
  Future<void> saveRecords(
    List<GardenPlanRecord> records, {
    List<({String clientId, List<String> cloudPhotoPaths})> deletedItems =
        const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final deduplicated = _deduplicateRecords(records);
    final encoded =
        jsonEncode(deduplicated.map((item) => item.toJson()).toList());
    await prefs.setString(storageKey, encoded);
    await CloudSyncService.instance.notifyLocalChange(
      localKey: storageKey,
      deletedItems: deletedItems,
    );
  }

  /// Menambahkan satu [GardenPlanRecord] baru di urutan teratas lalu menyimpan.
  Future<List<GardenPlanRecord>> addRecord(GardenPlanRecord record) async {
    final records = await loadRecords();
    final updated = _deduplicateRecords([record, ...records]);
    await saveRecords(updated);
    return updated;
  }

  /// Memperbarui record berdasarkan [GardenPlanRecord.id].
  Future<List<GardenPlanRecord>> updateRecord(
    GardenPlanRecord updatedRecord,
  ) async {
    final records = await loadRecords();
    final targetIndex =
        records.indexWhere((item) => item.id == updatedRecord.id);
    if (targetIndex == -1) return records;

    final updated = [...records];
    updated[targetIndex] = updatedRecord;
    await saveRecords(updated);
    return updated;
  }

  /// Menghapus record berdasarkan [id] beserta file foto lokal jika dimiliki
  /// oleh direktori `solaspace_garden_images`.
  Future<List<GardenPlanRecord>> deleteRecord(String id) async {
    final records = await loadRecords();
    final targetIndex = records.indexWhere((item) => item.id == id);
    if (targetIndex == -1) return records;

    final target = records[targetIndex];
    final updated = [...records]..removeAt(targetIndex);
    await saveRecords(
      updated,
      deletedItems: [
        (
          clientId: target.id,
          cloudPhotoPaths: [
            if (target.cloudPhotoPath != null &&
                target.cloudPhotoPath!.isNotEmpty)
              target.cloudPhotoPath!,
          ],
        ),
      ],
    );

    await _deleteLocalImageIfOwned(target.imagePath);
    await GardenVisualizationStorageService(
      baseDirectoryProvider: baseDirectoryProvider,
    ).deleteByGardenRecordId(id);
    return updated;
  }

  Future<void> _deleteLocalImageIfOwned(String imagePath) async {
    if (kIsWeb || imagePath.trim().isEmpty) return;
    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    await deleteOwnedPhotoInDir(
      imagePath: imagePath,
      folderName: imageDirName,
      baseDirectory: baseDir,
    );
  }
}
