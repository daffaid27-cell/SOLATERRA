import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_config.dart';

/// Exception terkontrol untuk kegagalan proses analisis foto benih SOLASEED.
class SeedAiException implements Exception {
  final String message;

  const SeedAiException(this.message);

  @override
  String toString() => message;
}

/// Klien HTTP untuk mengirim foto benih/bibit ke backend Worker `/seed-analyze`.
class SeedAiService {
  final String endpointUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  SeedAiService({
    String? endpointUrl,
    http.Client? client,
    this.timeout = SeedAiConfig.requestTimeout,
  })  : endpointUrl = (endpointUrl ?? SeedAiConfig.endpointUrl).trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Menganalisis foto benih/bibit secara otomatis dari path file lokal (mobile/test).
  /// [plantType] dan [sampleType] bersifat opsional karena backend mendeteksi otomatis.
  Future<SeedAnalysisResult> analyzeSeedImage({
    required String imagePath,
    String? plantType,
    SeedSampleType? sampleType,
  }) async {
    final file = await _validateImageFile(imagePath);
    final bytes = await _readImageBytes(file);
    return analyzeSeedBytes(
      bytes: Uint8List.fromList(bytes),
      fileName: imagePath,
      plantType: plantType,
      sampleType: sampleType,
    );
  }

  /// Menganalisis foto benih/bibit secara otomatis dari bytes (mendukung Android & Web).
  Future<SeedAnalysisResult> analyzeSeedBytes({
    required Uint8List bytes,
    required String fileName,
    String? plantType,
    SeedSampleType? sampleType,
  }) async {
    final uri = _validateEndpoint();
    if (bytes.isEmpty) {
      throw const SeedAiException('File foto kosong atau rusak.');
    }
    if (bytes.length > SeedAiConfig.maxImageBytes) {
      throw const SeedAiException(
        'Ukuran foto melebihi batas maksimal 4 MB. Pilih foto yang lebih kecil.',
      );
    }

    final bodyMap = <String, dynamic>{
      'mimeType': _resolveMimeType(fileName),
      'imageBase64': base64Encode(bytes),
      if (plantType != null && plantType.trim().isNotEmpty)
        'plantType': plantType.trim(),
      if (sampleType != null && sampleType != SeedSampleType.tidakPasti)
        'sampleType': sampleType.wireName,
    };

    final response = await _postRequest(uri, jsonEncode(bodyMap));
    return _parseResponse(response);
  }

  Uri _validateEndpoint() {
    if (endpointUrl.isEmpty) {
      throw const SeedAiException(
        'Endpoint layanan AI SOLASEED belum dikonfigurasi.',
      );
    }
    final uri = Uri.tryParse(endpointUrl);
    final isHttp =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttp || uri.host.isEmpty) {
      throw const SeedAiException(
        'Konfigurasi URL endpoint layanan SOLASEED tidak valid.',
      );
    }
    return uri;
  }

  Future<File> _validateImageFile(String imagePath) async {
    if (imagePath.trim().isEmpty) {
      throw const SeedAiException('Path file foto benih/bibit tidak valid.');
    }
    final file = File(imagePath);
    if (!await file.exists()) {
      throw const SeedAiException(
        'File foto benih/bibit tidak ditemukan di perangkat.',
      );
    }
    final fileSize = await file.length();
    if (fileSize <= 0) {
      throw const SeedAiException('File foto kosong atau rusak.');
    }
    if (fileSize > SeedAiConfig.maxImageBytes) {
      throw const SeedAiException(
        'Ukuran foto melebihi batas maksimal 4 MB. Pilih foto yang lebih kecil.',
      );
    }
    return file;
  }

  Future<List<int>> _readImageBytes(File file) async {
    try {
      return await file.readAsBytes();
    } on FileSystemException {
      throw const SeedAiException(
        'Gagal membaca file foto dari penyimpanan perangkat.',
      );
    }
  }

  String _resolveMimeType(String imagePath) {
    final lower = imagePath.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) {
      return 'image/heic';
    }
    return 'image/jpeg';
  }

  Future<http.Response> _postRequest(Uri uri, String payload) async {
    try {
      return await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: payload,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const SeedAiException(
        'Waktu tunggu ke layanan SOLASEED habis. Periksa koneksi Anda lalu coba lagi.',
      );
    } on SocketException {
      throw const SeedAiException(
        'Tidak ada koneksi internet. Analisis foto benih membutuhkan koneksi aktif.',
      );
    } on http.ClientException {
      throw const SeedAiException(
        'Gagal menghubungi server SOLASEED. Silakan coba lagi.',
      );
    }
  }

  SeedAnalysisResult _parseResponse(http.Response response) {
    final bodyText = response.body.trim();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = _extractErrorMessage(bodyText);
      throw SeedAiException(
        serverMessage ??
            'Layanan SOLASEED mengembalikan status HTTP ${response.statusCode}.',
      );
    }
    if (bodyText.isEmpty) {
      throw const SeedAiException('Server SOLASEED mengembalikan respons kosong.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(bodyText);
    } catch (_) {
      throw const SeedAiException(
        'Respons server SOLASEED bukan format JSON yang valid.',
      );
    }
    if (decoded is! Map) {
      throw const SeedAiException(
        'Struktur respons layanan SOLASEED tidak valid.',
      );
    }
    return SeedAnalysisResult.fromJson(Map<String, dynamic>.from(decoded));
  }

  String? _extractErrorMessage(String bodyText) {
    if (bodyText.isEmpty) return null;
    try {
      final decoded = jsonDecode(bodyText);
      if (decoded is Map && decoded['error'] is String) {
        final msg = (decoded['error'] as String).trim();
        return msg.isEmpty ? null : msg;
      }
    } catch (_) {
      // Abaikan jika bukan JSON.
    }
    return null;
  }
}
