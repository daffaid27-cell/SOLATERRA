import 'package:flutter/foundation.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_ai_service.dart';
import 'package:solaterra/features/solasoil/services/soil_analyzer_service.dart';
import 'package:solaterra/features/solasoil/services/soil_storage_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Mengelola state analisis foto tanah AI SOLASOIL, penyimpanan lokal,
/// dan riwayat pemeriksaan.
class SoilController extends ChangeNotifier {
  final SoilAnalyzerService _analyzerService;
  final SoilStorageService _storageService;
  final SoilAiService _aiService;

  SoilInput _input;
  SoilAnalysisRecord? _currentResult;
  List<SoilAnalysisRecord> _history = const [];
  List<String> _validationErrors = const [];

  bool _isInitializing = false;
  bool _isAnalyzingPhoto = false;
  bool _isSaving = false;
  bool _isDeleting = false;
  bool _isCurrentResultSaved = false;
  bool _isDisposed = false;
  int _loadToken = 0;

  String? _storageError;
  String? _photoErrorMessage;
  Uint8List? _lastPhotoBytes;
  String? _lastPhotoFileName;
  String? _lastPhotoPath;

  SoilController({
    SoilAnalyzerService? analyzerService,
    SoilStorageService? storageService,
    SoilAiService? aiService,
    SpaceCropId initialCrop = SpaceCropId.cabaiMerahBesar,
  }) : _analyzerService = analyzerService ?? const SoilAnalyzerService(),
       _storageService = storageService ?? const SoilStorageService(),
       _aiService = aiService ?? SoilAiService(),
       _input = SoilInput(cropId: initialCrop);

  SoilInput get input => _input;
  SpaceCropId get selectedCrop => _input.cropId;
  CropSoilRule get activeRule => SoilAgronomyRules.ruleFor(_input.cropId);

  SoilAnalysisRecord? get currentResult => _currentResult;
  List<SoilAnalysisRecord> get history => _history;
  List<String> get validationErrors => _validationErrors;
  String? get validationError =>
      _validationErrors.isEmpty ? null : _validationErrors.first;
  String? get storageError => _storageError;
  String? get photoErrorMessage => _photoErrorMessage;
  Uint8List? get lastPhotoBytes => _lastPhotoBytes;

