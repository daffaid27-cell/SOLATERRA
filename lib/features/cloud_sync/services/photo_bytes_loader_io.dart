import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Membaca byte file foto lokal secara aman pada platform non-Web (Android/iOS/Desktop).
Future<Uint8List?> readLocalPhotoBytesIfExists(String path) async {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  try {
    final file = File(trimmed);
    if (!await file.exists()) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

bool localPhotoFileExistsSync(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return false;
  try {
    return File(trimmed).existsSync();
  } catch (_) {
    return false;
  }
}

Uint8List? readLocalPhotoBytesIfExistsSync(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  try {
    final file = File(trimmed);
    if (!file.existsSync()) return null;
    return file.readAsBytesSync();
  } catch (_) {
    return null;
  }
}

Future<Directory> _resolveSubDir(
  String folderName,
  Object? baseDirectory,
) async {
  final Directory docsDir = baseDirectory is Directory
      ? baseDirectory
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

String _extractPhotoExtension(String filePath) {
  final fileName = filePath.split(RegExp(r'[/\\]')).last;
  final dotIndex = fileName.lastIndexOf('.');
  if (dotIndex <= 0 || dotIndex == fileName.length - 1) {
    return '.jpg';
  }
  final ext = fileName.substring(dotIndex).toLowerCase();
  return ext.length <= 6 ? ext : '.jpg';
}

/// Menyalin file foto sumber ke folder permanen aplikasi pada platform non-Web.
Future<String> copyPhotoToPermanentDir({
  required String sourcePath,
  required String folderName,
  required String prefix,
  Object? baseDirectory,
}) async {
  final sourceFile = File(sourcePath);
  if (!await sourceFile.exists()) {
    throw const FileSystemException('File foto sumber tidak ditemukan.');
  }

  final dir = await _resolveSubDir(folderName, baseDirectory);
  final extension = _extractPhotoExtension(sourcePath);
  final fileName = '${prefix}_${DateTime.now().microsecondsSinceEpoch}$extension';
  final destinationPath = '${dir.path}${Platform.pathSeparator}$fileName';

  final copiedFile = await sourceFile.copy(destinationPath);
  if (!await copiedFile.exists()) {
    throw const FileSystemException(
      'Gagal memverifikasi file foto di penyimpanan permanen.',
    );
  }
  return copiedFile.path;
}

/// Menyimpan bytes gambar ke folder permanen aplikasi pada platform non-Web.
Future<String> writeBytesToPermanentDir({
  required Uint8List bytes,
  required String folderName,
  required String fileName,
  Object? baseDirectory,
}) async {
  if (bytes.isEmpty) {
    throw const FileSystemException('Data gambar kosong.');
  }
  final dir = await _resolveSubDir(folderName, baseDirectory);
  final path = '${dir.path}${Platform.pathSeparator}$fileName';
  final file = File(path);
  await file.writeAsBytes(bytes, flush: true);
  if (!await file.exists()) {
    throw const FileSystemException(
      'Gagal memverifikasi file gambar di penyimpanan lokal.',
    );
  }
  return file.path;
}

/// Menghapus file lokal hanya jika berada di bawah subdirektori [folderName].
Future<void> deleteOwnedPhotoInDir({
  required String imagePath,
  required String folderName,
  Object? baseDirectory,
}) async {
  if (imagePath.trim().isEmpty) return;
  try {
    final dir = await _resolveSubDir(folderName, baseDirectory);
    final prefix = '${dir.path}${Platform.pathSeparator}';
    if (!imagePath.startsWith(prefix)) return;
    final file = File(imagePath);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

/// Menyalin file ke folder ekspor pengguna pada platform non-Web.
Future<String> copyFileToExportDir({
  required String sourceImagePath,
  required String folderName,
  required String destFileName,
  Object? baseDirectory,
}) async {
  final src = File(sourceImagePath);
  if (!await src.exists()) {
    throw const FileSystemException(
      'File gambar visualisasi tidak ditemukan untuk disimpan.',
    );
  }
  final exportDir = await _resolveSubDir(folderName, baseDirectory);
  final destPath = '${exportDir.path}${Platform.pathSeparator}$destFileName';
  final copied = await src.copy(destPath);
  return copied.path;
}
