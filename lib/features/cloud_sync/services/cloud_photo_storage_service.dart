import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/services/supabase_config.dart';

/// Layanan penyimpanan foto privat ke Supabase Storage (`solaterra-photos`).
///
/// Seluruh file disimpan pada path `{userId}/{module}/{recordId}.{ext}` yang
/// dijaga oleh kebijakan RLS `storage.objects` sehingga hanya pemilik akun
/// yang dapat membaca, mengunggah, atau menghapus fotonya sendiri.
class CloudPhotoStorageService {
  static const int maxPhotoBytes = 4 * 1024 * 1024;

  const CloudPhotoStorageService();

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

    return storagePath;
  }

  /// Membuat signed URL privat berjangka pendek (default 1 jam) untuk menampilkan foto.
  Future<String?> createSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = 3600,
  }) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || storagePath.trim().isEmpty) return null;
    try {
      return await client.storage
          .from(SupabaseConfig.photoBucketName)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (_) {
      return null;
    }
  }

  Future<void> deletePrivatePhoto(String storagePath) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || storagePath.trim().isEmpty) return;
    try {
      await client.storage
          .from(SupabaseConfig.photoBucketName)
          .remove([storagePath]);
    } catch (_) {
      // Abaikan bila file sudah tidak ada.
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
