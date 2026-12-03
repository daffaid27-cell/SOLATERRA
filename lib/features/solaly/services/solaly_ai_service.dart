import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_config.dart';

/// Exception terkontrol untuk kegagalan permintaan AI SOLALY ke Worker.
class SolalyAiException implements Exception {
  final String message;

  const SolalyAiException(this.message);

  @override
  String toString() => message;
}

/// Respons terstruktur dari endpoint `POST /solaly-chat` Worker.
class SolalyAiReply {
  final String reply;
  final String model;
  final bool usedFallback;
  final bool hasModuleContext;
  final int processedHistoryCount;
  final bool historyTruncated;

  const SolalyAiReply({
    required this.reply,
    required this.model,
    required this.usedFallback,
    required this.hasModuleContext,
    required this.processedHistoryCount,
    required this.historyTruncated,
  });
}

/// Klien HTTP untuk mengirim pertanyaan SOLALY ke Cloudflare Worker (`/solaly-chat`).
class SolalyAiService {
  final String endpointUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  SolalyAiService({
    String? endpointUrl,
    http.Client? client,
    this.timeout = SolalyAiConfig.requestTimeout,
  })  : endpointUrl = (endpointUrl ?? SolalyAiConfig.endpointUrl).trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Future<SolalyAiReply> sendQuestion({
    required String message,
    List<SolalyMessage> history = const [],
    required SolalyContext context,
  }) async {
    final uri = _validateEndpoint();
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty) {
      throw const SolalyAiException('Pertanyaan tidak boleh kosong.');
    }
    if (cleanMessage.length > SolalyAiConfig.maxMessageChars) {
      throw const SolalyAiException(
        'Pertanyaan melebihi batas maksimal 1500 karakter.',
      );
    }

    final boundedHistory = history.length > SolalyAiConfig.maxHistoryItems
        ? history.sublist(history.length - SolalyAiConfig.maxHistoryItems)
        : history;

    final payload = jsonEncode({
      'message': cleanMessage,
      'history': boundedHistory
          .map(
            (m) => {
              'role': m.role.wireName,
              'text': m.text,
            },
          )
          .toList(growable: false),
      'moduleContext': context.toModuleContextJson(),
    });

    final response = await _postRequest(uri, payload);
    return _parseResponse(response);
  }

  Uri _validateEndpoint() {
    if (endpointUrl.isEmpty) {
      throw const SolalyAiException(
        'Endpoint layanan SOLALY belum dikonfigurasi.',
      );
    }
    final uri = Uri.tryParse(endpointUrl);
    final isHttp =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttp || uri.host.isEmpty) {
      throw const SolalyAiException(
        'Konfigurasi URL endpoint SOLALY tidak valid.',
      );
    }
    return uri;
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
      throw const SolalyAiException(
        'Waktu tunggu ke layanan SOLALY habis. Menggunakan Asisten Lokal.',
      );
    } on SocketException {
      throw const SolalyAiException(
        'Tidak ada koneksi internet. Menggunakan Asisten Lokal.',
      );
    } on http.ClientException {
      throw const SolalyAiException(
        'Gagal menghubungi server SOLALY. Menggunakan Asisten Lokal.',
      );
    }
  }

  SolalyAiReply _parseResponse(http.Response response) {
    final bodyText = response.body.trim();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = _extractErrorMessage(bodyText);
      throw SolalyAiException(
        serverMessage ??
            'Layanan SOLALY mengembalikan status HTTP ${response.statusCode}.',
      );
    }

    if (bodyText.isEmpty) {
      throw const SolalyAiException('Server SOLALY mengembalikan respons kosong.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(bodyText);
    } catch (_) {
      throw const SolalyAiException(
        'Respons server SOLALY bukan format JSON yang valid.',
      );
    }

    if (decoded is! Map) {
      throw const SolalyAiException('Struktur respons server SOLALY tidak valid.');
    }

    final reply = (decoded['reply'] ?? '').toString().trim();
    if (reply.isEmpty) {
      throw const SolalyAiException('Jawaban AI SOLALY kosong.');
    }

    return SolalyAiReply(
      reply: reply,
      model: (decoded['model'] ?? '').toString().trim(),
      usedFallback: decoded['usedFallback'] == true,
      hasModuleContext: decoded['hasModuleContext'] == true,
      processedHistoryCount: (decoded['processedHistoryCount'] as num?)?.toInt() ?? 0,
      historyTruncated: decoded['historyTruncated'] == true,
    );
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
