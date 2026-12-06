import 'dart:typed_data';

/// Stub Web: path file lokal `dart:io` tidak tersedia di browser.
Future<Uint8List?> readLocalPhotoBytesIfExists(String path) async => null;

Uint8List? readLocalPhotoBytesIfExistsSync(String path) => null;

bool localPhotoFileExistsSync(String path) => false;

/// Stub Web: tidak menyalin file lokal di browser.
Future<String> copyPhotoToPermanentDir({
  required String sourcePath,
  required String folderName,
  required String prefix,
  Object? baseDirectory,
}) async =>
    '';

/// Stub Web: tidak menulis file `dart:io` di browser.
Future<String> writeBytesToPermanentDir({
  required Uint8List bytes,
  required String folderName,
  required String fileName,
  Object? baseDirectory,
}) async =>
    '';

/// Stub Web: penghapusan file lokal tidak berlaku di browser.
Future<void> deleteOwnedPhotoInDir({
  required String imagePath,
  required String folderName,
  Object? baseDirectory,
}) async {}

/// Stub Web: salinan ekspor folder `dart:io` tidak tersedia di browser.
Future<String> copyFileToExportDir({
  required String sourceImagePath,
  required String folderName,
  required String destFileName,
  Object? baseDirectory,
}) async =>
    '';
