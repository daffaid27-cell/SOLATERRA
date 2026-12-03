import 'package:flutter/foundation.dart';

import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_config.dart';
import 'package:solaterra/features/solaly/services/solaly_ai_service.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaly/services/solaly_local_responder.dart';
import 'package:solaterra/features/solaly/services/solaly_storage_service.dart';
import 'package:solaterra/features/solaly/services/solaly_topic_guard.dart';

/// Controller terpusat berbasis [ChangeNotifier] untuk mengelola percakapan SOLALY,
/// konteks lintas modul read-only, pemanggilan AI Worker, dan fallback lokal.
class SolalyController extends ChangeNotifier {
  final SolalyStorageService _storage;
  final SolalyContextBuilder _contextBuilder;
  final SolalyAiService _aiService;
  final bool _ownsAiService;
  final SolalyLocalResponder _localResponder;
  final DateTime Function() _clock;

  List<SolalyMessage> _messages = const [];
  SolalyContext _context = SolalyContext.empty();
  bool _isInitializing = false;
  bool _isLoading = false;
  bool _isDisposed = false;
  int _operationToken = 0;
  String? _errorMessage;
  String? _lastUserQuestion;
  Map<String, dynamic>? _focusedSpacePlan;

  SolalyController({
    SolalyStorageService? storageService,
    SolalyContextBuilder? contextBuilder,
    SolalyAiService? aiService,
    SolalyLocalResponder? localResponder,
    DateTime Function()? clock,
  })  : _storage = storageService ?? const SolalyStorageService(),
        _contextBuilder = contextBuilder ?? SolalyContextBuilder(),
        _aiService = aiService ?? SolalyAiService(),
        _ownsAiService = aiService == null,
        _localResponder = localResponder ?? const SolalyLocalResponder(),
        _clock = clock ?? DateTime.now;

  List<SolalyMessage> get messages => _messages;
  SolalyContext get context => _context;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get canRetry => _lastUserQuestion != null && !_isLoading;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _operationToken++;
    if (_ownsAiService) {
      _aiService.dispose();
    }
    super.dispose();
  }

  /// Memuat riwayat percakapan tersimpan dan konteks modul awal secara read-only.
  Future<void> initialize() async {
    if (_isDisposed) return;
    final token = ++_operationToken;
    _isInitializing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<Object>([
        _storage.loadMessages(),
        _contextBuilder.buildContext(),
      ]);
      if (_isDisposed || token != _operationToken) return;
      _messages = results[0] as List<SolalyMessage>;
      _context = results[1] as SolalyContext;
    } catch (_) {
      if (_isDisposed || token != _operationToken) return;
      _errorMessage = 'Gagal memuat riwayat atau konteks SOLALY.';
    } finally {
      if (!_isDisposed && token == _operationToken) {
        _isInitializing = false;
        notifyListeners();
      }
    }
  }

  /// Mengirim pesan pengguna, menyegarkan konteks modul, lalu memanggil AI
  /// dengan fallback otomatis ke [SolalyLocalResponder] bila AI tidak tersedia.
  Future<void> sendMessage(
    String rawText, {
    Map<String, dynamic>? focusedSpaceContext,
  }) async {
    if (_isDisposed || _isLoading) return;
    final cleanText = rawText.trim();
    if (cleanText.isEmpty) {
      _errorMessage = 'Pertanyaan tidak boleh kosong.';
      notifyListeners();
      return;
    }
    if (cleanText.length > SolalyAiConfig.maxMessageChars) {
      _errorMessage =
          'Pertanyaan melebihi batas ${SolalyAiConfig.maxMessageChars} karakter.';
      notifyListeners();
      return;
    }

    if (focusedSpaceContext != null && focusedSpaceContext.isNotEmpty) {
      _focusedSpacePlan = Map<String, dynamic>.unmodifiable(
        focusedSpaceContext,
      );
    }

    final token = ++_operationToken;
    final now = _clock();
    final previousHistory = List<SolalyMessage>.from(_messages);
    final userMsg = SolalyMessage(
      id: 'usr_${now.microsecondsSinceEpoch}',
      role: SolalyMessageRole.user,
      text: cleanText,
      timestamp: now,
      source: SolalyAnswerSource.userInput,
    );

    _lastUserQuestion = cleanText;
    _errorMessage = null;
    _isLoading = true;
    _messages = await _storage.saveMessages([..._messages, userMsg]);
    if (_isDisposed || token != _operationToken) return;
    notifyListeners();

    try {
      final baseContext = await _contextBuilder.buildContext();
      if (_isDisposed || token != _operationToken) return;
      final latestContext = baseContext.withFocusedSpacePlan(_focusedSpacePlan);
      _context = latestContext;

      String replyText;
      SolalyAnswerSource source;
      bool isFallback = false;

      if (_focusedSpacePlan == null &&
          !SolalyTopicGuard.isInScope(
            cleanText,
            recentHistory: previousHistory,
          )) {
        replyText = SolalyTopicGuard.outOfScopeRefusal;
        source = SolalyAnswerSource.localAssistant;
      } else {
        try {
          final aiReply = await _aiService.sendQuestion(
            message: cleanText,
            history: previousHistory,
            context: latestContext,
          );
          replyText = aiReply.reply;
          source = SolalyAnswerSource.gemini;
        } catch (e) {
          replyText = _localResponder.respond(
            cleanText,
            latestContext,
            recentHistory: previousHistory,
          );
          source = SolalyAnswerSource.localAssistant;
          isFallback = true;
          _errorMessage = e is SolalyAiException
              ? e.message
              : 'Layanan AI sedang tidak tersedia; dijawab oleh Asisten Lokal.';
        }
      }

      if (_isDisposed || token != _operationToken) return;

      final replyTime = _clock();
      final assistantMsg = SolalyMessage(
        id: 'ast_${replyTime.microsecondsSinceEpoch}',
        role: SolalyMessageRole.assistant,
        text: replyText,
        timestamp: replyTime,
        source: source,
        isFallbackFromError: isFallback,
      );
      _messages = await _storage.saveMessages([..._messages, assistantMsg]);
    } catch (_) {
      if (_isDisposed || token != _operationToken) return;
      _errorMessage = 'Gagal memproses pertanyaan Anda.';
    } finally {
      if (!_isDisposed && token == _operationToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Mengirim ulang pertanyaan terakhir yang diajukan pengguna.
  Future<void> retryLastMessage() async {
    final last = _lastUserQuestion;
    if (last == null || last.trim().isEmpty) return;
    await sendMessage(last);
  }

  /// Menghapus seluruh riwayat percakapan SOLALY saja.
  Future<void> clearHistory() async {
    if (_isDisposed) return;
    _operationToken++;
    await _storage.clearMessages();
    if (_isDisposed) return;
    _messages = const [];
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}
