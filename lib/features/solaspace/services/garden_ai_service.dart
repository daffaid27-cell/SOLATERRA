import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_config.dart';

/// Exception terkontrol untuk kegagalan proses AI Smart Garden Planner.
class GardenAiException implements Exception {
  final String message;

  const GardenAiException(this.message);

  @override
  String toString() => message;
}

/// Layanan klien HTTP untuk mengirim foto lokasi dan konteks ruang ke endpoint
/// backend `/garden-analyze`.
///
/// Tidak menyimpan API key maupun memanggil API penyedia AI secara langsung.
class GardenAiService {
  final String endpointUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration requestTimeout;

  GardenAiService({
    String? endpointUrl,
    http.Client? client,
    Duration? requestTimeout,
  })  : endpointUrl = (endpointUrl ?? GardenAiConfig.endpointUrl).trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        requestTimeout = requestTimeout ?? GardenAiConfig.requestTimeout;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Membaca foto permanen di [imagePath] (platform non-Web), memvalidasi input
  /// & ukuran foto, lalu mengirim melalui [analyzeGardenLocationBytes].
  Future<GardenAnalysisResult> analyzeGardenLocation({
    required String imagePath,
    required GardenPlannerInput input,
  }) async {
    _validateEndpoint();
    final inputErrors = input.validate();
    if (inputErrors.isNotEmpty) {
      throw GardenAiException(inputErrors.first);
    }

    if (imagePath.trim().isEmpty) {
      throw const GardenAiException('Path file foto lokasi tidak valid.');
    }
    if (!localPhotoFileExistsSync(imagePath)) {
      throw const GardenAiException(
        'File foto lokasi tidak ditemukan di penyimpanan permanen.',
      );
    }

    final bytes = await readLocalPhotoBytesIfExists(imagePath);
    if (bytes == null) {
      throw const GardenAiException(
        'Gagal membaca file foto lokasi dari penyimpanan perangkat.',
      );
    }

    return analyzeGardenLocationBytes(
      bytes: bytes,
      input: input,
      fileName: imagePath,
    );
  }

  /// Menganalisis foto lokasi kebun langsung dari [bytes] (kompatibel Android, iOS, & Web).
  Future<GardenAnalysisResult> analyzeGardenLocationBytes({
    required Uint8List bytes,
    required GardenPlannerInput input,
    String fileName = 'garden.jpg',
  }) async {
    final uri = _validateEndpoint();
    final inputErrors = input.validate();
    if (inputErrors.isNotEmpty) {
      throw GardenAiException(inputErrors.first);
    }

    if (bytes.isEmpty) {
      throw const GardenAiException('File foto lokasi kosong atau rusak.');
    }
    if (bytes.length > GardenAiConfig.maxImageBytes) {
      throw const GardenAiException(
        'Ukuran foto melebihi batas maksimal 4 MB. Gunakan foto yang lebih kecil.',
      );
    }

    final payload = jsonEncode({
      'mimeType': _resolveMimeType(fileName),
      'imageBase64': base64Encode(bytes),
      ...input.toApiPayload(),
    });

    final response = await _postRequest(uri, payload);
    return _parseResponse(response);
  }

  Uri _validateEndpoint() {
    if (endpointUrl.isEmpty) {
      throw const GardenAiException(
        'Endpoint AI Smart Garden Planner belum dikonfigurasi. '
        'Jalankan aplikasi dengan --dart-define=SOLASPACE_AI_ENDPOINT=...',
      );
    }

    final uri = Uri.tryParse(endpointUrl);
    final isHttp =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttp || uri.host.isEmpty) {
      throw const GardenAiException(
        'Konfigurasi URL endpoint AI Smart Garden Planner tidak valid.',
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
    final abortCompleter = Completer<void>();
    var didTimeOut = false;
    final deadline = DateTime.now().add(requestTimeout);
    final timeoutTimer = Timer(requestTimeout, () {
      didTimeOut = true;
      if (!abortCompleter.isCompleted) {
        abortCompleter.complete();
      }
    });

    try {
      final request = http.AbortableRequest(
        'POST',
        uri,
        abortTrigger: abortCompleter.future,
      )
        ..headers.addAll(const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        })
        ..body = payload;

      final streamedResponse = await _client.send(request).timeout(
        requestTimeout,
        onTimeout: () {
          didTimeOut = true;
          if (!abortCompleter.isCompleted) {
            abortCompleter.complete();
          }
          throw TimeoutException(
            'Permintaan AI melebihi batas ${requestTimeout.inSeconds} detik.',
          );
        },
      );

      final remainingForBody = deadline.difference(DateTime.now());
      if (remainingForBody <= Duration.zero) {
        didTimeOut = true;
        if (!abortCompleter.isCompleted) {
          abortCompleter.complete();
        }
        throw TimeoutException(
          'Respons AI melebihi batas ${requestTimeout.inSeconds} detik.',
        );
      }

      return await http.Response.fromStream(streamedResponse).timeout(
        remainingForBody,
        onTimeout: () {
          didTimeOut = true;
          if (!abortCompleter.isCompleted) {
            abortCompleter.complete();
          }
          throw TimeoutException(
            'Pembacaan respons AI melebihi batas ${requestTimeout.inSeconds} detik.',
          );
        },
      );
    } on TimeoutException {
      throw const GardenAiException(
        'Waktu tunggu analisis AI habis. Periksa koneksi internet dan coba lagi.',
      );
    } on http.RequestAbortedException {
      if (didTimeOut) {
        throw const GardenAiException(
          'Waktu tunggu analisis AI habis. Periksa koneksi internet dan coba lagi.',
        );
      }
      throw const GardenAiException(
        'Permintaan analisis AI dibatalkan sebelum selesai.',
      );
    } on http.ClientException {
      throw const GardenAiException(
        'Gagal menghubungi layanan AI. Periksa koneksi jaringan Anda.',
      );
    } catch (e) {
      if (e.toString().contains('SocketException')) {
        throw const GardenAiException(
          'Tidak dapat terhubung ke server AI. Periksa koneksi internet atau alamat Worker.',
        );
      }
      rethrow;
    } finally {
      timeoutTimer.cancel();
    }
  }