  bool get isInitializing => _isInitializing;
  bool get isAnalyzingPhoto => _isAnalyzingPhoto;
  bool get isSaving => _isSaving;
  bool get isDeleting => _isDeleting;
  bool get isBusy =>
      _isInitializing || _isAnalyzingPhoto || _isSaving || _isDeleting;
  bool get isCurrentResultSaved => _isCurrentResultSaved;
  bool get canSaveCurrentResult =>
      _currentResult != null && !_isSaving && !_isCurrentResultSaved;
  bool get canRetryPhoto =>
      _lastPhotoBytes != null && _lastPhotoFileName != null && !_isAnalyzingPhoto;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _loadToken++;
    super.dispose();
  }

  /// Memuat riwayat analisis tanah tersimpan saat modul SOLASOIL dibuka.
  Future<void> initialize() async {
    if (_isDisposed) return;
    final token = ++_loadToken;
    _isInitializing = true;
    _storageError = null;
    notifyListeners();

    try {
      final loaded = await _storageService.loadRecords();
      final activeCtx = await const CultivationContextService().loadContext();
      if (_isDisposed || token != _loadToken) return;
      _history = loaded;
      if (activeCtx.updatedAt != null) {
        _input = _input.copyWith(cropId: activeCtx.activeCropId);
      }
    } catch (_) {
      if (_isDisposed || token != _loadToken) return;
      _storageError = 'Gagal memuat riwayat analisis tanah.';
    } finally {
      if (!_isDisposed && token == _loadToken) {
        _isInitializing = false;
        notifyListeners();
      }
    }
  }

  /// Mengubah komoditas yang dianalisis.
  void selectCrop(SpaceCropId cropId) {
    if (_isDisposed || _input.cropId == cropId) return;
    _setInputInternal(_input.copyWith(cropId: cropId));
  }

  /// Mengubah nilai pH tanah pada form input.
  void setSoilPh(double? ph) {
    if (_isDisposed) return;
    _setInputInternal(
      ph == null
          ? _input.copyWith(clearSoilPh: true)
          : _input.copyWith(soilPh: ph),
    );
  }

  /// Mengubah nilai kelembapan tanah (%) pada form input.
  void setSoilMoisturePercent(double? moisturePercent) {
    if (_isDisposed) return;
    _setInputInternal(
      moisturePercent == null
          ? _input.copyWith(clearSoilMoisturePercent: true)
          : _input.copyWith(soilMoisturePercent: moisturePercent),
    );
  }

  /// Mengubah tekstur tanah pada form input.
  void setSoilTexture(SoilTexture? texture) {
    if (_isDisposed) return;
    _setInputInternal(
      texture == null
          ? _input.copyWith(clearSoilTexture: true)
          : _input.copyWith(soilTexture: texture),
    );
  }

  /// Mengubah catatan unsur hara opsional pada form input.
  void setNutrientNote(String? note) {
    if (_isDisposed) return;
    final trimmed = note?.trim();
    _setInputInternal(
      (trimmed == null || trimmed.isEmpty)
          ? _input.copyWith(clearNutrientNote: true)
          : _input.copyWith(nutrientNote: note),
    );
  }

  /// Mengganti seluruh objek [SoilInput] secara sekaligus.
  void updateInput(SoilInput nextInput) {
    if (_isDisposed) return;
    _setInputInternal(nextInput);
  }

  /// Mereset form input dan hasil aktif tanpa menghapus riwayat tersimpan.
  void resetForm({bool keepSelectedCrop = true}) {
    if (_isDisposed) return;
    _input = SoilInput(
      cropId: keepSelectedCrop ? _input.cropId : SpaceCropId.cabaiMerahBesar,
    );
    _currentResult = null;
    _isCurrentResultSaved = false;
    _validationErrors = const [];
    _storageError = null;
    notifyListeners();
  }

  /// Memvalidasi dan menjalankan analisis kesesuaian tanah untuk [_input].
  ///
  /// Mengembalikan `null` dan mengisi [validationErrors] apabila input tidak valid.
  SoilAnalysisRecord? analyzeCurrentInput() {
    if (_isDisposed) return null;

    _storageError = null;
    final validation = _input.validate();
    if (!validation.isValid) {
      _validationErrors = validation.errors;
      _currentResult = null;
      _isCurrentResultSaved = false;
      notifyListeners();
      return null;
    }

    try {
      final result = _analyzerService.analyze(_input);
      _validationErrors = const [];
      _currentResult = result;
      _isCurrentResultSaved = false;
      notifyListeners();
      return result;
    } on SoilValidationException catch (e) {
      _validationErrors = e.errors.isNotEmpty ? e.errors : [e.message];
      _currentResult = null;
      _isCurrentResultSaved = false;
      notifyListeners();
      return null;
    }
  }

  /// Menyimpan [_currentResult] ke riwayat lokal SOLASOIL.
  Future<bool> saveCurrentAnalysis() async {
    if (_isDisposed ||
        _currentResult == null ||
        _isSaving ||
        _isCurrentResultSaved) {
      return false;
    }

    final target = _currentResult!;
    _isSaving = true;
    _storageError = null;
    notifyListeners();

    try {
      final updated = await _storageService.saveRecord(target);
      if (_isDisposed) return false;
      _history = updated;
      if (_currentResult?.id == target.id) {
        _isCurrentResultSaved = true;
      }
      return true;
    } catch (_) {
      if (_isDisposed) return false;
      _storageError = 'Gagal menyimpan hasil analisis tanah ke penyimpanan lokal.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Menghapus satu catatan riwayat berdasarkan [id].
  Future<bool> deleteHistoryRecord(String id) async {
    if (_isDisposed || _isDeleting) return false;

    _isDeleting = true;
    _storageError = null;
    notifyListeners();

    try {
      final updated = await _storageService.deleteRecord(id);
      if (_isDisposed) return false;
      _history = updated;
      if (_currentResult?.id == id) {
        _isCurrentResultSaved = false;
      }
      return true;
    } catch (_) {
      if (_isDisposed) return false;
      _storageError = 'Gagal menghapus riwayat analisis tanah.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isDeleting = false;
        notifyListeners();
      }
    }
  }

  /// Menghapus seluruh riwayat analisis SOLASOIL.
  Future<bool> clearHistory() async {
    if (_isDisposed || _isDeleting) return false;

    _isDeleting = true;
    _storageError = null;
    notifyListeners();

    try {
      await _storageService.clearHistory();
      if (_isDisposed) return false;
      _history = const [];
      _isCurrentResultSaved = false;
      return true;
    } catch (_) {
      if (_isDisposed) return false;
      _storageError = 'Gagal membersihkan riwayat analisis tanah.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isDeleting = false;
        notifyListeners();
      }
    }
  }

  /// Menganalisis foto tanah secara otomatis melalui backend AI (`/soil-analyze`),
  /// lalu menyimpan hasil ke riwayat lokal tanpa menyimpan base64 di SharedPreferences.
  Future<SoilAnalysisRecord?> analyzeSoilPhoto({
    required Uint8List bytes,
    required String fileName,
    String? localPath,
  }) async {
    if (_isDisposed || _isAnalyzingPhoto) return null;

    _lastPhotoBytes = bytes;
    _lastPhotoFileName = fileName;
    _lastPhotoPath = localPath;
    _isAnalyzingPhoto = true;
    _photoErrorMessage = null;
    _storageError = null;
    notifyListeners();

    try {
      final result = await _aiService.analyzeSoilBytes(
        bytes: bytes,
        fileName: fileName,
      );
      if (_isDisposed) return null;

      final storedPath = (localPath != null && localPath.trim().isNotEmpty)
          ? await _storageService.saveImagePermanently(localPath)
          : '';
      if (_isDisposed) return null;

      final now = DateTime.now();
      final recordId = 'soil_photo_${now.microsecondsSinceEpoch}';
      String? uploadedCloudPath;
      if (bytes.isNotEmpty && CloudSyncService.instance.isCloudReady) {
        try {
          uploadedCloudPath =
              await CloudSyncService.instance.uploadModulePhotoBytes(
            moduleName: 'solasoil',
            recordId: recordId,
            bytes: bytes,
            fileName: fileName,
          );
        } catch (_) {
          // Tetap simpan hasil analisis & foto lokal meski upload cloud gagal.
        }
        if (_isDisposed) return null;
      }

      final record = SoilAnalysisRecord.fromPhotoAnalysis(
        id: recordId,
        analyzedAt: now,
        imagePath: storedPath,
        result: result,
      ).copyWith(cloudPhotoPath: uploadedCloudPath);

      try {
        _history = await _storageService.saveRecord(record);
      } catch (_) {
        if (uploadedCloudPath != null && uploadedCloudPath.isNotEmpty) {
          await CloudSyncService.instance.rollbackFailedPhotoSave(
            uploadedCloudPath: uploadedCloudPath,
          );
        }
        rethrow;
      }
      if (_isDisposed) return null;

      _currentResult = record;
      _isCurrentResultSaved = true;
      return record;
    } on SoilAiException catch (e) {
      if (_isDisposed) return null;
      _photoErrorMessage = e.message;
      return null;
    } catch (_) {
      if (_isDisposed) return null;
      _photoErrorMessage =
          'Gagal menganalisis foto tanah. Periksa koneksi lalu coba lagi.';
      return null;
    } finally {
      if (!_isDisposed) {
        _isAnalyzingPhoto = false;
        notifyListeners();
      }
    }
  }

  /// Mengulangi analisis foto tanah terakhir.
  Future<SoilAnalysisRecord?> retryLastPhoto() async {
    final bytes = _lastPhotoBytes;
    final name = _lastPhotoFileName;
    if (bytes == null || name == null) return null;
    return analyzeSoilPhoto(
      bytes: bytes,
      fileName: name,
      localPath: _lastPhotoPath,
    );
  }

  /// Menampilkan salah satu rekaman dari riwayat untuk ditinjau ulang.
  void selectHistoryRecord(SoilAnalysisRecord record) {
    if (_isDisposed) return;
    _currentResult = record;
    _isCurrentResultSaved = true;
    _photoErrorMessage = null;
    notifyListeners();
  }

  void clearPhotoError() {
    if (_isDisposed) return;
    _photoErrorMessage = null;
    notifyListeners();
  }

  void _setInputInternal(SoilInput nextInput) {
    _input = nextInput;
    _validationErrors = const [];
    _storageError = null;
    _currentResult = null;
    _isCurrentResultSaved = false;
    notifyListeners();
  }
}
