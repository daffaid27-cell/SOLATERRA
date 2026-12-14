import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/services/grow_ai_config.dart';

class GrowAiException implements Exception {
  final String message;
  const GrowAiException(this.message);

  @override
  String toString() => message;
}

/// Layanan AI untuk fitur **Smart Photo Journal** pada SOLAGROW (`POST /grow-analyze`).
class GrowAiService {
  final http.Client? client;
  final String? endpointOverride;

  const GrowAiService({
    this.client,
    this.endpointOverride,
  });

  Future<SolagrowAiJournalAnalysis> analyzePlantJournalPhoto({
    required Uint8List imageBytes,
    required String fileName,
    required String plantName,
    required String cropType,
    required int ageDays,
    String? previousEntrySummary,
  }) async {
    final endpoint = (endpointOverride ?? GrowAiConfig.endpointUrl).trim();
    if (endpoint.isEmpty) {
      throw const GrowAiException(
        'Endpoint AI SOLAGROW belum dikonfigurasi. Pastikan SOLATERRA_AI_BASE_URL aktif.',
      );
    }
    if (imageBytes.isEmpty || imageBytes.length > GrowAiConfig.maxImageBytes) {
      throw const GrowAiException(
        'Ukuran foto tidak valid atau melebihi batas 4 MB.',
      );
    }

    final lower = fileName.toLowerCase();
    final mimeType = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final response = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'plantName': plantName,
              'cropType': cropType,
              'ageDays': ageDays,
              'mimeType': mimeType,
              'imageBase64': base64Encode(imageBytes),
              if (previousEntrySummary != null &&
                  previousEntrySummary.trim().isNotEmpty)
                'previousEntrySummary': previousEntrySummary.trim(),
            }),
          )
          .timeout(GrowAiConfig.requestTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        String errMsg = 'Layanan AI sedang sibuk (${response.statusCode}). Coba lagi sebentar.';
        try {
          final errJson = jsonDecode(response.body);
          if (errJson is Map && errJson['error'] is String) {
            errMsg = errJson['error'].toString();
          }
        } catch (_) {}
        throw GrowAiException(errMsg);
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const GrowAiException('Format respons AI tidak valid.');
      }
      return SolagrowAiJournalAnalysis.fromJson(decoded);
    } on TimeoutException {
      throw const GrowAiException(
        'Analisis foto jurnal melebihi batas waktu. Coba lagi.',
      );
    } on GrowAiException {
      rethrow;
    } catch (_) {
      throw const GrowAiException(
        'Gagal terhubung ke layanan AI Smart Photo Journal.',
      );
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }
}
