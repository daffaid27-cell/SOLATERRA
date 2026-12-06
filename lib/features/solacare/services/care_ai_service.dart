import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/solacare/models/care_analysis_result.dart';
import 'package:solaterra/features/solacare/services/care_ai_config.dart';

/// Exception terkontrol untuk kegagalan proses analisis AI pada SOLACARE.
class CareAiException implements Exception {
  final String message;

  const CareAiException(this.message);

  @override
  String toString() => message;
}

/// Layanan klien HTTP untuk mengirim foto tanaman ke backend proxy AI Vision.
///
/// Tidak menyimpan API key maupun memanggil API penyedia AI secara langsung.
class CareAiService {
  static const String autoDetectLabel = 'Deteksi Otomatis';

  final String endpointUrl;
  final http.Client _client;
  final bool _ownsClient;

  CareAiService({
    String? endpointUrl,
    http.Client? client,
  })  : endpointUrl = (endpointUrl ?? CareAiConfig.endpointUrl).trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  /// Menutup [http.Client] internal jika instance dibuat langsung oleh service.
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Membaca foto permanen di [imagePath] (platform non-Web), memvalidasi ukuran,
  /// lalu mengirim melalui [analyzePlantBytes].
  Future<CareAnalysisResult> analyzePlantImage({
    required String imagePath,
    required String plantType,
    String? analysisMode,
  }) async {
    _validateEndpoint();
    if (imagePath.trim().isEmpty) {
      throw const CareAiException('Path file foto tanaman tidak valid.');
    }
    if (!localPhotoFileExistsSync(imagePath)) {
      throw const CareAiException(
        'File foto tanaman tidak ditemukan di penyimpanan permanen.',
      );
    }

    final bytes = await readLocalPhotoBytesIfExists(imagePath);
    if (bytes == null) {
      throw const CareAiException(
        'Gagal membaca file foto tanaman dari penyimpanan perangkat.',
      );
    }
    return analyzePlantBytes(
      bytes: bytes,
      plantType: plantType,
      fileName: imagePath,
      analysisMode: analysisMode,
    );
  }

  /// Menganalisis foto tanaman langsung dari [bytes] (kompatibel Android, iOS, & Web).
  Future<CareAnalysisResult> analyzePlantBytes({
    required Uint8List bytes,
    required String plantType,
    String fileName = 'plant.jpg',
    String? analysisMode,
  }) async {
    final uri = _validateEndpoint();
    if (bytes.isEmpty) {
      throw const CareAiException('File foto tanaman kosong atau rusak.');
    }
    if (bytes.length > CareAiConfig.maxImageBytes) {
      throw const CareAiException(
        'Ukuran foto melebihi batas maksimal 4 MB. Gunakan foto yang lebih kecil.',
      );
    }

    final effectiveMode =
        analysisMode ?? (plantType == autoDetectLabel ? 'auto' : 'manual');

    final payload = jsonEncode({
      'analysisMode': effectiveMode,
      'plantType': plantType,
      'mimeType': _resolveMimeType(fileName),
      'imageBase64': base64Encode(bytes),
    });

    final response = await _postRequest(uri, payload);
    return _parseResponse(response, analysisMode: effectiveMode);
  }

