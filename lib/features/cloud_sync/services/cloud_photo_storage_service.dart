import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/services/supabase_config.dart';

/// Kontrak penyimpanan foto privat lintas perangkat agar dapat dijalankan oleh
/// Supabase Storage produksi maupun fake in-memory saat pengujian otomatis.
abstract class CloudPhotoGateway {
  bool get isAvailable;

  Future<String?> uploadPrivatePhoto({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  });

  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  });

  Future<Uint8List?> downloadPrivatePhotoBytes(String storagePath);

  Future<void> deletePrivatePhoto(String storagePath);
}

/// Layanan penyimpanan foto privat ke Supabase Storage (`solaterra-photos`).
///
/// Seluruh file disimpan pada path `{userId}/{module}/{recordId}.{ext}` yang
/// dijaga oleh kebijakan RLS `storage.objects` sehingga hanya pemilik akun
/// yang dapat membaca, mengunggah, atau menghapus fotonya sendiri.
class CloudPhotoStorageService implements CloudPhotoGateway {
  static const CloudPhotoStorageService instance = CloudPhotoStorageService();
  static const int maxPhotoBytes = 4 * 1024 * 1024;

  static final Map<String, ({String url, DateTime expiresAt})> _signedUrlCache =
      {};

  const CloudPhotoStorageService();

  @override
  bool get isAvailable => SupabaseConfig.isInitialized;

  /// Menghasilkan fingerprint deterministik dari byte foto agar foto yang
  /// identik tidak diunggah ulang secara berulang-ulang.
  static String computePhotoFingerprint(Uint8List bytes) {
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return '${bytes.length}_${hash.toRadixString(16).padLeft(8, '0')}';
  }

  static void clearSignedUrlCache() => _signedUrlCache.clear();

  @override
  Future<String?> uploadPrivatePhoto({
    required String userId,
    required String moduleName,
    required String recordId,
    required Uint8List bytes,
    String fileName = 'photo.jpg',
  }) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || userId.trim().isEmpty || bytes.isEmpty) {
      return null;
    }
    if (bytes.length > maxPhotoBytes) {
      throw const FormatException(
        'Ukuran foto melebihi batas 4 MB untuk penyimpanan cloud.',
      );
    }

    final ext = _extractExt(fileName);
    final mime = _resolveMime(ext);
    final safeModule = moduleName.replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    final safeId = recordId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final storagePath = '$userId/$safeModule/$safeId.$ext';

    await client.storage.from(SupabaseConfig.photoBucketName).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: mime,
            upsert: true,
          ),
        );

    _signedUrlCache.remove(storagePath);
    return storagePath;
  }

  /// Membuat signed URL privat berjangka pendek (default 1 jam) dengan cache
  /// memori agar tampilan riwayat tidak berulang kali memanggil Storage API.
  @override
  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  }) async {
    final cleanPath = storagePath.trim();
    if (cleanPath.isEmpty) return null;

    final cached = _signedUrlCache[cleanPath];
    if (cached != null &&
        DateTime.now().isBefore(
          cached.expiresAt.subtract(const Duration(seconds: 60)),
        )) {
      return cached.url;
    }

    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;
    try {
      final url = await client.storage
          .from(SupabaseConfig.photoBucketName)
          .createSignedUrl(cleanPath, expiresInSeconds);
      _signedUrlCache[cleanPath] = (
        url: url,
        expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
      );
      return url;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> downloadPrivatePhotoBytes(String storagePath) async {
    final cleanPath = storagePath.trim();
    if (cleanPath.isEmpty) return null;
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;
    try {
      final bytes = await client.storage
          .from(SupabaseConfig.photoBucketName)
          .download(cleanPath);
      return bytes.isNotEmpty ? bytes : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deletePrivatePhoto(String storagePath) async {
    final cleanPath = storagePath.trim();
    if (cleanPath.isEmpty) return;
    _signedUrlCache.remove(cleanPath);
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    try {
      await client.storage
          .from(SupabaseConfig.photoBucketName)
          .remove([cleanPath]);
    } catch (e) {
      if (e is StorageException && e.statusCode == '404') {
        return;
      }
      rethrow;
    }
  }

  String _extractExt(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'png';
    if (lower.endsWith('.webp')) return 'webp';
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'heic';
    return 'jpg';
  }

  String _resolveMime(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }
}
