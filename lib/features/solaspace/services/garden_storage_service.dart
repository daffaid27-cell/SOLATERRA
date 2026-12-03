import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';

/// Layanan penyimpanan lokal terpisah untuk AI Smart Garden Planner (SOLASPACE).
///
/// - Key [SharedPreferences]: `solaspace_ai_garden_records`
/// - Direktori foto permanen: `solaspace_garden_images`
/// - Tidak pernah menyimpan Base64 gambar di [SharedPreferences].
/// - Sepenuhnya terisolasi dari `solaspace_plan_records` dan `solacare_records`.
class GardenStorageService {
  static const String storageKey = 'solaspace_ai_garden_records';
  static const String imageDirName = 'solaspace_garden_images';

  final Future<Directory> Function()? baseDirectoryProvider;

  const GardenStorageService({
    this.baseDirectoryProvider,
  });

  Future<Directory> _getImagesDirectory() async {
    final docsDir = baseDirectoryProvider != null
        ? await baseDirectoryProvider!()
        : await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final basePath = docsDir.path.endsWith(sep)
        ? docsDir.path.substring(0, docsDir.path.length - 1)
        : docsDir.path;
    final imagesDir = Directory('$basePath$sep$imageDirName');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  /// Menyalin foto lokasi dari [sourcePath] ke direktori permanen aplikasi.
  Future<String> saveImagePermanently(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw const FileSystemException('File foto lokasi tidak ditemukan.');
    }

    final imagesDir = await _getImagesDirectory();
    final extension = _extractExtension(sourcePath);
    final fileName =
        'solaspace_garden_${DateTime.now().microsecondsSinceEpoch}$extension';
    final destinationPath =
        '${imagesDir.path}${Platform.pathSeparator}$fileName';

    final copiedFile = await sourceFile.copy(destinationPath);
    if (!await copiedFile.exists()) {
      throw const FileSystemException(
        'Gagal memverifikasi foto lokasi di penyimpanan permanen.',
      );
    }
    return copiedFile.path;
  }

  String _extractExtension(String filePath) {
    final fileName = filePath.split(RegExp(r'[/\\]')).last;
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex <= 0 || dotIndex == fileName.length - 1) {
      return '.jpg';
    }
    final ext = fileName.substring(dotIndex).toLowerCase();
    return ext.length <= 6 ? ext : '.jpg';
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
  Future<void> saveRecords(List<GardenPlanRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final deduplicated = _deduplicateRecords(records);
    final encoded =
        jsonEncode(deduplicated.map((item) => item.toJson()).toList());
    await prefs.setString(storageKey, encoded);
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
    await saveRecords(updated);

    await _deleteLocalImageIfOwned(target.imagePath);
    return updated;
  }

  Future<void> _deleteLocalImageIfOwned(String imagePath) async {
    if (imagePath.isEmpty) return;
    try {
      final imagesDir = await _getImagesDirectory();
      final prefix = '${imagesDir.path}${Platform.pathSeparator}';
      if (!imagePath.startsWith(prefix)) return;

      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Abaikan kegagalan hapus file agar penghapusan riwayat tetap konsisten.
    }
  }
}
