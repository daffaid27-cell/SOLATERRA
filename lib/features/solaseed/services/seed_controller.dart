import 'package:flutter/foundation.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/services/seed_ai_service.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Controller berbasis [ChangeNotifier] untuk mengelola alur analisis dan riwayat SOLASEED.
class SeedController extends ChangeNotifier {
  final SeedAiService _aiService;
  final bool _ownsAiService;
  final SeedStorageService _storage;
  final DateTime Function() _clock;

  List<SeedAnalysisRecord> _records = const [];
  SeedAnalysisRecord? _activeRecord;
  SpaceCropId _selectedCrop = SpaceCropId.cabaiMerahBesar;
  SeedSampleType _selectedSampleType = SeedSampleType.benihKering;
  bool _isLoadingHistory = false;
  bool _isAnalyzing = false;
  String? _retryingRecordId;
  String? _errorMessage;
  Uint8List? _lastPhotoBytes;
  String? _lastPhotoFileName;
  bool _isDisposed = false;
  int _token = 0;

  SeedController({
    SeedAiService? aiService,
    SeedStorageService? storageService,
    DateTime Function()? clock,
  })  : _aiService = aiService ?? SeedAiService(),
        _ownsAiService = aiService == null,
        _storage = storageService ?? const SeedStorageService(),
        _clock = clock ?? DateTime.now;