  GardenAnalysisResult _parseResponse(http.Response response) {
    final statusCode = response.statusCode;
    if (statusCode != 200) {
      final serverMessage = _extractErrorMessage(response.body);
      if (statusCode == 400) {
        throw GardenAiException(
          serverMessage ?? 'Data lokasi atau foto yang dikirim tidak valid.',
        );
      }
      if (statusCode == 413) {
        throw GardenAiException(
          serverMessage ??
              'Ukuran foto melebihi batas server. Gunakan foto yang lebih kecil.',
        );
      }
      if (statusCode == 429) {
        throw GardenAiException(
          serverMessage ??
              'Batas permintaan layanan AI sedang penuh. Coba beberapa saat lagi.',
        );
      }
      if (statusCode == 401 || statusCode == 403) {
        throw const GardenAiException(
          'Akses ke layanan AI ditolak oleh server.',
        );
      }
      if (statusCode == 503) {
        throw GardenAiException(
          serverMessage ??
              'Layanan AI sedang sibuk (503). Silakan coba beberapa saat lagi.',
        );
      }
      if (statusCode == 504) {
        throw GardenAiException(
          serverMessage ??
              'Waktu tunggu server AI habis (504). Silakan coba lagi.',
        );
      }
      if (statusCode >= 500 && statusCode < 600) {
        throw GardenAiException(
          serverMessage ??
              'Server layanan AI sedang mengalami gangguan. Coba lagi nanti.',
        );
      }
      throw GardenAiException(
        serverMessage ??
            'Permintaan analisis AI gagal diproses (kode status $statusCode).',
      );
    }

    final rawBody = response.body.trim();
    if (rawBody.isEmpty) {
      throw const GardenAiException(
        'Respons layanan AI kosong dan tidak dapat diproses.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException {
      throw const GardenAiException(
        'Format respons layanan AI bukan JSON yang valid.',
      );
    }

    if (decoded is! Map) {
      throw const GardenAiException(
        'Struktur respons layanan AI tidak sesuai format yang diharapkan.',
      );
    }

    final rootMap = Map<String, dynamic>.from(decoded);
    final resultMap = _unwrapResultMap(rootMap);
    _validateResultSchema(resultMap);

    return GardenAnalysisResult.fromJson(resultMap);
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
    if (map.containsKey('locationSummary')) return map;
    final nested = map['result'] ?? map['data'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }
    return map;
  }

  void _validateResultSchema(Map<String, dynamic> map) {
    final locationSummary = map['locationSummary'];
    if (locationSummary is! String || locationSummary.trim().isEmpty) {
      throw const GardenAiException(
        'Respons AI tidak menyertakan ringkasan kondisi lokasi yang valid.',
      );
    }

    final recommendedSystem = map['recommendedSystem'];
    if (recommendedSystem is! Map ||
        recommendedSystem['name'] is! String ||
        (recommendedSystem['name'] as String).trim().isEmpty) {
      throw const GardenAiException(
        'Respons AI tidak menyertakan sistem kebun utama yang valid.',
      );
    }

    const requiredMaps = [
      'rackAndContainerNeeds',
      'growLightNeeds',
      'electricalNeeds',
      'waterAndPumpNeeds',
    ];
    for (final key in requiredMaps) {
      if (map[key] is! Map) {
        throw GardenAiException(
          'Respons AI tidak menyertakan bagian "$key" yang valid.',
        );
      }
    }

    const listKeys = [
      'locationPotentials',
      'locationConstraints',
      'alternativeSystems',
      'suitablePlants',
      'safetyNotes',
      'installationSteps',
    ];
    for (final key in listKeys) {
      final value = map[key];
      if (value != null && value is! List) {
        throw GardenAiException(
          'Format data "$key" pada respons layanan AI tidak valid.',
        );
      }
    }
  }
}
