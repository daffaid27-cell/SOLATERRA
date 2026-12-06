import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';

/// Layanan penyimpanan lokal riwayat analisis tanah SOLASOIL.
///
/// Menggunakan key terisolasi [storageKey] pada [SharedPreferences] sehingga
/// tidak pernah mengubah atau menghapus data milik modul lain.
class SoilStorageService {
  static const String storageKey = 'solasoil_analyses_v1';
  static Future<void>? _inFlightWrite;

  final Future<SharedPreferences> Function() _prefsProvider;

  const SoilStorageService({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static int _compareDesc(SoilAnalysisRecord a, SoilAnalysisRecord b) {
    final timeCompare = b.analyzedAt.compareTo(a.analyzedAt);
    if (timeCompare != 0) return timeCompare;
    return b.id.compareTo(a.id);
  }

  Future<T> _runSerializedWrite<T>(Future<T> Function() action) async {
    while (_inFlightWrite != null) {
      await _inFlightWrite;
    }
    final completer = Completer<void>();
    _inFlightWrite = completer.future;
    try {
      return await action();
    } finally {
      if (identical(_inFlightWrite, completer.future)) {
        _inFlightWrite = null;
      }
      completer.complete();
    }
  }

  /// Memuat seluruh rekaman analisis tanah yang valid, terurut dari terbaru.
  ///
  /// Menangani JSON rusak secara defensif dengan mengembalikan daftar kosong
  /// tanpa menghapus key atau melempar exception.
  Future<List<SoilAnalysisRecord>> loadRecords() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return const [];
      }

      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }

      final records = <SoilAnalysisRecord>[];
      for (final item in decoded) {
        final parsed = SoilAnalysisRecord.fromJson(item);
        if (parsed != null) {
          records.add(parsed);
        }
      }

      records.sort(_compareDesc);
      return records;
    } catch (_) {
      return const [];
    }
  }

  /// Menyimpan [record] baru (atau memperbarui bila [record.id] sudah ada)
  /// secara terserialisasi agar penulisan bersamaan tidak saling menimpa.
  Future<List<SoilAnalysisRecord>> saveRecord(SoilAnalysisRecord record) {
    return _runSerializedWrite(() async {
      final existing = await loadRecords();
      final updated = existing.where((e) => e.id != record.id).toList()
        ..add(record)
        ..sort(_compareDesc);

      final prefs = await _prefsProvider();
      await prefs.setString(
        storageKey,
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
      await CloudSyncService.instance.notifyLocalChange(localKey: storageKey);
      return updated;
    });
  }

  /// Menghapus satu rekaman analisis berdasarkan [id] dan mengembalikan
  /// daftar riwayat terbaru.
  Future<List<SoilAnalysisRecord>> deleteRecord(String id) {
    return _runSerializedWrite(() async {
      final existing = await loadRecords();
      final removed = existing.where((e) => e.id == id).toList();
      final updated = existing.where((e) => e.id != id).toList()
        ..sort(_compareDesc);

      final prefs = await _prefsProvider();
      await prefs.setString(
        storageKey,
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
      await CloudSyncService.instance.notifyLocalChange(
        localKey: storageKey,
        deletedItems: removed
            .map(
              (r) => (
                clientId: r.id,
                cloudPhotoPaths: <String>[
                  if (r.cloudPhotoPath != null && r.cloudPhotoPath!.isNotEmpty)
                    r.cloudPhotoPath!,
                ],
              ),
            )
            .toList(),
      );
      return updated;
    });
  }

  /// Menyalin foto lokal ke direktori permanen aplikasi pada platform mobile.
  /// Mengembalikan string kosong pada Flutter Web agar base64 tidak pernah
  /// disimpan ke SharedPreferences.
  Future<String> saveImagePermanently(String sourcePath) async {
    if (kIsWeb || sourcePath.trim().isEmpty) return '';
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return '';
      final docsDir = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${docsDir.path}/solasoil_images');
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }
      final dotIdx = sourcePath.lastIndexOf('.');
      final ext = (dotIdx >= 0 && dotIdx > sourcePath.lastIndexOf(Platform.pathSeparator))
          ? sourcePath.substring(dotIdx)
          : '.jpg';
      final destPath =
          '${imagesDir.path}/solasoil_${DateTime.now().microsecondsSinceEpoch}$ext';
      final copied = await source.copy(destPath);
      return await copied.exists() ? copied.path : '';
    } catch (_) {
      return '';
    }
  }

  /// Menghapus seluruh riwayat SOLASOIL saja tanpa menyentuh data modul lain.
  Future<void> clearHistory() {
    return _runSerializedWrite(() async {
      final existing = await loadRecords();
      final prefs = await _prefsProvider();
      await prefs.setString(storageKey, '[]');
      await CloudSyncService.instance.notifyLocalChange(
        localKey: storageKey,
        deletedItems: existing
            .map(
              (r) => (
                clientId: r.id,
                cloudPhotoPaths: <String>[
                  if (r.cloudPhotoPath != null && r.cloudPhotoPath!.isNotEmpty)
                    r.cloudPhotoPath!,
                ],
              ),
            )
            .toList(),
      );
    });
  }
}