  Uri _validateEndpoint() {
    if (endpointUrl.isEmpty) {
      throw const CareAiException(
        'Endpoint layanan AI SOLACARE belum dikonfigurasi.',
      );
    }

    final uri = Uri.tryParse(endpointUrl);
    final isHttp =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttp || uri.host.isEmpty) {
      throw const CareAiException(
        'Konfigurasi URL endpoint layanan AI SOLACARE tidak valid.',
      );
    }
    return uri;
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
          .timeout(CareAiConfig.requestTimeout);
    } on TimeoutException {
      throw const CareAiException(
        'Waktu tunggu analisis AI habis. Periksa koneksi internet dan coba lagi.',
      );
    } on http.ClientException {
      throw const CareAiException(
        'Gagal menghubungi layanan AI. Periksa koneksi jaringan Anda.',
      );
    } catch (e) {
      if (e.toString().contains('SocketException')) {
        throw const CareAiException(
          'Tidak dapat terhubung ke server AI. Periksa koneksi internet Anda.',
        );
      }
      rethrow;
    }
  }

  CareAnalysisResult _parseResponse(
    http.Response response, {
    required String analysisMode,
  }) {
    final statusCode = response.statusCode;
    if (statusCode != 200) {
      final serverMessage = _extractErrorMessage(response.body);
      if (statusCode == 400) {
        throw CareAiException(
          serverMessage ?? 'Data foto atau permintaan analisis tidak valid.',
        );
      }
      if (statusCode == 429) {
        throw CareAiException(
          serverMessage ??
              'Batas permintaan layanan AI sedang penuh. Silakan coba beberapa saat lagi.',
        );
      }
      if (statusCode == 401 || statusCode == 403) {
        throw const CareAiException(
          'Akses ke layanan AI ditolak oleh server.',
        );
      }
      if (statusCode == 503) {
        throw CareAiException(
          serverMessage ??
              'Layanan AI sedang sibuk (503). Silakan coba beberapa saat lagi.',
        );
      }
      if (statusCode == 504) {
        throw CareAiException(
          serverMessage ??
              'Waktu tunggu server AI habis (504). Silakan coba lagi.',
        );
      }
      if (statusCode >= 500 && statusCode < 600) {
        throw CareAiException(
          serverMessage ??
              'Server layanan AI sedang mengalami gangguan. Silakan coba lagi nanti.',
        );
      }
      throw CareAiException(
        serverMessage ??
            'Permintaan analisis AI gagal diproses (kode status $statusCode).',
      );
    }

    final rawBody = response.body.trim();
    if (rawBody.isEmpty) {
      throw const CareAiException(
        'Respons layanan AI kosong dan tidak dapat diproses.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException {
      throw const CareAiException(
        'Format respons layanan AI bukan JSON yang valid.',
      );
    }

    if (decoded is! Map) {
      throw const CareAiException(
        'Struktur respons layanan AI tidak sesuai format yang diharapkan.',
      );
    }

    final rootMap = Map<String, dynamic>.from(decoded);
    final resultMap = _unwrapResultMap(rootMap);
    _validateResultSchema(resultMap, analysisMode: analysisMode);

    return CareAnalysisResult.fromJson(resultMap);
  }

  String? _extractErrorMessage(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map && decoded['error'] is String) {
        final msg = (decoded['error'] as String).trim();
        return msg.isEmpty ? null : msg;
      }
    } catch (_) {
      // Abaikan jika body error bukan JSON.
    }
    return null;
  }

  Map<String, dynamic> _unwrapResultMap(Map<String, dynamic> map) {
    if (map.containsKey('conditionName')) return map;
    final nested = map['result'] ?? map['data'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }
    return map;
  }

  void _validateResultSchema(
    Map<String, dynamic> map, {
    required String analysisMode,
  }) {
    final conditionName = map['conditionName'];
    final isUncertain = map['isUncertain'];
    final confidenceLevel = map['confidenceLevel'];

    if (conditionName is! String || conditionName.trim().isEmpty) {
      throw const CareAiException(
        'Respons layanan AI tidak menyertakan hasil kondisi tanaman yang valid.',
      );
    }
    if (isUncertain is! bool) {
      throw const CareAiException(
        'Respons layanan AI tidak menyertakan status keyakinan yang valid.',
      );
    }
    if (confidenceLevel is! String || confidenceLevel.trim().isEmpty) {
      throw const CareAiException(
        'Respons layanan AI tidak menyertakan tingkat keyakinan yang valid.',
      );
    }

    if (analysisMode == 'auto' || map['isAutoDetected'] == true) {
      final detectedPlant = map['detectedPlantType'];
      final plantConfidence = map['plantConfidenceLevel'];
      final isPlantUncertain = map['isPlantUncertain'];

      if (detectedPlant is! String || detectedPlant.trim().isEmpty) {
        throw const CareAiException(
          'Respons layanan AI tidak menyertakan jenis tanaman terdeteksi yang valid.',
        );
      }
      if (plantConfidence is! String || plantConfidence.trim().isEmpty) {
        throw const CareAiException(
          'Respons layanan AI tidak menyertakan tingkat keyakinan identifikasi tanaman.',
        );
      }
      if (isPlantUncertain is! bool) {
        throw const CareAiException(
          'Respons layanan AI tidak menyertakan status keyakinan tanaman yang valid.',
        );
      }
    } else if (map['isPlantUncertain'] != null &&
        map['isPlantUncertain'] is! bool) {
      throw const CareAiException(
        'Respons layanan AI memiliki status keyakinan tanaman tidak valid.',
      );
    }

    const listKeys = ['visibleSymptoms', 'treatments', 'preventions'];
    for (final key in listKeys) {
      final value = map[key];
      if (value != null && value is! List) {
        throw CareAiException(
          'Format data "$key" pada respons layanan AI tidak valid.',
        );
      }
    }
  }
}
