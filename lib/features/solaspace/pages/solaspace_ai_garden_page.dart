import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/cloud_sync/services/photo_size_guard.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_result_page.dart';
import 'package:solaterra/features/solaspace/services/garden_ai_service.dart';
import 'package:solaterra/features/solaspace/services/garden_analysis_runner.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/garden_recommendation_widgets.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

/// Halaman utama AI Smart Garden Planner di dalam SOLASPACE.
///
/// Dirancang murni berbasis foto lokasi (Ambil Foto, Pilih Foto, preview,
/// tombol Analisis Lokasi dengan AI, serta riwayat analisis AI). Seluruh input
/// teknis manual dipisahkan sepenuhnya ke halaman Perencanaan Manual.
class SolaspaceAiGardenPage extends StatefulWidget {
  final GardenStorageService? storageService;
  final GardenAiService? aiService;
  final CloudSyncService? cloudSyncService;
  final Future<XFile?> Function(ImageSource source)? imagePickerOverride;
  final Future<CrossPlatformPickedPhoto?> Function(ImageSource source)?
      onPickPhoto;

  const SolaspaceAiGardenPage({
    super.key,
    this.storageService,
    this.aiService,
    this.cloudSyncService,
    this.imagePickerOverride,
    this.onPickPhoto,
  });

  @override
  State<SolaspaceAiGardenPage> createState() => _SolaspaceAiGardenPageState();
}

class _SolaspaceAiGardenPageState extends State<SolaspaceAiGardenPage> {
  final ImagePicker _picker = ImagePicker();

  late final GardenStorageService _storageService;
  late final GardenAiService _aiService;
  late final CloudSyncService _syncService;
  late final bool _ownsAiService;
  late final GardenAnalysisRunner _runner;

  CrossPlatformPickedPhoto? _selectedPhoto;
  List<GardenPlanRecord> _records = const [];
  List<String> _formErrors = const [];
  bool _isLoadingHistory = true;
  bool _isPicking = false;
  bool _isAnalyzing = false;
  String? _retryingRecordId;

