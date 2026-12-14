import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/cloud_sync/services/photo_size_guard.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/pages/solacare_detail_page.dart';
import 'package:solaterra/features/solacare/services/care_ai_service.dart';
import 'package:solaterra/features/solacare/services/care_analysis_runner.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solacare/widgets/care_ui_components.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Halaman fitur SOLACARE untuk dokumentasi dan deteksi gangguan tanaman.
class SolacarePage extends StatefulWidget {
  final SpaceCropId? initialCropId;
  final String? linkedPlantName;
  final CareStorageService? storageService;
  final CareAiService? aiService;
  final CloudSyncService? cloudSyncService;
  final Future<XFile?> Function(ImageSource source)? imagePickerOverride;
  final Future<CrossPlatformPickedPhoto?> Function(ImageSource source)?
      onPickPhoto;

  const SolacarePage({
    super.key,
    this.initialCropId,
    this.linkedPlantName,
    this.storageService,
    this.aiService,
    this.cloudSyncService,
    this.imagePickerOverride,
    this.onPickPhoto,
  });

  @override
  State<SolacarePage> createState() => _SolacarePageState();
}

class _SolacarePageState extends State<SolacarePage> {
  static final List<Map<String, Object>> _plantOptions = [
    ...SolaterraCropCatalog.all.map(
      (crop) => <String, Object>{
        'name': crop.displayName,
        'icon': crop.icon,
        'color': crop.accentColor,
      },
    ),
    {
      'name': CareAiService.autoDetectLabel,
      'icon': Icons.auto_awesome_outlined,
      'color': CareColors.forestGreen,
    },
  ];

  final ImagePicker _picker = ImagePicker();
  late final CareStorageService _storageService =
      widget.storageService ?? CareStorageService();
  late final bool _ownsAiService = widget.aiService == null;
  late final CareAiService _aiService = widget.aiService ?? CareAiService();
  late final CloudSyncService _syncService =
      widget.cloudSyncService ?? CloudSyncService.instance;
  late final CareAnalysisRunner _analysisRunner = CareAnalysisRunner(
    aiService: _aiService,
    storageService: _storageService,
  );

  late String _selectedPlant =
      widget.initialCropId?.displayName ??
      SpaceCropId.cabaiMerahBesar.displayName;
  CrossPlatformPickedPhoto? _selectedPhoto;
  List<CareRecord> _records = [];
  bool _isLoading = true;
  bool _isPicking = false;
  bool _isAnalyzing = false;
  String? _retryingRecordId;

