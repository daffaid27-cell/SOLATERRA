import 'dart:convert';
import 'dart:io' show Directory;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';

/// Layanan penyimpanan lokal terpisah untuk gambar hasil AI Garden Visualization
/// (Before–After), terhubung dengan ID `GardenPlanRecord`.
///
/// - Key [SharedPreferences]: `solaspace_ai_garden_visualizations`
/// - Folder permanen hasil edit (non-Web): `solaspace_garden_visualizations`
/// - Folder simpanan ekspor pengguna (non-Web): `solaspace_garden_exports`
/// - Tidak pernah menyimpan Base64 gambar di [SharedPreferences].
class GardenVisualizationStorageService {
  static const String storageKey = 'solaspace_ai_garden_visualizations';
  static const String visualizationDirName = 'solaspace_garden_visualizations';
  static const String exportDirName = 'solaspace_garden_exports';

  final Future<Directory> Function()? baseDirectoryProvider;

  const GardenVisualizationStorageService({
    this.baseDirectoryProvider,
  });

  String _extensionFromMime(String mimeType) {
    final lower = mimeType.trim().toLowerCase();
    if (lower.contains('jpeg') || lower.contains('jpg')) return '.jpg';
    if (lower.contains('webp')) return '.webp';
    return '.png';
  }

  /// Menyimpan bytes gambar hasil AI ke folder terpisah `solaspace_garden_visualizations`
  /// pada platform non-Web. Pada Flutter Web mengembalikan string kosong tanpa `dart:io File`.
  Future<String> saveVisualizationImageBytes({
    required String gardenRecordId,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) {
      throw const FormatException('Data gambar hasil visualisasi kosong.');
    }
    if (kIsWeb) return '';

    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    final safeId = gardenRecordId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final ext = _extensionFromMime(mimeType);
    final fileName =
        'viz_${safeId}_${DateTime.now().microsecondsSinceEpoch}$ext';

    return writeBytesToPermanentDir(
      bytes: bytes,
      folderName: visualizationDirName,
      fileName: fileName,
      baseDirectory: baseDir,
    );
  }

  /// Menyalin gambar hasil visualisasi ke folder ekspor pengguna ketika user
  /// menekan tombol "Simpan Gambar" pada platform non-Web.
  Future<String> saveUserExportCopy({
    required String sourceImagePath,
    required String gardenRecordId,
    Uint8List? memoryBytes,
    String mimeType = 'image/png',
  }) async {
    final safeId = gardenRecordId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final dotIdx = sourceImagePath.lastIndexOf('.');
    final ext = dotIdx > 0 && sourceImagePath.length - dotIdx <= 6
        ? sourceImagePath.substring(dotIdx).toLowerCase()
        : _extensionFromMime(mimeType);
    final destName =
        'solaterra_garden_after_${safeId}_${DateTime.now().millisecondsSinceEpoch}$ext';

    if (kIsWeb) {
      return destName;
    }

    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    if (sourceImagePath.trim().isNotEmpty) {
      return copyFileToExportDir(
        sourceImagePath: sourceImagePath,
        folderName: exportDirName,
        destFileName: destName,
        baseDirectory: baseDir,
      );
    }
    if (memoryBytes != null && memoryBytes.isNotEmpty) {
      return writeBytesToPermanentDir(
        bytes: memoryBytes,
        folderName: exportDirName,
        fileName: destName,
        baseDirectory: baseDir,
      );
    }
    throw const FormatException(
      'Data gambar visualisasi tidak ditemukan untuk disimpan.',
    );
  }

