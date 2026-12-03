import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:solaterra/features/solasoil/models/soil_photo_analysis_result.dart';
import 'package:solaterra/features/solasoil/services/soil_ai_config.dart';

class SoilAiException implements Exception {
  final String message;

  const SoilAiException(this.message);

  @override
  String toString() => message;
}

/// Klien HTTP untuk mengirim foto permukaan tanah ke Cloudflare Worker (`POST /soil-analyze`).
class SoilAiService {
  final String? endpointOverride;
  final http.Client _client;
  final Duration timeout;

  SoilAiService({
    String? endpointUrl,
    http.Client? client,
    this.timeout = SoilAiConfig.requestTimeout,
  }) : endpointOverride = endpointUrl,
       _client = client ?? http.Client();

  String get resolvedEndpoint =>
      (endpointOverride ?? SoilAiConfig.endpointUrl).trim();

  Future<SoilPhotoAnalysisResult> analyzeSoilBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final endpoint = resolvedEndpoint;
    final uri = Uri.tryParse(endpoint);
    if (endpoint.isEmpty ||
        uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const SoilAiException(
        'Endpoint layanan SOLASOIL belum dikonfigurasi.',
      );
    }

    if (bytes.isEmpty) {
      throw const SoilAiException('File foto tanah kosong atau tidak dapat dibaca.');
    }
    if (bytes.length > SoilAiConfig.maxImageBytes) {
      throw const SoilAiException(
        'Ukuran foto tanah melebihi batas 4 MB. Gunakan foto yang lebih kecil.',
      );
    }

    final mimeType = _resolveMimeType(fileName);
    final payload = jsonEncode({
      'mimeType': mimeType,
      'imageBase64': base64Encode(bytes),
    });

    http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: payload,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const SoilAiException(
        'Analisis foto tanah melebihi batas waktu. Periksa koneksi lalu coba lagi.',
      );
    } on SocketException {
      throw const SoilAiException(
        'Tidak dapat terhubung ke server SOLASOIL. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const SoilAiException(
        'Koneksi ke server SOLASOIL gagal. Pastikan layanan aktif lalu coba lagi.',
      );
    }

    Map<String, dynamic>? decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is Map) {
        decoded = Map<String, dynamic>.from(raw);
      }
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode != 200) {
      final serverMsg = decoded?['error']?.toString().trim();
      if (serverMsg != null && serverMsg.isNotEmpty) {
        throw SoilAiException(serverMsg);
      }
      throw SoilAiException(
        'Layanan SOLASOIL gagal memproses foto (HTTP ${response.statusCode}).',
      );
    }

    if (decoded == null) {
      throw const SoilAiException('Respons JSON dari server SOLASOIL tidak valid.');
    }

    return SoilPhotoAnalysisResult.fromJson(decoded);
  }

  Future<SoilPhotoAnalysisResult> analyzeSoilFile(String imagePath) async {
    if (kIsWeb) {
      throw const SoilAiException(
        'Gunakan bytes foto secara langsung pada Flutter Web.',
      );
    }
    final file = File(imagePath);
    if (!await file.exists()) {
      throw const SoilAiException('File foto tanah tidak ditemukan di perangkat.');
    }
    final bytes = await file.readAsBytes();
    return analyzeSoilBytes(bytes: bytes, fileName: imagePath);
  }

  String _resolveMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }
}
