import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Hasil inisialisasi / sesi perekaman suara SOLALY.
class SolalyVoiceResult {
  final bool available;
  final String? errorMessage;

  const SolalyVoiceResult({required this.available, this.errorMessage});
}

/// Kontrak layanan speech-to-text SOLALY agar mudah diuji dan aman di berbagai platform.
abstract class SolalyVoiceService {
  bool get isListening;

  Future<SolalyVoiceResult> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(String errorMessage) onError,
    required VoidCallback onStatusDone,
  });

  Future<void> stopListening();

  Future<void> cancelListening();
}

/// Implementasi default berbasis `speech_to_text` (mendukung Android, iOS, Web).
/// Tidak pernah mengirim rekaman atau transkripsi otomatis tanpa konfirmasi pengguna.
class SpeechToTextSolalyVoiceService implements SolalyVoiceService {
  final SpeechToText _speech;
  final String preferredLocaleId;
  bool _initialized = false;
  String? _resolvedLocaleId;
  void Function(String errorMessage)? _activeOnError;
  VoidCallback? _activeOnDone;

  SpeechToTextSolalyVoiceService({
    SpeechToText? speech,
    this.preferredLocaleId = 'id_ID',
  }) : _speech = speech ?? SpeechToText();

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<SolalyVoiceResult> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(String errorMessage) onError,
    required VoidCallback onStatusDone,
  }) async {
    _activeOnError = onError;
    _activeOnDone = onStatusDone;

    try {
      if (!_initialized) {
        _initialized = await _speech.initialize(
          onError: (err) {
            _activeOnError?.call(_friendlyErrorMessage(err.errorMsg));
          },
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              _activeOnDone?.call();
            }
          },
        );
      }

      if (!_initialized) {
        final lastErr = _speech.lastError?.errorMsg ?? '';
        return SolalyVoiceResult(
          available: false,
          errorMessage: _unavailableMessage(lastErr),
        );
      }

      final localeId = await _resolveIndonesianLocale();
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );

      return const SolalyVoiceResult(available: true);
    } catch (e) {
      return SolalyVoiceResult(
        available: false,
        errorMessage: _friendlyErrorMessage(e.toString()),
      );
    }
  }

  Future<String> _resolveIndonesianLocale() async {
    if (_resolvedLocaleId != null) return _resolvedLocaleId!;
    try {
      final locales = await _speech.locales();
      for (final loc in locales) {
        final id = loc.localeId.toLowerCase();
        if (id == 'id_id' || id == 'id-id' || id.startsWith('id')) {
          _resolvedLocaleId = loc.localeId;
          return loc.localeId;
        }
      }
    } catch (_) {
      // Abaikan jika browser tidak mengembalikan daftar locale.
    }
    _resolvedLocaleId = preferredLocaleId;
    return preferredLocaleId;
  }

  String _unavailableMessage(String lastErr) {
    final lower = lastErr.toLowerCase();
    if (lower.contains('permission') || lower.contains('not-allowed')) {
      return 'Izin mikrofon ditolak oleh browser. Aktifkan izin mikrofon di pengaturan situs lalu coba lagi.';
    }
    if (lower.contains('audio-capture') || lower.contains('microphone')) {
      return 'Mikrofon tidak ditemukan atau sedang digunakan aplikasi lain.';
    }
    if (kIsWeb) {
      return 'Pengenalan suara belum didukung pada browser ini (atau akses mikrofon diblokir). Gunakan Google Chrome terbaru atau ketik pertanyaan secara langsung.';
    }
    return 'Izin mikrofon ditolak atau pengenalan suara tidak didukung pada perangkat ini.';
  }

  @override
  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {
      // Abaikan error saat menghentikan sesi.
    }
  }

  @override
  Future<void> cancelListening() async {
    try {
      if (_speech.isListening) {
        await _speech.cancel();
      }
    } catch (_) {
      // Abaikan error saat membatalkan sesi.
    }
  }

  String _friendlyErrorMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('service-not-allowed')) {
      return 'Layanan pengenalan suara diblokir oleh browser atau perangkat ini. Gunakan Chrome terbaru atau ketik pertanyaan.';
    }
    if (lower.contains('permission') || lower.contains('not-allowed')) {
      return 'Izin mikrofon diperlukan untuk merekam pertanyaan suara. Aktifkan izin mikrofon di browser Anda.';
    }
    if (lower.contains('audio-capture') || lower.contains('microphone')) {
      return 'Mikrofon tidak terdeteksi atau sedang dipakai aplikasi lain.';
    }
    if (lower.contains('language-not-supported')) {
      return 'Bahasa Indonesia belum didukung oleh layanan pengenalan suara pada browser ini.';
    }
    if (lower.contains('network') || lower.contains('offline')) {
      return 'Koneksi internet diperlukan untuk transkripsi suara pada browser ini.';
    }
    if (lower.contains('no_match') || lower.contains('no-speech')) {
      return 'Suara belum terdeteksi jelas. Coba rekam ulang lebih dekat ke mikrofon.';
    }
    return 'Perekaman suara terhenti ($raw). Anda dapat mencoba lagi atau mengetik pertanyaan.';
  }
}
