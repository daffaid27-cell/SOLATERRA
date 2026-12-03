import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';

/// Layanan penyimpanan lokal terpisah untuk gambar hasil AI Garden Visualization
/// (Before–After), terhubung dengan ID `GardenPlanRecord`.
///
/// - Key [SharedPreferences]: `solaspace_ai_garden_visualizations`
/// - Folder permanen hasil edit: `solaspace_garden_visualizations`
/// - Folder simpanan ekspor pengguna: `solaspace_garden_exports`
/// - Tidak pernah menyimpan Base64 gambar di [SharedPreferences].
class GardenVisualizationStorageService {
  static const String storageKey = 'solaspace_ai_garden_visualizations';
  static const String visualizationDirName = 'solaspace_garden_visualizations';
  static const String exportDirName = 'solaspace_garden_exports';

  final Future<Directory> Function()? baseDirectoryProvider;

  const GardenVisualizationStorageService({
    this.baseDirectoryProvider,
  });

  Future<Directory> _getSubDirectory(String folderName) async {
    final docsDir = baseDirectoryProvider != null
        ? await baseDirectoryProvider!()
        : await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final basePath = docsDir.path.endsWith(sep)
        ? docsDir.path.substring(0, docsDir.path.length - 1)
        : docsDir.path;
    final dir = Directory('$basePath$sep$folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _extensionFromMime(String mimeType) {
    final lower = mimeType.trim().toLowerCase();
    if (lower.contains('jpeg') || lower.contains('jpg')) return '.jpg';
    if (lower.contains('webp')) return '.webp';
    return '.png';
  }

  /// Menyimpan bytes gambar hasil AI secara permanen ke folder terpisah
  /// `solaspace_garden_visualizations` yang terikat dengan [gardenRecordId].
  Future<String> saveVisualizationImageBytes({
    required String gardenRecordId,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) {
      throw const FileSystemException('Data gambar hasil visualisasi kosong.');
    }

    final dir = await _getSubDirectory(visualizationDirName);
    final safeId = gardenRecordId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final ext = _extensionFromMime(mimeType);
    final fileName =
        'viz_${safeId}_${DateTime.now().microsecondsSinceEpoch}$ext';
    final path = '${dir.path}${Platform.pathSeparator}$fileName';

    final file = File(path);
    await file.writeAsBytes(bytes, flush: true);
    if (!await file.exists()) {
      throw const FileSystemException(
        'Gagal memverifikasi file gambar visualisasi di penyimpanan lokal.',
      );
    }
    return file.path;
  }

  /// Menyalin gambar hasil visualisasi ke folder ekspor pengguna ketika user
  /// menekan tombol "Simpan Gambar".
  Future<String> saveUserExportCopy({
    required String sourceImagePath,
    required String gardenRecordId,
  }) async {
    final src = File(sourceImagePath);
    if (!await src.exists()) {
      throw const FileSystemException(
        'File gambar visualisasi tidak ditemukan untuk disimpan.',
      );
    }

    final exportDir = await _getSubDirectory(exportDirName);
    final safeId = gardenRecordId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final dotIdx = sourceImagePath.lastIndexOf('.');
    final ext = dotIdx > 0 && sourceImagePath.length - dotIdx <= 6
        ? sourceImagePath.substring(dotIdx).toLowerCase()
        : '.png';
    final destName =
        'solaterra_garden_after_${safeId}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final destPath = '${exportDir.path}${Platform.pathSeparator}$destName';
    final copied = await src.copy(destPath);
    return copied.path;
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

  Future<void> _saveAll(List<GardenVisualizationRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(storageKey, encoded);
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
  /// File gambar visualisasi lama milik record tersebut dibersihkan dengan aman.
  Future<GardenVisualizationRecord> upsertVisualization(
    GardenVisualizationRecord record,
  ) async {
    final all = await loadAll();
    String? oldPathToClean;
    final next = <GardenVisualizationRecord>[];

    for (final existing in all) {
      if (existing.gardenRecordId == record.gardenRecordId) {
        if (existing.afterImagePath != record.afterImagePath) {
          oldPathToClean = existing.afterImagePath;
        }
      } else {
        next.add(existing);
      }
    }
    next.insert(0, record);
    await _saveAll(next);

    if (oldPathToClean != null) {
      await _deleteOwnedVisualizationFile(oldPathToClean);
    }
    return record;
  }

  Future<void> deleteByGardenRecordId(String gardenRecordId) async {
    final all = await loadAll();
    final remaining = <GardenVisualizationRecord>[];
    final removedPaths = <String>[];

    for (final item in all) {
      if (item.gardenRecordId == gardenRecordId) {
        removedPaths.add(item.afterImagePath);
      } else {
        remaining.add(item);
      }
    }

    if (removedPaths.isEmpty) return;
    await _saveAll(remaining);
    for (final path in removedPaths) {
      await _deleteOwnedVisualizationFile(path);
    }
  }

  Future<void> _deleteOwnedVisualizationFile(String imagePath) async {
    if (imagePath.isEmpty) return;
    try {
      final dir = await _getSubDirectory(visualizationDirName);
      final prefix = '${dir.path}${Platform.pathSeparator}';
      if (!imagePath.startsWith(prefix)) return;
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
