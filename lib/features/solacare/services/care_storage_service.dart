import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solacare/models/care_record.dart';

/// Layanan penyimpanan lokal untuk fitur SOLACARE.
///
/// Menyalin foto dari lokasi cache sementara ke direktori dokumen permanen
/// aplikasi dan menyimpan daftar [CareRecord] di [SharedPreferences].
class CareStorageService {
  static const String _storageKey = 'solacare_records';
  static const String _imageDirName = 'solacare_images';

  /// Mengambil (dan membuat jika belum ada) direktori permanen foto SOLACARE.
  Future<Directory> _getImagesDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final basePath = docsDir.path.endsWith(sep)
        ? docsDir.path.substring(0, docsDir.path.length - 1)
        : docsDir.path;
    final imagesDir = Directory('$basePath$sep$_imageDirName');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  /// Menyalin foto dari [sourcePath] ke direktori permanen aplikasi.
  ///
  /// Mengembalikan path file permanen yang telah diverifikasi keberadaannya.
  Future<String> saveImagePermanently(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw const FileSystemException('File foto sumber tidak ditemukan.');
    }

    final imagesDir = await _getImagesDirectory();
    final extension = _extractExtension(sourcePath);
    final fileName = 'solacare_${DateTime.now().microsecondsSinceEpoch}$extension';
    final destinationPath =
        '${imagesDir.path}${Platform.pathSeparator}$fileName';

    final copiedFile = await sourceFile.copy(destinationPath);
    if (!await copiedFile.exists()) {
      throw const FileSystemException(
        'Gagal memverifikasi file foto di penyimpanan permanen.',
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

  /// Memuat seluruh catatan SOLACARE yang tersimpan di [SharedPreferences].
  Future<List<CareRecord>> loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_storageKey);
    if (rawJson == null || rawJson.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return [];

      return decoded
          .whereType<Map>()
          .map((item) => CareRecord.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Menyimpan daftar [CareRecord] ke [SharedPreferences].
  Future<void> saveRecords(List<CareRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((item) => item.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  /// Menambahkan satu [CareRecord] baru di urutan teratas lalu menyimpannya.
  Future<List<CareRecord>> addRecord(CareRecord record) async {
    final records = await loadRecords();
    final updated = [record, ...records];
    await saveRecords(updated);
    return updated;
  }

  /// Memperbarui catatan yang sudah ada berdasarkan [CareRecord.id].
  ///
  /// Jika [updatedRecord.id] tidak ditemukan, daftar catatan dikembalikan apa
  /// adanya tanpa menambahkan catatan baru.
  Future<List<CareRecord>> updateRecord(CareRecord updatedRecord) async {
    final records = await loadRecords();
    final targetIndex =
        records.indexWhere((item) => item.id == updatedRecord.id);
    if (targetIndex == -1) return records;

    final updated = [...records];
    updated[targetIndex] = updatedRecord;
    await saveRecords(updated);
    return updated;
  }

  /// Menghapus catatan berdasarkan [id] beserta file fotonya jika berada di
  /// direktori penyimpanan SOLACARE.
  Future<List<CareRecord>> deleteRecord(String id) async {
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
      // Abaikan kegagalan hapus file agar penghapusan catatan tetap konsisten.
    }
  }
}
