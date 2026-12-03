// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaly/services/solaly_ai_config.dart';
import 'package:solaterra/features/solaly/widgets/solaly_ui_tokens.dart';

/// Bar input pesan di bagian bawah percakapan SOLALY dengan dukungan Voice Note
/// (perekaman suara, indikator merekam, batal, dan pratinjau/edit transkripsi
/// sebelum dikirim oleh pengguna).
class SolalyInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool canSend;
  final bool isLoading;
  final VoidCallback onSend;
  final bool isRecordingVoice;
  final bool hasVoiceTranscriptDraft;
  final String liveTranscript;
  final String? voiceErrorMessage;
  final VoidCallback? onStartVoice;
  final VoidCallback? onStopVoice;
  final VoidCallback? onCancelVoice;

  const SolalyInputBar({
    super.key,
    required this.controller,
    required this.canSend,
    required this.isLoading,
    required this.onSend,
    this.isRecordingVoice = false,
    this.hasVoiceTranscriptDraft = false,
    this.liveTranscript = '',
    this.voiceErrorMessage,
    this.onStartVoice,
    this.onStopVoice,
    this.onCancelVoice,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE2DDD0)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (voiceErrorMessage != null && voiceErrorMessage!.isNotEmpty)
              Container(
                key: const Key('solaly_voice_error_banner'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFC62828).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.mic_off_rounded,
                      size: 16,
                      color: Color(0xFFB71C1C),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        voiceErrorMessage!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFB71C1C),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (isRecordingVoice)
              Container(
                key: const Key('solaly_recording_indicator'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD97706).withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.graphic_eq_rounded,
                          size: 18,
                          color: Color(0xFFC62828),
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Merekam suara... Bicara sekarang',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFB71C1C),
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('solaly_voice_cancel_button'),
                          onPressed: onCancelVoice,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.black54,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Batal',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          key: const Key('solaly_voice_stop_button'),
                          onPressed: onStopVoice,
                          style: FilledButton.styleFrom(
                            backgroundColor: SolalyUiTokens.forestGreen,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Selesai',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    if (liveTranscript.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        liveTranscript,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (!isRecordingVoice && hasVoiceTranscriptDraft)
              Container(
                key: const Key('solaly_voice_review_banner'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3EC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.record_voice_over_rounded,
                      size: 16,
                      color: SolalyUiTokens.forestGreen,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Hasil transkripsi suara — periksa atau edit sebelum mengirim.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: SolalyUiTokens.forestGreen,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('solaly_voice_discard_button'),
                      onPressed: onCancelVoice,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.black54,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (onStartVoice != null) ...[
                  SizedBox(
                    height: 44,
                    width: 44,
                    child: IconButton(
                      key: const Key('solaly_mic_button'),
                      onPressed: isLoading
                          ? null
                          : (isRecordingVoice ? onStopVoice : onStartVoice),
                      style: IconButton.styleFrom(
                        backgroundColor: isRecordingVoice
                            ? const Color(0xFFC62828)
                            : const Color(0xFFEAF3EC),
                        foregroundColor: isRecordingVoice
                            ? Colors.white
                            : SolalyUiTokens.forestGreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(
                        isRecordingVoice
                            ? Icons.stop_rounded
                            : Icons.mic_none_rounded,
                        size: 21,
                      ),
                      tooltip: isRecordingVoice
                          ? 'Hentikan rekaman suara'
                          : 'Rekam pertanyaan suara (Voice Note)',
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: TextField(
                    key: const Key('solaly_input_field'),
                    controller: controller,
                    enabled: !isLoading && !isRecordingVoice,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: SolalyAiConfig.maxMessageChars,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) {
                      if (canSend) onSend();
                    },
                    decoration: InputDecoration(
                      hintText: isRecordingVoice
                          ? 'Sedang mendengarkan suara Anda...'
                          : 'Tulis atau rekam pertanyaan budidaya Anda...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Colors.black45,
                      ),
                      counterText: '',
                      filled: true,
                      fillColor: SolalyUiTokens.botanicalCream,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: SolalyUiTokens.forestGreen,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  width: 44,
                  child: IconButton.filled(
                    key: const Key('solaly_send_button'),
                    onPressed: (canSend && !isRecordingVoice) ? onSend : null,
                    style: IconButton.styleFrom(
                      backgroundColor: SolalyUiTokens.forestGreen,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.black12,
                      disabledForegroundColor: Colors.black38,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
                    tooltip: 'Kirim pertanyaan',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
