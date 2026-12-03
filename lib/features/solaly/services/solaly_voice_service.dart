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
  bool _initialized = false;
  void Function(String errorMessage)? _activeOnError;
  VoidCallback? _activeOnDone;

  SpeechToTextSolalyVoiceService({SpeechToText? speech})
    : _speech = speech ?? SpeechToText();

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
        return const SolalyVoiceResult(
          available: false,
          errorMessage:
              'Izin mikrofon ditolak atau pengenalan suara tidak didukung pada perangkat/browser ini.',
        );
      }

      await _speech.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );

      return const SolalyVoiceResult(available: true);
    } catch (_) {
      return const SolalyVoiceResult(
        available: false,
        errorMessage:
            'Tidak dapat memulai perekaman suara. Periksa izin mikrofon dan koneksi perangkat Anda.',
      );
    }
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
    if (lower.contains('permission') || lower.contains('not-allowed')) {
      return 'Izin mikrofon diperlukan untuk merekam pertanyaan suara.';
    }
    if (lower.contains('network') || lower.contains('offline')) {
      return 'Koneksi internet diperlukan untuk transkripsi suara pada perangkat ini.';
    }
    if (lower.contains('no_match') || lower.contains('no-speech')) {
      return 'Suara belum terdeteksi jelas. Coba rekam ulang di tempat yang lebih tenang.';
    }
    return 'Perekaman suara terhenti ($raw). Anda dapat mencoba lagi atau mengetik pertanyaan.';
  }
}
