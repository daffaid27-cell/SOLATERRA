// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/solaly/services/solaly_controller.dart';
import 'package:solaterra/features/solaly/services/solaly_voice_service.dart';
import 'package:solaterra/features/solaly/widgets/solaly_chat_bubble.dart';
import 'package:solaterra/features/solaly/widgets/solaly_empty_state.dart';
import 'package:solaterra/features/solaly/widgets/solaly_input_bar.dart';
import 'package:solaterra/features/solaly/widgets/solaly_ui_tokens.dart';

/// Halaman percakapan resmi SOLALY pada SOLATERRA.
class SolalyPage extends StatefulWidget {
  final SolalyController? controller;
  final SolalyVoiceService? voiceService;
  final String? initialPrompt;
  final Map<String, dynamic>? focusedSpaceContext;

  const SolalyPage({
    super.key,
    this.controller,
    this.voiceService,
    this.initialPrompt,
    this.focusedSpaceContext,
  });

  @override
  State<SolalyPage> createState() => _SolalyPageState();
}

class _SolalyPageState extends State<SolalyPage> {
  late final SolalyController _controller;
  late final SolalyVoiceService _voiceService;
  late final bool _ownsController;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int _lastObservedMessageCount = 0;
  bool _lastObservedLoading = false;
  bool _hasValidInput = false;
  bool _isRecordingVoice = false;
  bool _hasVoiceTranscriptDraft = false;
  String _liveTranscript = '';
  String? _voiceErrorMessage;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? SolalyController();
    _voiceService = widget.voiceService ?? SpeechToTextSolalyVoiceService();
    _controller.addListener(_onControllerChanged);
    _textController.addListener(_onTextChanged);
    _initializeAndMaybeSendInitial();
  }

  Future<void> _initializeAndMaybeSendInitial() async {
    await _controller.initialize();
    if (!mounted) return;
    final initial = widget.initialPrompt?.trim();
    if (initial != null && initial.isNotEmpty) {
      await _controller.sendMessage(
        initial,
        focusedSpaceContext: widget.focusedSpaceContext,
      );
    }
  }

  @override
  void dispose() {
    if (_isRecordingVoice) {
      _voiceService.cancelListening();
    }
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final valid = _textController.text.trim().isNotEmpty;
    if (valid != _hasValidInput) {
      setState(() => _hasValidInput = valid);
    }
  }

  void _onControllerChanged() {
    final msgCount = _controller.messages.length;
    final loading = _controller.isLoading;
    if (msgCount != _lastObservedMessageCount || loading != _lastObservedLoading) {
      _lastObservedMessageCount = msgCount;
      _lastObservedLoading = loading;
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _handleSend([String? quickPrompt]) async {
    final text = (quickPrompt ?? _textController.text).trim();
    if (text.isEmpty || _controller.isLoading) return;
    if (quickPrompt == null) {
      _textController.clear();
      setState(() {
        _hasVoiceTranscriptDraft = false;
        _liveTranscript = '';
        _voiceErrorMessage = null;
      });
    }
    await _controller.sendMessage(
      text,
      focusedSpaceContext: widget.focusedSpaceContext,
    );
  }

  Future<void> _startVoiceRecording() async {
    if (_controller.isLoading || _isRecordingVoice) return;
    setState(() {
      _isRecordingVoice = true;
      _hasVoiceTranscriptDraft = false;
      _liveTranscript = '';
      _voiceErrorMessage = null;
    });

    final result = await _voiceService.startListening(
      onResult: (transcript, isFinal) {
        if (!mounted) return;
        setState(() {
          _liveTranscript = transcript;
          if (isFinal) {
            _isRecordingVoice = false;
            if (transcript.trim().isNotEmpty) {
              _textController.text = transcript.trim();
              _textController.selection = TextSelection.collapsed(
                offset: _textController.text.length,
              );
              _hasVoiceTranscriptDraft = true;
            }
          }
        });
      },
      onError: (errMsg) {
        if (!mounted) return;
        setState(() {
          _isRecordingVoice = false;
          _voiceErrorMessage = errMsg;
        });
      },
      onStatusDone: () {
        if (!mounted) return;
        if (_isRecordingVoice) {
          _finalizeVoiceTranscript();
        }
      },
    );

    if (!result.available && mounted) {
      setState(() {
        _isRecordingVoice = false;
        _voiceErrorMessage =
            result.errorMessage ?? 'Perekaman suara tidak tersedia.';
      });
    }
  }

  Future<void> _stopVoiceRecording() async {
    await _voiceService.stopListening();
    if (!mounted) return;
    _finalizeVoiceTranscript();
  }

  void _finalizeVoiceTranscript() {
    final clean = _liveTranscript.trim();
    setState(() {
      _isRecordingVoice = false;
      if (clean.isNotEmpty) {
        _textController.text = clean;
        _textController.selection = TextSelection.collapsed(
          offset: _textController.text.length,
        );
        _hasVoiceTranscriptDraft = true;
      } else {
        _voiceErrorMessage ??=
            'Belum ada suara yang terdeteksi. Coba rekam lagi atau ketik pertanyaan.';
      }
    });
  }

  Future<void> _cancelVoiceRecording() async {
    if (_isRecordingVoice) {
      await _voiceService.cancelListening();
    }
    if (!mounted) return;
    setState(() {
      _isRecordingVoice = false;
      _hasVoiceTranscriptDraft = false;
      _liveTranscript = '';
      _voiceErrorMessage = null;
      _textController.clear();
    });
  }

  Future<void> _confirmAndClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Hapus Riwayat Percakapan?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: SolalyUiTokens.forestGreen,
          ),
        ),
        content: const Text(
          'Seluruh riwayat percakapan SOLALY akan dihapus dari perangkat ini. Catatan modul budidaya lain tidak akan terpengaruh.',
          style: TextStyle(fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(
            key: const Key('solaly_clear_cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('solaly_clear_confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: SolalyUiTokens.tomatoRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solaly);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.primary,
        elevation: 0,
        title: Row(
          children: [
            SolaterraShapedLogo(
              assetPath: palette.assetPath,
              width: 30,
              height: 30,
              shadowColor: palette.primary,
              shadowOpacity: 0.24,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SOLALY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: palette.primary,
                    ),
                  ),
                  const Text(
                    'Asisten Budidaya Solanaceae',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              if (_controller.messages.isEmpty) {
                return const SizedBox.shrink();
              }
              return IconButton(
                key: const Key('solaly_clear_history_button'),
                onPressed:
                    _controller.isLoading ? null : _confirmAndClearHistory,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Hapus riwayat percakapan',
              );
            },
          ),
        ],
      ),
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
          child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final messages = _controller.messages;
          final errorMsg = _controller.errorMessage;
          final isLoading = _controller.isLoading;

          return Column(
            children: [
              Expanded(
                child: _controller.isInitializing && messages.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: SolalyUiTokens.forestGreen,
                        ),
                      )
                    : messages.isEmpty
                        ? SolalyEmptyState(
                            onSelectPrompt: _handleSend,
                            isBusy: isLoading,
                          )
                        : ListView.builder(
                            key: const Key('solaly_message_list'),
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                            itemCount: messages.length + (isLoading ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == messages.length) {
                                return const _SolalyLoadingBubble();
                              }
                              return SolalyChatBubble(message: messages[index]);
                            },
                          ),
              ),
              if (errorMsg != null)
                _SolalyErrorBanner(
                  message: errorMsg,
                  canRetry: _controller.canRetry,
                  onRetry: _controller.retryLastMessage,
                ),
              SolalyInputBar(
                controller: _textController,
                canSend: _hasValidInput && !isLoading,
                isLoading: isLoading,
                onSend: () => _handleSend(),
                isRecordingVoice: _isRecordingVoice,
                hasVoiceTranscriptDraft: _hasVoiceTranscriptDraft,
                liveTranscript: _liveTranscript,
                voiceErrorMessage: _voiceErrorMessage,
                onStartVoice: _startVoiceRecording,
                onStopVoice: _stopVoiceRecording,
                onCancelVoice: _cancelVoiceRecording,
              ),
            ],
          );
        },
      ),
      ),
      ),
    );
  }
}

class _SolalyLoadingBubble extends StatelessWidget {
  const _SolalyLoadingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const Key('solaly_loading_indicator'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(
            color: SolalyUiTokens.forestGreen.withValues(alpha: 0.14),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: SolalyUiTokens.forestGreen,
              ),
            ),
            SizedBox(width: 10),
            Text(
              'SOLALY sedang menyiapkan jawaban...',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _SolalyErrorBanner extends StatelessWidget {
  final String message;
  final bool canRetry;
  final VoidCallback onRetry;

  const _SolalyErrorBanner({
    required this.message,
    required this.canRetry,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('solaly_error_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: SolalyUiTokens.tomatoRed.withValues(alpha: 0.08),
        border: Border(
          top: BorderSide(
            color: SolalyUiTokens.tomatoRed.withValues(alpha: 0.25),
          ),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: 16,
            color: SolalyUiTokens.tomatoRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11.5,
                color: SolalyUiTokens.tomatoRed,
              ),
            ),
          ),
          if (canRetry)
            TextButton(
              key: const Key('solaly_retry_button'),
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: SolalyUiTokens.forestGreen,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }
}
