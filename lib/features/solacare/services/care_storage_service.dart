import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';

/// Layanan penyimpanan lokal untuk fitur SOLACARE.
///
/// Menyalin foto ke direktori dokumen permanen pada platform non-Web (Android/iOS/Desktop),
/// tetap aman pada Flutter Web tanpa `dart:io File`, dan menyimpan daftar [CareRecord].
class CareStorageService {
  static const String _storageKey = 'solacare_records';
  static const String _imageDirName = 'solacare_images';

  /// Menyalin foto dari [sourcePath] ke direktori permanen aplikasi pada platform non-Web.
  /// Pada Flutter Web mengembalikan string kosong karena penyimpanan permanen dikelola oleh Supabase Storage.
  Future<String> saveImagePermanently(String sourcePath) async {
    if (kIsWeb || sourcePath.trim().isEmpty) return '';
    return copyPhotoToPermanentDir(
      sourcePath: sourcePath,
      folderName: _imageDirName,
      prefix: 'solacare',
    );
  }

  /// Menyimpan bytes foto (mis. hasil kompresi) ke direktori permanen non-Web.
  /// Pada Flutter Web mengembalikan string kosong.
  Future<String> saveImageBytesPermanently(
    Uint8List bytes, {
    String fileName = 'photo.jpg',
  }) async {
    if (kIsWeb || bytes.isEmpty) return '';
    return writeBytesToPermanentDir(
      bytes: bytes,
      folderName: _imageDirName,
      fileName: 'solacare_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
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
  Future<void> saveRecords(
    List<CareRecord> records, {
    List<({String clientId, List<String> cloudPhotoPaths})> deletedItems =
        const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((item) => item.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
    await CloudSyncService.instance.notifyLocalChange(
      localKey: _storageKey,
      deletedItems: deletedItems,
    );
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
    return updated;
  }

  Future<void> _deleteLocalImageIfOwned(String imagePath) async {
    if (kIsWeb || imagePath.trim().isEmpty) return;
    await deleteOwnedPhotoInDir(
      imagePath: imagePath,
      folderName: _imageDirName,
    );
  }
}
