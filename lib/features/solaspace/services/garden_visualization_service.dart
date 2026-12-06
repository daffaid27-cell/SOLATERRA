import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_config.dart';

/// Exception terkontrol untuk kegagalan pembuatan visualisasi kebun AI.
class GardenVisualizationException implements Exception {
  final String message;

  const GardenVisualizationException(this.message);

  @override
  String toString() => message;
}

/// Layanan klien HTTP untuk mengirim foto asli dan rekomendasi desain kebun ke
/// backend proxy `POST /garden-visualize` (tidak menyimpan API key di Flutter).
class GardenVisualizationService {
  final String endpointUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration requestTimeout;

  GardenVisualizationService({
    String? endpointUrl,
    http.Client? client,
    Duration? requestTimeout,
  })  : endpointUrl = (endpointUrl ?? GardenAiConfig.visualizeEndpointUrl).trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        requestTimeout =
            requestTimeout ?? GardenAiConfig.visualizeRequestTimeout;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Mengirim foto lokasi asli dari [record] (baik dari [beforeImageBytes], path lokal non-Web,
  /// maupun unduhan privat cloud) beserta rekomendasi kebunnya ke `/garden-visualize`.
  Future<GardenVisualizationResponse> generateBeforeAfterVisualization({
    required GardenPlanRecord record,
    Uint8List? beforeImageBytes,
    String fileName = 'before.jpg',
    CloudSyncService? cloudSyncService,
  }) async {
    final result = record.result;
    if (result == null) {
      throw const GardenVisualizationException(
        'Hasil analisis AI belum tersedia. Jalankan analisis lokasi terlebih dahulu.',
      );
    }

    _validateEndpoint();

    final sync = cloudSyncService ?? CloudSyncService.instance;
    Uint8List? bytes = beforeImageBytes;
    var resolvedName = fileName;

    if (bytes == null || bytes.isEmpty) {
      final cachedOrCloud = await sync.resolvePhotoBytes(
        localPath: record.imagePath,
        cloudPhotoPath: record.cloudPhotoPath,
        cacheModule: 'solaspace',
        cacheRecordId: record.id,
      );
      if (cachedOrCloud != null && cachedOrCloud.bytes.isNotEmpty) {
        bytes = cachedOrCloud.bytes;
        resolvedName = cachedOrCloud.fileName;
      } else {
        if (record.imagePath.trim().isEmpty &&
            (record.cloudPhotoPath?.trim().isEmpty ?? true)) {
          throw const GardenVisualizationException(
            'Path foto lokasi asli tidak valid.',
          );
        }
        throw const GardenVisualizationException(
          'File foto lokasi asli tidak ditemukan di penyimpanan perangkat.',
        );
      }
    }

    return generateBeforeAfterVisualizationFromBytes(
      record: record,
      beforeBytes: bytes,
      fileName: resolvedName.isNotEmpty ? resolvedName : record.imagePath,
    );
  }

  /// Mengirim bytes foto lokasi asli langsung ke `/garden-visualize` (kompatibel Android, iOS, & Web).
  Future<GardenVisualizationResponse> generateBeforeAfterVisualizationFromBytes({
    required GardenPlanRecord record,
    required Uint8List beforeBytes,
    String fileName = 'before.jpg',
  }) async {
    final result = record.result;
    if (result == null) {
      throw const GardenVisualizationException(
        'Hasil analisis AI belum tersedia. Jalankan analisis lokasi terlebih dahulu.',
      );
    }

    final uri = _validateEndpoint();
    if (beforeBytes.isEmpty) {
      throw const GardenVisualizationException('File foto lokasi asli kosong.');
    }
    if (beforeBytes.length > GardenAiConfig.maxImageBytes) {
      throw const GardenVisualizationException(
        'Ukuran foto lokasi asli melebihi batas maksimal 4 MB.',
      );
    }

    final dimEst = record.effectiveDimensionEstimation;
    final String dimSummary;
    if (dimEst != null &&
        (dimEst.lengthRange.isUserConfirmed || dimEst.lengthRange.hasRange)) {
      dimSummary =
          'Panjang ${dimEst.lengthRange.formatDisplay()}, Lebar ${dimEst.widthRange.formatDisplay()}';
    } else if (record.input.hasManualLengthAndWidth) {
      dimSummary =
          '${record.input.estimatedLengthM} m x ${record.input.estimatedWidthM} m';
    } else {
      dimSummary = 'Perkiraan visual dari foto';
    }

    final locationForViz =
        result.detectedLocationType !=
                DetectedGardenLocationType.belumDapatDipastikan
            ? result.detectedLocationType.displayName
            : (record.input.locationType?.displayName ??
                'Area lokasi pada foto');

    final payload = jsonEncode({
      'mimeType': _resolveMimeType(fileName),
      'imageBase64': base64Encode(beforeBytes),
      'locationType': locationForViz,
      'recommendedSystemName': result.recommendedSystem.name,
      'recommendedSystemCategory': result.recommendedSystem.category,
      'suitablePlants':
          result.suitablePlants.map((p) => p.name).take(5).toList(),
      'rackAndContainerSummary': result.rackAndContainerNeeds.summary,
      'growLightRequired': result.growLightNeeds.isRequired,
      'pumpRequired': result.waterAndPumpNeeds.isPumpRequired,
      'dimensionSummary': dimSummary,
      'locationSummary': result.locationSummary,
    });

    final response = await _postRequest(uri, payload);
    return _parseResponse(response);
  }

  Uri _validateEndpoint() {
    if (endpointUrl.isEmpty) {
      throw const GardenVisualizationException(
        'Endpoint visualisasi AI (/garden-visualize) belum dikonfigurasi. '
        'Jalankan aplikasi dengan --dart-define=SOLASPACE_AI_ENDPOINT=... '
        'atau --dart-define=SOLASPACE_VISUALIZE_ENDPOINT=...',
      );
    }
    final uri = Uri.tryParse(endpointUrl);
    final isHttp =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttp || uri.host.isEmpty) {
      throw const GardenVisualizationException(
        'Konfigurasi URL endpoint visualisasi AI tidak valid.',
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
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const GardenVisualizationException(
        'Waktu tunggu pembuatan visualisasi AI habis. Periksa koneksi internet dan coba lagi.',
      );
    } on http.ClientException {
      throw const GardenVisualizationException(
        'Gagal menghubungi layanan visualisasi AI.',
      );
    } catch (e) {
      if (e.toString().contains('SocketException')) {
        throw const GardenVisualizationException(
          'Tidak dapat terhubung ke server visualisasi AI. Periksa koneksi atau alamat Worker.',
        );
      }
      rethrow;
    }
  }

  GardenVisualizationResponse _parseResponse(http.Response response) {
    final status = response.statusCode;
    if (status != 200) {
      final serverMsg = _extractErrorMessage(response.body);
      if (status == 400) {
        throw GardenVisualizationException(
          serverMsg ?? 'Data visualisasi yang dikirim tidak valid.',
        );
      }
      if (status == 404) {
        throw GardenVisualizationException(
          serverMsg ??
              'Endpoint atau model image generation tidak tersedia di server.',
        );
      }
      if (status == 401 || status == 403) {
        throw GardenVisualizationException(
          serverMsg ?? 'Akses ke layanan image generation ditolak oleh server.',
        );
      }
      if (status == 413) {
        throw GardenVisualizationException(
          serverMsg ?? 'Ukuran foto melebihi batas maksimal server.',
        );
      }
      if (status == 429) {
        throw GardenVisualizationException(
          serverMsg ??
              'Batas kuota image generation sementara tercapai (429). Coba lagi nanti.',
        );
      }
      if (status == 503 || status == 504) {
        throw GardenVisualizationException(
          serverMsg ??
              'Layanan visualisasi AI sedang sibuk atau melewati batas waktu ($status).',
        );
      }
      throw GardenVisualizationException(
        serverMsg ??
            'Pembuatan visualisasi gagal diproses oleh server (HTTP $status).',
      );
    }

    final rawBody = response.body.trim();
    if (rawBody.isEmpty) {
      throw const GardenVisualizationException(
        'Server visualisasi mengembalikan respons kosong.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException {
      throw const GardenVisualizationException(
        'Respons server visualisasi bukan JSON yang valid.',
      );
    }

    if (decoded is! Map) {
      throw const GardenVisualizationException(
        'Struktur respons server visualisasi tidak valid.',
      );
    }

    final map = Map<String, dynamic>.from(decoded);
    final rawBase64 = map['imageBase64'];
    if (rawBase64 is! String || rawBase64.trim().isEmpty) {
      throw const GardenVisualizationException(
        'Server tidak mengembalikan data gambar hasil visualisasi.',
      );
    }

    final cleanBase64 = rawBase64.replaceAll(RegExp(r'\s+'), '');
    final decodedBytes = () {
      try {
        return base64Decode(cleanBase64);
      } on FormatException {
        throw const GardenVisualizationException(
          'Data gambar hasil visualisasi dari server rusak atau bukan Base64 valid.',
        );
      }
    }();

    if (decodedBytes.isEmpty) {
      throw const GardenVisualizationException(
        'Gambar hasil visualisasi yang diterima kosong.',
      );
    }

    final mimeType =
        map['mimeType'] is String && (map['mimeType'] as String).trim().isNotEmpty
            ? (map['mimeType'] as String).trim().toLowerCase()
            : 'image/png';
    final desc = map['changeDescription'] is String
        ? (map['changeDescription'] as String).trim()
        : '';
    final modelUsed = map['modelUsed'] is String
        ? (map['modelUsed'] as String).trim()
        : 'gemini-image';
    final label = map['conceptLabel'] is String &&
            (map['conceptLabel'] as String).trim().isNotEmpty
        ? (map['conceptLabel'] as String).trim()
        : kGardenVisualizationConceptLabel;

    return GardenVisualizationResponse(
      imageBytes: decodedBytes,
      mimeType: mimeType,
      changeDescription: desc,
      modelUsed: modelUsed,
      conceptLabel: label,
    );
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
    } catch (_) {}
    return null;
  }
}