  bool get _isBusy => _isPicking || _isAnalyzing || _retryingRecordId != null;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? const GardenStorageService();
    _ownsAiService = widget.aiService == null;
    _aiService = widget.aiService ?? GardenAiService();
    _syncService = widget.cloudSyncService ?? CloudSyncService.instance;
    _runner = GardenAnalysisRunner(
      aiService: _aiService,
      storageService: _storageService,
    );
    _loadHistory(recoverInterrupted: true);
  }

  @override
  void dispose() {
    if (_ownsAiService) {
      _aiService.dispose();
    }
    super.dispose();
  }

  Future<void> _loadHistory({bool recoverInterrupted = false}) async {
    final loaded = await _runner.loadRecords(
      recoverInterrupted: recoverInterrupted,
    );
    if (!mounted) return;
    setState(() {
      _records = loaded;
      _isLoadingHistory = false;
    });
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              isError ? SpaceColors.tomatoRed : SpaceColors.forestGreen,
        ),
      );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isBusy) return;

    setState(() {
      _isPicking = true;
      _formErrors = const [];
    });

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
            _showSnack('File foto tidak dapat diakses atau kosong.', isError: true);
            return;
          }
          pickedPhoto = CrossPlatformPickedPhoto(
            bytes: bytes,
            fileName: picked.name.isNotEmpty ? picked.name : 'garden_photo.jpg',
            localPath: kIsWeb ? null : picked.path,
          );
        }
      }

      if (!mounted) return;

      if (pickedPhoto == null) {
        _showSnack('Pemilihan foto dibatalkan.');
        return;
      }

      try {
        pickedPhoto = await PhotoSizeGuard.preparePicked(pickedPhoto);
      } on PhotoTooLargeException catch (e) {
        if (!mounted) return;
        _showSnack(e.message, isError: true);
        return;
      }
      if (!mounted) return;
      if (pickedPhoto.wasCompressed) {
        final from = ((pickedPhoto.originalSizeBytes ?? 0) / (1024 * 1024))
            .toStringAsFixed(1);
        final to =
            (pickedPhoto.bytes.length / (1024 * 1024)).toStringAsFixed(1);
        _showSnack(
          'Foto dikompres otomatis dari $from MB menjadi $to MB agar dapat dianalisis.',
        );
      }

      final selected = pickedPhoto;
      setState(() {
        _selectedPhoto = selected;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final code = e.code.toLowerCase();
      if (code.contains('camera_access_denied')) {
        _showSnack(
          'Izin kamera ditolak. Aktifkan izin kamera di pengaturan perangkat.',
          isError: true,
        );
      } else if (code.contains('photo_access_denied')) {
        _showSnack(
          'Izin galeri ditolak. Aktifkan izin foto di pengaturan perangkat.',
          isError: true,
        );
      } else {
        _showSnack(
          source == ImageSource.camera
              ? 'Kamera tidak tersedia atau gagal mengambil foto.'
              : 'Gagal membuka galeri foto.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'Terjadi kesalahan saat memilih foto. Coba lagi.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  void _removeSelectedImage() {
    if (_isBusy) return;
    setState(() {
      _selectedPhoto = null;
    });
  }

  Future<void> _submitAnalysis() async {
    if (_isBusy) return;

    final picked = _selectedPhoto;
    if (picked == null) {
      setState(() {
        _formErrors = const [
          'Foto lokasi wajib diambil atau dipilih terlebih dahulu.',
        ];
      });
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _formErrors = const [];
    });

    try {
      final GardenPlanRecord draftRecord;
      String? cloudPhotoPath;
      try {
        final permanentPath = kIsWeb
            ? ''
            : picked.wasCompressed
                ? await _storageService.saveImageBytesPermanently(
                    picked.bytes,
                    fileName: picked.fileName,
                  )
                : (picked.localPath?.trim().isNotEmpty ?? false)
                    ? await _storageService.saveImagePermanently(
                        picked.localPath!,
                      )
                    : '';
        final now = DateTime.now();
        final recordId = now.microsecondsSinceEpoch.toString();
        await _syncService.cacheSessionPhotoBytes(
          moduleName: 'solaspace',
          recordId: recordId,
          bytes: picked.bytes,
          fileName: picked.fileName,
        );
        cloudPhotoPath = _syncService.isCloudReady
            ? await _syncService.uploadModulePhotoBytes(
                moduleName: 'solaspace',
                recordId: recordId,
                bytes: picked.bytes,
                fileName: picked.fileName,
              )
            : null;

        draftRecord = GardenPlanRecord(
          id: recordId,
          title: 'Analisis Kebun (Deteksi AI)',
          imagePath: permanentPath,
          cloudPhotoPath: cloudPhotoPath,
          createdAt: now,
          input: const GardenPlannerInput(),
          analysisStatus: GardenAnalysisStatus.analyzing,
        );

        final saved = await _storageService.addRecord(draftRecord);
        if (!mounted) return;
        setState(() => _records = saved);
      } catch (_) {
        if (cloudPhotoPath != null && cloudPhotoPath.isNotEmpty) {
          await _syncService.rollbackFailedPhotoSave(
            uploadedCloudPath: cloudPhotoPath,
          );
        }
        if (!mounted) return;
        _showSnack(
          'Gagal menyimpan foto lokasi ke penyimpanan perangkat.',
          isError: true,
        );
        return;
      }

      try {
        await _executeAndOpenResult(
          draftRecord,
          imageBytes: picked.bytes,
          fileName: picked.fileName,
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

  Future<void> _retryRecord(GardenPlanRecord record) async {
    if (_isBusy) return;
    setState(() => _retryingRecordId = record.id);
    try {
      await _executeAndOpenResult(record, markPendingInStorage: true);
    } finally {
      if (mounted) {
        setState(() => _retryingRecordId = null);
      }
    }
  }

  Future<void> _executeAndOpenResult(
    GardenPlanRecord target, {
    Uint8List? imageBytes,
    String fileName = 'garden.jpg',
    required bool markPendingInStorage,
  }) async {
    final outcome = await _runner.runOnExistingRecord(
      target,
      imageBytes: imageBytes,
      fileName: fileName,
      cloudSyncService: _syncService,
      markPendingInStorage: markPendingInStorage,
      onPendingSaved: _syncRecordInMemory,
    );

    _syncRecordInMemory(outcome.record);
    if (!mounted) return;

    _showSnack(outcome.message, isError: !outcome.isSuccess);

    if (outcome.isSuccess) {
      await _openResult(outcome.record);
    }
  }

  void _syncRecordInMemory(GardenPlanRecord updated) {
    if (!mounted) return;
    final idx = _records.indexWhere((r) => r.id == updated.id);
    if (idx == -1) return;
    setState(() {
      final copy = [..._records];
      copy[idx] = updated;
      _records = copy;
    });
  }

  Future<void> _openResult(GardenPlanRecord record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SolaspaceAiGardenResultPage(
          record: record,
          runner: _runner,
          storageService: _storageService,
          cloudSyncService: _syncService,
          onRecordUpdated: _syncRecordInMemory,
        ),
      ),
    );
    await _loadHistory();
  }

  Future<void> _confirmAndDelete(GardenPlanRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Hapus Riwayat AI?',
          style: TextStyle(
            color: SpaceColors.forestGreen,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        content: Text(
          'Riwayat "${record.title}" beserta foto lokalnya akan dihapus dari perangkat.',
          style: const TextStyle(fontSize: 12.5, height: 1.45),
        ),
        actions: [
          TextButton(
            key: const Key('garden_delete_cancel_button'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('garden_delete_confirm_button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: SpaceColors.tomatoRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final updated = await _storageService.deleteRecord(record.id);
    if (!mounted) return;
    setState(() => _records = updated);
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpaceColors.botanicalCream,
      appBar: AppBar(
        backgroundColor: SpaceColors.botanicalCream,
        foregroundColor: SpaceColors.forestGreen,
        title: const Text(
          'AI Smart Garden Planner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          _buildIntroBanner(),
          const SizedBox(height: 16),
          _buildPhotoCard(),
          if (_formErrors.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildFormErrorsBox(),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('garden_form_submit_button'),
              onPressed: _isBusy ? null : _submitAnalysis,
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.forestGreen,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    SpaceColors.forestGreen.withValues(alpha: 0.5),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isAnalyzing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome, size: 20),
              label: Text(
                _isAnalyzing
                    ? 'Menganalisis Lokasi dengan AI...'
                    : 'Analisis Lokasi dengan AI',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildHistorySection(),
        ],
      ),
    );
  }

  Widget _buildIntroBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [SpaceColors.forestGreen, SpaceColors.forestGreenLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.auto_awesome,
            color: SpaceColors.potatoGold,
            size: 26,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analisis Kebun Otomatis dari Foto',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Cukup potret atau pilih foto lokasi. AI akan mengenali jenis '
                  'lokasi, estimasi dimensi, pencahayaan, potensi listrik & air, '
                  'sistem kebun, serta 7 komoditas Solanaceae secara otomatis. '
                  'Hal yang tidak tampak pada foto ditandai belum diketahui.',
                  style: TextStyle(
                    color: Color(0xFFDDEBDD),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard() {
    final picked = _selectedPhoto;

    return GardenSectionCard(
      title: 'Foto Lokasi',
      subtitle:
          'Ambil foto area dengan sudut cukup lebar agar kondisi ruang, lantai, '
          'pencahayaan, dan lingkungan sekitar terlihat jelas.',
      icon: Icons.photo_camera_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (picked != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                key: const Key('garden_form_photo_preview'),
                width: double.infinity,
                height: 200,
                child: CloudPhotoImage(
                  localPath: picked.localPath,
                  memoryBytes: picked.bytes,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  placeholder: Container(
                    color: SpaceColors.infoBackground,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.image_outlined,
                      size: 38,
                      color: SpaceColors.forestGreen,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('garden_form_replace_gallery_button'),
                    onPressed:
                        _isBusy ? null : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                    label: const Text('Ganti Foto'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('garden_form_remove_photo_button'),
                  onPressed: _isBusy ? null : _removeSelectedImage,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SpaceColors.tomatoRed,
                    side: const BorderSide(color: SpaceColors.tomatoRed),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 17),
                  label: const Text('Hapus'),
                ),
              ],
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
              decoration: BoxDecoration(
                color: SpaceColors.botanicalCream,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SpaceColors.forestGreen.withValues(alpha: 0.2),
                ),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: 36,
                    color: SpaceColors.forestGreen,
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Belum ada foto lokasi dipilih',
                    style: TextStyle(
                      color: SpaceColors.forestGreen,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  key: const Key('garden_form_camera_button'),
                  onPressed:
                      _isBusy ? null : () => _pickImage(ImageSource.camera),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SpaceColors.forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text(
                    'Ambil Foto',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('garden_form_gallery_button'),
                  onPressed:
                      _isBusy ? null : () => _pickImage(ImageSource.gallery),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SpaceColors.forestGreen,
                    side: const BorderSide(color: SpaceColors.forestGreen),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text(
                    'Pilih Foto',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormErrorsBox() {
    return Container(
      key: const Key('garden_form_errors_box'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2F1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SpaceColors.tomatoRed.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Foto Lokasi Diperlukan',
            style: TextStyle(
              color: SpaceColors.tomatoRed,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 6),
          GardenBulletList(
            items: _formErrors,
            bulletColor: SpaceColors.tomatoRed,
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Riwayat Analisis AI',
                style: TextStyle(
                  color: SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            Text(
              '${_records.length} catatan',
              style: const TextStyle(color: Colors.black54, fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_isLoadingHistory)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: SpaceColors.forestGreen),
            ),
          )
        else if (_records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              children: [
                Icon(Icons.history_rounded, color: Colors.black38, size: 30),
                SizedBox(height: 8),
                Text(
                  'Belum ada riwayat AI Smart Garden Planner.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Unggah foto lokasi dan tekan Analisis Lokasi dengan AI untuk '
                  'menyimpan rekomendasi kebun pertama Anda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 11.5),
                ),
              ],
            ),
          )
        else
          ..._records.map(_buildHistoryCard),
      ],
    );
  }

  Widget _buildHistoryCard(GardenPlanRecord record) {
    final isRetryingThis = _retryingRecordId == record.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: InkWell(
        key: Key('garden_history_card_${record.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openResult(record),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: CloudPhotoImage(
                        localPath: record.imagePath,
                        cloudPhotoPath: record.cloudPhotoPath,
                        cacheModule: 'solaspace',
                        cacheRecordId: record.id,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        placeholder: _buildThumbPlaceholder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.title,
                          style: const TextStyle(
                            color: SpaceColors.forestGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        if (record.result != null)
                          Text(
                            record.result!.recommendedSystem.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else if (record.errorMessage != null)
                          Text(
                            record.errorMessage!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpaceColors.tomatoRed,
                              fontSize: 11,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            GardenStatusBadge(status: record.analysisStatus),
                            Text(
                              _formatDate(record.createdAt),
                              style: const TextStyle(
                                color: Colors.black45,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Divider(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (record.isFailed)
                    TextButton.icon(
                      key: Key('garden_history_retry_${record.id}'),
                      onPressed: _isBusy ? null : () => _retryRecord(record),
                      icon: isRetryingThis
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: SpaceColors.forestGreen,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text(
                        'Coba Lagi',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  TextButton.icon(
                    key: Key('garden_history_delete_${record.id}'),
                    onPressed: _isBusy ? null : () => _confirmAndDelete(record),
                    style: TextButton.styleFrom(
                      foregroundColor: SpaceColors.tomatoRed,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: const Text('Hapus', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbPlaceholder() {
    return Container(
      color: SpaceColors.infoBackground,
      alignment: Alignment.center,
      child: const Icon(
        Icons.yard_outlined,
        color: SpaceColors.forestGreen,
        size: 24,
      ),
    );
  }
}
