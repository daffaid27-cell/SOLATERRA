
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';

/// Dilempar saat foto tidak dapat dipakai (kosong / tetap melebihi batas ukuran).
class PhotoTooLargeException implements Exception {
  final String message;

  const PhotoTooLargeException(this.message);

  @override
  String toString() => message;
}

String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

class _CompressArgs {
  final Uint8List bytes;
  final int maxBytes;

  const _CompressArgs(this.bytes, this.maxBytes);
}

Uint8List _compressEntry(_CompressArgs args) =>
    PhotoSizeGuard.compressBytes(args.bytes, maxBytes: args.maxBytes);

/// Menerapkan batas ukuran foto (4 MB) pada seluruh platform. Foto asli pengguna
/// tidak pernah diubah; hasil kompresi hanya berupa bytes baru di memori.
class PhotoSizeGuard {
  static const int maxBytes = 4 * 1024 * 1024;

  static const List<int> _dimensions = [2560, 2048, 1600, 1280, 1024];
  static const List<int> _qualities = [88, 80, 72, 64];

  static Future<CrossPlatformPickedPhoto> preparePicked(
    CrossPlatformPickedPhoto photo, {
    int maxBytes = PhotoSizeGuard.maxBytes,
  }) async {
    if (photo.bytes.isEmpty) {
      throw const PhotoTooLargeException(
        'File foto kosong atau tidak dapat dibaca.',
      );
    }
    if (photo.bytes.length <= maxBytes) {
      return photo;
    }

    final Uint8List compressed;
    if (kIsWeb) {
      compressed = compressBytes(photo.bytes, maxBytes: maxBytes);
    } else {
      compressed = await compute(
        _compressEntry,
        _CompressArgs(photo.bytes, maxBytes),
      );
    }

    final name = photo.fileName.trim();
    final dot = name.lastIndexOf('.');
    final base = name.isEmpty
        ? 'photo'
        : (dot > 0 ? name.substring(0, dot) : name);
    return CrossPlatformPickedPhoto(
      bytes: compressed,
      fileName: '$base.jpg',
      localPath: photo.localPath,
      wasCompressed: true,
      originalSizeBytes: photo.bytes.length,
    );
  }

  /// Kompres [bytes] menjadi JPEG <= [maxBytes]. Melempar [PhotoTooLargeException]
  /// jika format tidak dapat didekode atau hasil tetap terlalu besar.
  static Uint8List compressBytes(
    Uint8List bytes, {
    int maxBytes = PhotoSizeGuard.maxBytes,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw PhotoTooLargeException(
        'Foto berukuran ${_formatMb(bytes.length)} MB melebihi batas 4 MB dan '
        'formatnya tidak dapat dikompres otomatis. Gunakan foto JPEG, PNG, '
        'atau WebP yang lebih kecil.',
      );
    }
    final oriented = img.bakeOrientation(decoded);
    final longest =
        oriented.width > oriented.height ? oriented.width : oriented.height;

    int? lastSize;
    for (final dim in _dimensions) {
      img.Image candidate = oriented;
      if (longest > dim) {
        candidate = oriented.width >= oriented.height
            ? img.copyResize(oriented, width: dim)
            : img.copyResize(oriented, height: dim);
      }
      for (final q in _qualities) {
        final out = Uint8List.fromList(img.encodeJpg(candidate, quality: q));
        lastSize = out.length;
        if (out.length <= maxBytes) {
          return out;
        }
      }
    }

    throw PhotoTooLargeException(
      'Foto tetap melebihi batas 4 MB setelah dikompres '
      '(${_formatMb(lastSize ?? bytes.length)} MB). '
      'Pilih foto dengan resolusi lebih kecil.',
    );
  }
}