  List<SeedAnalysisRecord> get records => _records;
  SeedAnalysisRecord? get activeRecord => _activeRecord;
  SpaceCropId get selectedCrop => _selectedCrop;
  SeedSampleType get selectedSampleType => _selectedSampleType;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isAnalyzing => _isAnalyzing;
  String? get retryingRecordId => _retryingRecordId;
  bool get isBusy => _isAnalyzing || _retryingRecordId != null;
  String? get errorMessage => _errorMessage;
  Uint8List? get lastPhotoBytes => _lastPhotoBytes;
  bool get canRetryLastBytes =>
      _lastPhotoBytes != null && _lastPhotoFileName != null && !isBusy;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _token++;
    if (_ownsAiService) {
      _aiService.dispose();
    }
    super.dispose();
  }

  void selectCrop(SpaceCropId crop) {
    if (_selectedCrop == crop || isBusy) return;
    _selectedCrop = crop;
    notifyListeners();
  }

  void selectSampleType(SeedSampleType sampleType) {
    if (_selectedSampleType == sampleType || isBusy) return;
    _selectedSampleType = sampleType;
    notifyListeners();
  }

  void selectRecord(SeedAnalysisRecord record) {
    _activeRecord = record;
    _errorMessage =
        record.isFailed ? record.errorMessage : null;
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_isDisposed) return;
    final opToken = ++_token;
    _isLoadingHistory = true;
    notifyListeners();

    try {
      final loaded = await _storage.loadRecords();
      final activeCtx = await const CultivationContextService().loadContext();
      if (_isDisposed || opToken != _token) return;
      _records = loaded;
      if (activeCtx.updatedAt != null) {
        _selectedCrop = activeCtx.activeCropId;
      }
    } finally {
      if (!_isDisposed && opToken == _token) {
        _isLoadingHistory = false;
        notifyListeners();
      }
    }
  }

  /// Menganalisis foto benih/bibit secara otomatis dari bytes (Android & Web).
  Future<SeedAnalysisRecord?> analyzeSeedBytes({
    required Uint8List bytes,
    required String fileName,
    String? localPath,
  }) async {
    if (_isDisposed || isBusy) return null;
    final opToken = ++_token;
    final now = _clock();
    final recordId = 'seed_${now.microsecondsSinceEpoch}';

    _lastPhotoBytes = bytes;
    _lastPhotoFileName = fileName;

    final pendingRecord = SeedAnalysisRecord(
      id: recordId,
      plantType: 'Mendeteksi otomatis...',
      sampleType: SeedSampleType.tidakPasti,
      imagePath: localPath ?? '',
      createdAt: now,
      analysisStatus: SeedAnalysisStatus.analyzing,
    );

    _isAnalyzing = true;
    _errorMessage = null;
    _activeRecord = pendingRecord;
    _records = await _storage.upsertRecord(pendingRecord);
    if (_isDisposed || opToken != _token) return null;
    notifyListeners();

    return _executeAnalysis(
      pendingRecord,
      opToken: opToken,
      isRetry: false,
      bytes: bytes,
      fileName: fileName,
    );
  }

  Future<SeedAnalysisRecord?> analyzeImage(String imagePath) async {
    if (_isDisposed || isBusy) return null;
    final opToken = ++_token;
    final now = _clock();
    final recordId = 'seed_${now.microsecondsSinceEpoch}';

    final pendingRecord = SeedAnalysisRecord(
      id: recordId,
      plantType: 'Mendeteksi otomatis...',
      sampleType: SeedSampleType.tidakPasti,
      imagePath: imagePath,
      createdAt: now,
      analysisStatus: SeedAnalysisStatus.analyzing,
    );

    _isAnalyzing = true;
    _errorMessage = null;
    _activeRecord = pendingRecord;
    _records = await _storage.upsertRecord(pendingRecord);
    if (_isDisposed || opToken != _token) return null;
    notifyListeners();

    return _executeAnalysis(pendingRecord, opToken: opToken, isRetry: false);
  }

  Future<SeedAnalysisRecord?> retryRecord(SeedAnalysisRecord record) async {
    if (_isDisposed || isBusy) return null;
    final opToken = ++_token;
    final pendingRecord = record.copyWith(
      analysisStatus: SeedAnalysisStatus.analyzing,
      clearErrorMessage: true,
    );

    _retryingRecordId = record.id;
    _errorMessage = null;
    _activeRecord = pendingRecord;
    _records = await _storage.upsertRecord(pendingRecord);
    if (_isDisposed || opToken != _token) return null;
    notifyListeners();

    return _executeAnalysis(
      pendingRecord,
      opToken: opToken,
      isRetry: true,
      bytes: record.imagePath.isEmpty ? _lastPhotoBytes : null,
      fileName: record.imagePath.isEmpty ? _lastPhotoFileName : null,
    );
  }

  Future<SeedAnalysisRecord?> _executeAnalysis(
    SeedAnalysisRecord pendingRecord, {
    required int opToken,
    required bool isRetry,
    Uint8List? bytes,
    String? fileName,
  }) async {
    try {
      final result = (bytes != null && fileName != null)
          ? await _aiService.analyzeSeedBytes(
              bytes: bytes,
              fileName: fileName,
            )
          : await _aiService.analyzeSeedImage(
              imagePath: pendingRecord.imagePath,
            );
      if (_isDisposed || opToken != _token) return null;

      final nextStatus = result.isPhotoSufficient
          ? SeedAnalysisStatus.completed
          : SeedAnalysisStatus.photoInsufficient;

      var uploadedCloudPath = pendingRecord.cloudPhotoPath;
      if (bytes != null &&
          bytes.isNotEmpty &&
          (uploadedCloudPath == null || uploadedCloudPath.isEmpty) &&
          CloudSyncService.instance.isCloudReady) {
        try {
          uploadedCloudPath =
              await CloudSyncService.instance.uploadModulePhotoBytes(
            moduleName: 'solaseed',
            recordId: pendingRecord.id,
            bytes: bytes,
            fileName: fileName ?? 'seed.jpg',
            existingCloudPath: pendingRecord.cloudPhotoPath,
          );
        } catch (_) {
          // Tetap simpan hasil analisis & foto lokal jika upload cloud gagal.
        }
        if (_isDisposed || opToken != _token) return null;
      }

      final completedRecord = SeedAnalysisRecord(
        id: pendingRecord.id,
        plantType: result.identifiedPlant,
        sampleType: result.sampleType,
        imagePath: pendingRecord.imagePath,
        cloudPhotoPath: uploadedCloudPath,
        createdAt: pendingRecord.createdAt,
        analysisStatus: nextStatus,
        result: result,
      );
      try {
        _records = await _storage.upsertRecord(completedRecord);
      } catch (_) {
        if (uploadedCloudPath != pendingRecord.cloudPhotoPath) {
          await CloudSyncService.instance.rollbackFailedPhotoSave(
            uploadedCloudPath: uploadedCloudPath,
            preservedOldCloudPath: pendingRecord.cloudPhotoPath,
          );
        }
        rethrow;
      }
      if (uploadedCloudPath != null &&
          pendingRecord.cloudPhotoPath != null &&
          uploadedCloudPath != pendingRecord.cloudPhotoPath) {
        await CloudSyncService.instance.commitPhotoReplacement(
          oldCloudPath: pendingRecord.cloudPhotoPath,
          newCloudPath: uploadedCloudPath,
        );
      }
      if (_isDisposed || opToken != _token) return null;
      _activeRecord = completedRecord;
      return completedRecord;
    } catch (e) {
      if (_isDisposed || opToken != _token) return null;
      final message = e is SeedAiException
          ? e.message
          : 'Gagal menganalisis foto benih/bibit.';

      final failedRecord = pendingRecord.copyWith(
        analysisStatus: SeedAnalysisStatus.failed,
        errorMessage: message,
      );
      _records = await _storage.upsertRecord(failedRecord);
      if (_isDisposed || opToken != _token) return null;
      _activeRecord = failedRecord;
      _errorMessage = message;
      return failedRecord;
    } finally {
      if (!_isDisposed && opToken == _token) {
        if (isRetry) {
          _retryingRecordId = null;
        } else {
          _isAnalyzing = false;
        }
        notifyListeners();
      }
    }
  }

  Future<void> deleteRecord(String id) async {
    if (_isDisposed || isBusy) return;
    _records = await _storage.deleteRecord(id);
    if (_activeRecord?.id == id) {
      _activeRecord = null;
      _errorMessage = null;
    }
    notifyListeners();
  }
}