  bool get _isBusy =>
      _isPicking || _isAnalyzing || _retryingRecordId != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialCropId == null) {
      _loadActiveCropContext();
    }
    _loadSavedRecords(recoverInterrupted: true);
  }

  Future<void> _loadActiveCropContext() async {
    final ctx = await const CultivationContextService().loadContext();
    if (!mounted) return;
    setState(() {
      _selectedPlant = ctx.activeCropName;
    });
  }

  @override
  void dispose() {
    if (_ownsAiService) {
      _aiService.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSavedRecords({bool recoverInterrupted = false}) async {
    final loaded = await _analysisRunner.loadRecords(
      recoverInterrupted: recoverInterrupted,
    );
    if (!mounted) return;
    setState(() {
      _records = loaded;
      _isLoading = false;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isBusy) return;

    setState(() => _isPicking = true);
    try {
      CrossPlatformPickedPhoto? pickedPhoto;
      if (widget.onPickPhoto != null) {
        pickedPhoto = await widget.onPickPhoto!(source);
      } else {
        final XFile? picked = widget.imagePickerOverride != null
            ? await widget.imagePickerOverride!(source)
            : await _picker.pickImage(
                source: source,
                imageQuality: 85,
                maxWidth: 1600,
              );
        if (picked != null) {
          final bytes = (!kIsWeb && picked.path.trim().isNotEmpty
                  ? readLocalPhotoBytesIfExistsSync(picked.path)
                  : null) ??
              await picked.readAsBytes();
          if (bytes.isEmpty) {
            if (!mounted) return;
            showCareSnackBar(
              context,
              'File foto tidak dapat dibaca atau kosong.',
              isError: true,
            );
            return;
          }
          pickedPhoto = CrossPlatformPickedPhoto(
            bytes: bytes,
            fileName: picked.name.isNotEmpty ? picked.name : 'care_photo.jpg',
            localPath: kIsWeb ? null : picked.path,
          );
        }
      }

      if (!mounted) return;

      if (pickedPhoto == null) {
        showCareSnackBar(context, 'Pemilihan foto dibatalkan.');
        return;
      }

      try {
        pickedPhoto = await PhotoSizeGuard.preparePicked(pickedPhoto);
      } on PhotoTooLargeException catch (e) {
        if (!mounted) return;
        showCareSnackBar(context, e.message, isError: true);
        return;
      }
      if (!mounted) return;
      if (pickedPhoto.wasCompressed) {
        showCareSnackBar(
          context,
          'Foto dikompres otomatis dari ${_mbText(pickedPhoto.originalSizeBytes ?? 0)} MB menjadi ${_mbText(pickedPhoto.bytes.length)} MB agar dapat dianalisis.',
        );
      }

      final selected = pickedPhoto;
      setState(() => _selectedPhoto = selected);
    } on PlatformException catch (e) {
      if (!mounted) return;
      showCareSnackBar(context, _mapPickerError(e, source), isError: true);
    } catch (_) {
      if (!mounted) return;
      showCareSnackBar(
        context,
        'Terjadi kesalahan saat mengambil foto. Coba lagi.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  String _mbText(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  String _mapPickerError(PlatformException error, ImageSource source) {
    final code = error.code.toLowerCase();
    if (code.contains('camera_access_denied')) {
      return 'Izin akses kamera ditolak. Aktifkan izin kamera di pengaturan.';
    }
    if (code.contains('photo_access_denied')) {
      return 'Izin akses galeri ditolak. Aktifkan izin foto di pengaturan.';
    }
    if (source == ImageSource.camera) {
      return 'Kamera tidak tersedia atau gagal mengambil foto.';
    }
    return 'Gagal membuka galeri foto.';
  }

  Future<void> _handleAnalyzePlant() async {
    if (_isBusy) return;

    final photo = _selectedPhoto;
    if (photo == null) {
      showCareSnackBar(
        context,
        'Pilih atau ambil foto tanaman terlebih dahulu.',
        isError: true,
      );
      return;
    }

    setState(() => _isAnalyzing = true);
    try {
      final CareRecord initialRecord;
      String? cloudPhotoPath;
      try {
        final permanentPath = kIsWeb
            ? ''
            : photo.wasCompressed
                ? await _storageService.saveImageBytesPermanently(
                    photo.bytes,
                    fileName: photo.fileName,
                  )
                : (photo.localPath?.trim().isNotEmpty ?? false)
                    ? await _storageService.saveImagePermanently(
                        photo.localPath!,
                      )
                    : '';
        final recordId = DateTime.now().microsecondsSinceEpoch.toString();
        await _syncService.cacheSessionPhotoBytes(
          moduleName: 'solacare',
          recordId: recordId,
          bytes: photo.bytes,
          fileName: photo.fileName,
        );
        cloudPhotoPath = _syncService.isCloudReady
            ? await _syncService.uploadModulePhotoBytes(
                moduleName: 'solacare',
                recordId: recordId,
                bytes: photo.bytes,
                fileName: photo.fileName,
              )
            : null;

        final draftRecord = CareRecord(
          id: recordId,
          plantType: _selectedPlant,
          imagePath: permanentPath,
          cloudPhotoPath: cloudPhotoPath,
          createdAt: DateTime.now(),
          analysisStatus: 'Sedang Dianalisis',
        );

        final savedRecords = await _storageService.addRecord(draftRecord);
        if (!mounted) return;

        setState(() => _records = savedRecords);
        initialRecord = draftRecord;
      } catch (_) {
        if (cloudPhotoPath != null && cloudPhotoPath.isNotEmpty) {
          await _syncService.rollbackFailedPhotoSave(
            uploadedCloudPath: cloudPhotoPath,
          );
        }
        if (!mounted) return;
        showCareSnackBar(
          context,
          'Gagal menyimpan foto ke penyimpanan aplikasi.',
          isError: true,
        );
        return;
      }

      try {
        await _executeAnalysis(
          initialRecord,
          imageBytes: photo.bytes,
          fileName: photo.fileName,
          markPendingInStorage: false,
        );
      } finally {
        if (mounted) {
          setState(() => _selectedPhoto = null);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  Future<void> _retryRecordAnalysis(CareRecord record) async {
    if (_isBusy) return;

    setState(() => _retryingRecordId = record.id);
    try {
      await _executeAnalysis(record, markPendingInStorage: true);
    } finally {
      if (mounted) {
        setState(() => _retryingRecordId = null);
      }
    }
  }

  Future<void> _executeAnalysis(
    CareRecord targetRecord, {
    Uint8List? imageBytes,
    String fileName = 'plant.jpg',
    required bool markPendingInStorage,
  }) async {
    final outcome = await _analysisRunner.runOnExistingRecord(
      targetRecord,
      imageBytes: imageBytes,
      fileName: fileName,
      cloudSyncService: _syncService,
      markPendingInStorage: markPendingInStorage,
      onPendingSaved: _syncUpdatedRecord,
    );

    _syncUpdatedRecord(outcome.record);
    if (!mounted) return;

    showCareSnackBar(
      context,
      outcome.message,
      isError: !outcome.isSuccess,
    );

    if (outcome.isSuccess) {
      await _openRecordDetail(outcome.record);
    }
  }

  Future<void> _openRecordDetail(CareRecord record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SolacareDetailPage(
          record: record,
          runner: _analysisRunner,
          onRecordUpdated: _syncUpdatedRecord,
        ),
      ),
    );
    await _loadSavedRecords();
  }

  void _syncUpdatedRecord(CareRecord updatedRecord) {
    if (!mounted) return;
    final index = _records.indexWhere((item) => item.id == updatedRecord.id);
    if (index == -1) return;
    setState(() {
      final next = [..._records];
      next[index] = updatedRecord;
      _records = next;
    });
  }

  Future<void> _confirmDeleteRecord(CareRecord record) async {
    if (_isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Catatan SOLACARE?'),
          content: Text(
            'Foto dan catatan pemeriksaan ${record.plantType} akan dihapus dari penyimpanan lokal.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: CareColors.tomatoRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final updated = await _storageService.deleteRecord(record.id);
    if (!mounted) return;
    setState(() => _records = updated);
    showCareSnackBar(context, 'Catatan pemeriksaan berhasil dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solacare);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.primary,
        elevation: 0,
        title: Row(
          children: [
            SolaterraShapedLogo(
              assetPath: palette.assetPath,
              width: 28,
              height: 28,
              shadowColor: palette.primary,
              shadowOpacity: 0.24,
            ),
            const SizedBox(width: 8),
            Text(
              'SOLACARE',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: palette.primary,
              ),
            ),
          ],
        ),
      ),
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
          child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          _buildHeroCard(),
          const SizedBox(height: 22),
          _buildSectionTitle(
            'Pilih Jenis Tanaman',
            'Tentukan komoditas Solanaceae yang ingin diperiksa.',
          ),
          const SizedBox(height: 12),
          _buildPlantSelectorCard(),
          const SizedBox(height: 22),
          _buildSectionTitle(
            'Dokumentasi Foto Tanaman',
            'Ambil foto melalui kamera atau pilih dari galeri.',
          ),
          const SizedBox(height: 12),
          _buildPhotoCaptureCard(),
          const SizedBox(height: 24),
          _buildSectionTitle(
            'Riwayat Pemeriksaan',
            'Ketuk riwayat untuk melihat hasil analisis lengkap.',
          ),
          const SizedBox(height: 12),
          _buildRecordsSection(),
        ],
      ),
      ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [CareColors.forestGreen, Color(0xFF39744D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.health_and_safety,
            color: CareColors.potatoGold,
            size: 34,
          ),
          const SizedBox(height: 12),
          const Text(
            'Deteksi Gangguan Tanaman',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Dokumentasikan kondisi daun, batang, atau buah untuk menganalisis kemungkinan hama, penyakit, serta rekomendasi penanganannya.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${_records.length} foto pemeriksaan tersimpan',
            style: const TextStyle(
              color: CareColors.potatoGold,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: CareColors.forestGreen,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildPlantSelectorCard() {
    final isAutoMode = _selectedPlant == CareAiService.autoDetectLabel;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _plantOptions.map((plant) {
              final name = plant['name'] as String;
              final icon = plant['icon'] as IconData;
              final color = plant['color'] as Color;
              final isSelected = _selectedPlant == name;

              return ChoiceChip(
                selected: isSelected,
                onSelected: _isBusy
                    ? null
                    : (_) => setState(() => _selectedPlant = name),
                avatar: Icon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.white : color,
                ),
                label: Text(name),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: isSelected ? Colors.white : CareColors.forestGreen,
                ),
                selectedColor: CareColors.forestGreen,
                backgroundColor: CareColors.botanicalCream,
                side: BorderSide(
                  color: isSelected
                      ? CareColors.forestGreen
                      : CareColors.forestGreen.withValues(alpha: 0.2),
                ),
                showCheckmark: false,
              );
            }).toList(),
          ),
          if (isAutoMode) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: CareColors.disclaimerBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.auto_awesome_outlined,
                    size: 16,
                    color: CareColors.forestGreen,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode Deteksi Otomatis: AI akan mengenali komoditas Solanaceae (Cabai Merah Besar, Cabai Rawit, Tomat Determinate, Tomat Indeterminate, Terong Ungu, Kentang Konsumsi, atau Paprika) terlebih dahulu sebelum menganalisis kondisinya.',
                      style: TextStyle(
                        color: CareColors.forestGreen,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoCaptureCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPreviewBox(),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isBusy ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Kamera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CareColors.forestGreen,
                    side: const BorderSide(color: CareColors.forestGreen),
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isBusy ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CareColors.forestGreen,
                    side: const BorderSide(color: CareColors.forestGreen),
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _isBusy ? null : _handleAnalyzePlant,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.biotech_outlined),
            label: Text(
              _isAnalyzing ? 'Menganalisis tanaman...' : 'Analisis Tanaman',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: CareColors.forestGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBox() {
    final photo = _selectedPhoto;
    if (photo == null) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: CareColors.botanicalCream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: CareColors.forestGreen.withValues(alpha: 0.2),
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_a_photo_outlined,
              size: 46,
              color: CareColors.leafGreen,
            ),
            SizedBox(height: 10),
            Text(
              'Belum ada foto dipilih',
              style: TextStyle(
                color: CareColors.forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Gunakan tombol Kamera atau Galeri di bawah.',
              style: TextStyle(color: Colors.black54, fontSize: 11),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CareLocalImage(
            path: photo.localPath ?? '',
            memoryBytes: photo.bytes,
            height: 220,
          ),
        ),
        if (!_isAnalyzing)
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _isBusy
                    ? null
                    : () => setState(() => _selectedPhoto = null),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecordsSection() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: CircularProgressIndicator(color: CareColors.forestGreen),
        ),
      );
    }

    if (_records.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.health_and_safety_outlined,
              size: 52,
              color: CareColors.leafGreen,
            ),
            SizedBox(height: 12),
            Text(
              'Belum Ada Foto Pemeriksaan',
              style: TextStyle(
                color: CareColors.forestGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Foto yang disimpan lewat Analisis Tanaman akan muncul di sini dan dapat dibuka kembali kapan saja.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black54,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _records.map(_buildRecordCard).toList(),
    );
  }

  Widget _buildRecordCard(CareRecord record) {
    final isRetryingThis = _retryingRecordId == record.id;
    final canRetry = record.analysisStatus == 'Gagal Analisis' ||
        record.analysisStatus == 'Menunggu Analisis' ||
        record.analysisStatus == 'Tidak Yakin' ||
        (record.analysisStatus == 'Sedang Dianalisis' && !isRetryingThis);

    final titleText = formatCarePlantTitle(
      selectedPlantType: record.plantType,
      autoDetectLabel: CareAiService.autoDetectLabel,
      detectedPlantType: record.analysisResult?.detectedPlantType,
      isPlantUncertain: record.analysisResult?.isPlantUncertain ?? false,
    );

    final subtitleText = record.analysisResult?.conditionName ??
        (record.errorMessage?.trim().isNotEmpty == true
            ? record.errorMessage!
            : null);

    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: _isBusy ? null : () => _openRecordDetail(record),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 68,
                height: 68,
                child: CareLocalImage(
                  path: record.imagePath,
                  cloudPhotoPath: record.cloudPhotoPath,
                  cacheModule: 'solacare',
                  cacheRecordId: record.id,
                  height: 68,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleText,
                    style: const TextStyle(
                      color: CareColors.forestGreen,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (subtitleText != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: record.analysisStatus == 'Gagal Analisis'
                            ? CareColors.tomatoRed
                            : Colors.black87,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Text(
                    formatCareDateTime(record.createdAt),
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  CareStatusBadge(
                    status: record.analysisStatus,
                    compact: true,
                  ),
                ],
              ),
            ),
            if (isRetryingThis)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: CareColors.forestGreen,
                  ),
                ),
              )
            else ...[
              if (canRetry)
                IconButton(
                  tooltip: 'Analisis Ulang',
                  onPressed:
                      _isBusy ? null : () => _retryRecordAnalysis(record),
                  icon: const Icon(
                    Icons.refresh,
                    color: CareColors.forestGreen,
                  ),
                ),
              IconButton(
                tooltip: 'Hapus',
                onPressed: _isBusy ? null : () => _confirmDeleteRecord(record),
                icon: const Icon(
                  Icons.delete_outline,
                  color: CareColors.tomatoRed,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