  Future<List<GardenVisualizationRecord>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return [];

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return [];
    }
    if (decoded is! List) return [];

    final records = <GardenVisualizationRecord>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      try {
        final parsed =
            GardenVisualizationRecord.fromJson(Map<String, dynamic>.from(item));
        if (parsed.gardenRecordId.trim().isNotEmpty) {
          records.add(parsed);
        }
      } catch (_) {
        continue;
      }
    }
    return records;
  }

  Future<void> _saveAll(
    List<GardenVisualizationRecord> records, {
    List<({String clientId, List<String> cloudPhotoPaths})> deletedItems =
        const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(storageKey, encoded);
    await CloudSyncService.instance.notifyLocalChange(
      localKey: storageKey,
      deletedItems: deletedItems,
    );
  }

  /// Mengambil visualisasi tersimpan yang terhubung dengan [gardenRecordId]
  /// (tetap tersedia setelah aplikasi ditutup dan dibuka kembali).
  Future<GardenVisualizationRecord?> loadByGardenRecordId(
    String gardenRecordId,
  ) async {
    final all = await loadAll();
    for (final item in all) {
      if (item.gardenRecordId == gardenRecordId) {
        return item;
      }
    }
    return null;
  }

  /// Menyimpan atau mengganti visualisasi untuk [record.gardenRecordId].
  /// File gambar dan data cloud visualisasi lama milik record tersebut dibersihkan
  /// secara aman (dengan tombstone penghapusan agar tidak muncul kembali saat pull).
  Future<GardenVisualizationRecord> upsertVisualization(
    GardenVisualizationRecord record,
  ) async {
    final all = await loadAll();
    final oldPathsToClean = <String>[];
    final next = <GardenVisualizationRecord>[];
    final deletedItems = <({String clientId, List<String> cloudPhotoPaths})>[];
    final retainedCloudPaths = <String>{
      if (record.cloudBeforePhotoPath != null &&
          record.cloudBeforePhotoPath!.isNotEmpty)
        record.cloudBeforePhotoPath!,
      if (record.cloudAfterPhotoPath != null &&
          record.cloudAfterPhotoPath!.isNotEmpty)
        record.cloudAfterPhotoPath!,
    };

    for (final existing in all) {
      if (existing.gardenRecordId == record.gardenRecordId) {
        if (existing.afterImagePath != record.afterImagePath &&
            existing.afterImagePath.trim().isNotEmpty) {
          oldPathsToClean.add(existing.afterImagePath);
        }
        if (existing.id.trim().isNotEmpty && existing.id != record.id) {
          deletedItems.add((
            clientId: existing.id,
            cloudPhotoPaths: [
              if (existing.cloudBeforePhotoPath != null &&
                  existing.cloudBeforePhotoPath!.isNotEmpty &&
                  !retainedCloudPaths.contains(existing.cloudBeforePhotoPath))
                existing.cloudBeforePhotoPath!,
              if (existing.cloudAfterPhotoPath != null &&
                  existing.cloudAfterPhotoPath!.isNotEmpty &&
                  !retainedCloudPaths.contains(existing.cloudAfterPhotoPath))
                existing.cloudAfterPhotoPath!,
            ],
          ));
        }
      } else {
        next.add(existing);
      }
    }
    next.insert(0, record);
    await _saveAll(next, deletedItems: deletedItems);

    for (final oldPath in oldPathsToClean) {
      await _deleteOwnedVisualizationFile(oldPath);
    }
    return record;
  }

  Future<void> deleteByGardenRecordId(String gardenRecordId) async {
    final all = await loadAll();
    final remaining = <GardenVisualizationRecord>[];
    final removedPaths = <String>[];
    final deletedItems = <({String clientId, List<String> cloudPhotoPaths})>[];

    for (final item in all) {
      if (item.gardenRecordId == gardenRecordId) {
        removedPaths.add(item.afterImagePath);
        deletedItems.add((
          clientId: item.id,
          cloudPhotoPaths: [
            if (item.cloudBeforePhotoPath != null &&
                item.cloudBeforePhotoPath!.isNotEmpty)
              item.cloudBeforePhotoPath!,
            if (item.cloudAfterPhotoPath != null &&
                item.cloudAfterPhotoPath!.isNotEmpty)
              item.cloudAfterPhotoPath!,
          ],
        ));
      } else {
        remaining.add(item);
      }
    }

    if (deletedItems.isEmpty) return;
    await _saveAll(remaining, deletedItems: deletedItems);
    for (final path in removedPaths) {
      await _deleteOwnedVisualizationFile(path);
    }
  }

  Future<void> _deleteOwnedVisualizationFile(String imagePath) async {
    if (kIsWeb || imagePath.trim().isEmpty) return;
    final baseDir =
        baseDirectoryProvider != null ? await baseDirectoryProvider!() : null;
    await deleteOwnedPhotoInDir(
      imagePath: imagePath,
      folderName: visualizationDirName,
      baseDirectory: baseDir,
    );
  }
}
