import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/cloud_sync/services/photo_size_guard.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_visualization_models.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/garden_recommendation_widgets.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

enum _BeforeAfterViewMode { slider, beforeOnly, afterOnly }

/// Halaman perbandingan AI Garden Visualization — Before & After.
///
/// Mengirim foto asli + rekomendasi kebun ke `/garden-visualize`, menyimpan
/// hasil gambar secara permanen di folder `solaspace_garden_visualizations/`,
/// dan menampilkan perbandingan interaktif dengan slider serta label wajib
/// `VISUALISASI KONSEP — BUKAN DESAIN TEKNIK FINAL`.
class SolaspaceGardenBeforeAfterPage extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenVisualizationService? visualizationService;
  final GardenVisualizationStorageService? storageService;
  final CloudSyncService? cloudSyncService;
  final Future<XFile?> Function(ImageSource source)? imagePickerOverride;
  final Future<CrossPlatformPickedPhoto?> Function(ImageSource source)?
      onPickPhoto;

  const SolaspaceGardenBeforeAfterPage({
    super.key,
    required this.record,
    this.visualizationService,
    this.storageService,
    this.cloudSyncService,
    this.imagePickerOverride,
    this.onPickPhoto,
  });

  @override
  State<SolaspaceGardenBeforeAfterPage> createState() =>
      _SolaspaceGardenBeforeAfterPageState();
}

class _SolaspaceGardenBeforeAfterPageState
    extends State<SolaspaceGardenBeforeAfterPage> {
  final ImagePicker _picker = ImagePicker();
  late final GardenVisualizationService _service;
  late final bool _ownsService;
  late final GardenVisualizationStorageService _storage;
  late final CloudSyncService _syncService;

  CrossPlatformPickedPhoto? _customBeforePhoto;
  GardenVisualizationRecord? _savedViz;
  bool _isLoadingSaved = true;
  bool _isGenerating = false;
  bool _isSavingCopy = false;
  String? _errorMessage;
  double _sliderPosition = 0.5;
  _BeforeAfterViewMode _viewMode = _BeforeAfterViewMode.slider;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.visualizationService == null;
    _service = widget.visualizationService ?? GardenVisualizationService();
    _storage =
        widget.storageService ?? const GardenVisualizationStorageService();
    _syncService = widget.cloudSyncService ?? CloudSyncService.instance;
    _loadExistingVisualization();
  }

  @override
  void dispose() {
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExistingVisualization() async {
    final existing = await _storage.loadByGardenRecordId(widget.record.id);
    if (!mounted) return;
    final hasLocalAfter = !kIsWeb &&
        existing != null &&
        existing.afterImagePath.isNotEmpty &&
        localPhotoFileExistsSync(existing.afterImagePath);
    final hasCachedAfter = existing != null &&
        SessionPhotoMemoryCache.instance.getBytes(
              userId: _syncService.effectiveUserId,
              moduleName: 'solaspace_viz_after',
              recordId: existing.id,
            ) !=
            null;
    final hasCloudAfter =
        existing?.cloudAfterPhotoPath?.trim().isNotEmpty ?? false;
    final hasValidAfter =
        existing != null && (hasLocalAfter || hasCachedAfter || hasCloudAfter);
    setState(() {
      _savedViz = hasValidAfter ? existing : null;
      _isLoadingSaved = false;
    });
  }

  Future<void> _pickBeforePhoto(ImageSource source) async {
    if (_isGenerating) return;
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
          if (bytes.isNotEmpty) {
            pickedPhoto = CrossPlatformPickedPhoto(
              bytes: bytes,
              fileName:
                  picked.name.isNotEmpty ? picked.name : 'before_garden.jpg',
              localPath: kIsWeb ? null : picked.path,
            );
          }
        }
      }
      if (!mounted || pickedPhoto == null) return;
      try {
        pickedPhoto = await PhotoSizeGuard.preparePicked(pickedPhoto);
      } on PhotoTooLargeException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: SpaceColors.tomatoRed,
          ),
        );
        return;
      }
      if (!mounted) return;
      final selectedBefore = pickedPhoto;
      if (selectedBefore.wasCompressed) {
        final from = ((selectedBefore.originalSizeBytes ?? 0) / (1024 * 1024))
            .toStringAsFixed(1);
        final to = (selectedBefore.bytes.length / (1024 * 1024))
            .toStringAsFixed(1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Foto dikompres otomatis dari $from MB menjadi $to MB agar dapat dianalisis.',
            ),
            backgroundColor: SpaceColors.forestGreen,
          ),
        );
      }
      setState(() {
        _customBeforePhoto = selectedBefore;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memilih foto lokasi sebelum visualisasi.'),
          backgroundColor: SpaceColors.tomatoRed,
        ),
      );
    }
  }

  Future<void> _generateVisualization() async {
    if (_isGenerating) return;
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final resolvedBefore = _customBeforePhoto != null
          ? CachedPhotoEntry(
              bytes: _customBeforePhoto!.bytes,
              fileName: _customBeforePhoto!.fileName,
            )
          : await _syncService.resolvePhotoBytes(
              localPath: widget.record.imagePath,
              cloudPhotoPath: widget.record.cloudPhotoPath,
              cacheModule: 'solaspace',
              cacheRecordId: widget.record.id,
            );

      final response = await _service.generateBeforeAfterVisualization(
        record: widget.record,
        beforeImageBytes: resolvedBefore?.bytes,
        fileName: resolvedBefore?.fileName ?? 'before.jpg',
        cloudSyncService: _syncService,
      );

      final savedAfterPath = await _storage.saveVisualizationImageBytes(
        gardenRecordId: widget.record.id,
        bytes: response.imageBytes,
        mimeType: response.mimeType,
      );

      final vizId = DateTime.now().microsecondsSinceEpoch.toString();
      if (resolvedBefore != null && resolvedBefore.bytes.isNotEmpty) {
        await _syncService.cacheSessionPhotoBytes(
          moduleName: 'solaspace_viz_before',
          recordId: vizId,
          bytes: resolvedBefore.bytes,
          fileName: resolvedBefore.fileName,
        );
      }
      await _syncService.cacheSessionPhotoBytes(
        moduleName: 'solaspace_viz_after',
        recordId: vizId,
        bytes: response.imageBytes,
        fileName: 'viz_after.${response.mimeType.contains('jpeg') ? 'jpg' : 'png'}',
      );

      String? cloudBeforePath = widget.record.cloudPhotoPath;
      String? cloudAfterPath;
      String? uploadWarning;
      if (_syncService.isCloudReady) {
        if (resolvedBefore != null && resolvedBefore.bytes.isNotEmpty) {
          cloudBeforePath = await _syncService.uploadModulePhotoBytes(
            moduleName: 'solaspace_viz_before',
            recordId: vizId,
            bytes: resolvedBefore.bytes,
            fileName: resolvedBefore.fileName,
            existingCloudPath: cloudBeforePath,
            onError: (msg) => uploadWarning = msg,
          );
        }
        cloudAfterPath = await _syncService.uploadModulePhotoBytes(
          moduleName: 'solaspace_viz_after',
          recordId: vizId,
          bytes: response.imageBytes,
          fileName:
              'viz_after.${response.mimeType.contains('jpeg') ? 'jpg' : 'png'}',
          onError: (msg) => uploadWarning ??= msg,
        );
      }

      final beforePath = _customBeforePhoto?.localPath ?? widget.record.imagePath;
      final vizRecord = GardenVisualizationRecord(
        id: vizId,
        gardenRecordId: widget.record.id,
        beforeImagePath: beforePath,
        afterImagePath: savedAfterPath,
        cloudBeforePhotoPath: cloudBeforePath,
        cloudAfterPhotoPath: cloudAfterPath,
        createdAt: DateTime.now(),
        systemName: widget.record.result?.recommendedSystem.name ??
            'Sistem Kebun Rekomendasi',
        changeDescription: response.changeDescription,
        modelUsed: response.modelUsed,
        conceptLabel: response.conceptLabel,
      );

      final previousViz = _savedViz;
      try {
        await _storage.upsertVisualization(vizRecord);
      } catch (_) {
        if (cloudBeforePath != null &&
            cloudBeforePath != widget.record.cloudPhotoPath &&
            cloudBeforePath != previousViz?.cloudBeforePhotoPath) {
          await _syncService.rollbackFailedPhotoSave(
            uploadedCloudPath: cloudBeforePath,
            preservedOldCloudPath: previousViz?.cloudBeforePhotoPath,
          );
        }
        if (cloudAfterPath != null &&
            cloudAfterPath != previousViz?.cloudAfterPhotoPath) {
          await _syncService.rollbackFailedPhotoSave(
            uploadedCloudPath: cloudAfterPath,
            preservedOldCloudPath: previousViz?.cloudAfterPhotoPath,
          );
        }
        rethrow;
      }
      if (previousViz != null) {
        await _syncService.commitPhotoReplacement(
          oldCloudPath: previousViz.cloudBeforePhotoPath,
          newCloudPath: cloudBeforePath,
        );
        await _syncService.commitPhotoReplacement(
          oldCloudPath: previousViz.cloudAfterPhotoPath,
          newCloudPath: cloudAfterPath,
        );
      }
      if (!mounted) return;

      setState(() {
        _savedViz = vizRecord;
        _sliderPosition = 0.5;
        _viewMode = _BeforeAfterViewMode.slider;
      });
      final successText = (uploadWarning != null &&
              (cloudAfterPath == null || cloudAfterPath.isEmpty))
          ? 'Visualisasi kebun Before–After dibuat (tersimpan lokal, menunggu sinkronisasi cloud).'
          : 'Visualisasi kebun Before–After berhasil dibuat!';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(successText),
            backgroundColor: SpaceColors.forestGreen,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      final message = error is GardenVisualizationException
          ? error.message
          : 'Gagal membuat visualisasi kebun AI. Silakan coba lagi.';
      setState(() => _errorMessage = message);
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Future<void> _saveImageCopy() async {
    final viz = _savedViz;
    if (viz == null || _isSavingCopy) return;

    setState(() => _isSavingCopy = true);
    try {
      if (kIsWeb) {
        final resolvedAfter = await _syncService.resolvePhotoBytes(
          localPath: viz.afterImagePath,
          cloudPhotoPath: viz.cloudAfterPhotoPath,
          cacheModule: 'solaspace_viz_after',
          cacheRecordId: viz.id,
        );
        if (resolvedAfter == null || resolvedAfter.bytes.isEmpty) {
          throw const FormatException('Bytes gambar visualisasi belum tersedia.');
        }
        final exportName = await _storage.saveUserExportCopy(
          sourceImagePath: viz.afterImagePath,
          gardenRecordId: widget.record.id,
          memoryBytes: resolvedAfter.bytes,
        );
        await XFile.fromData(
          resolvedAfter.bytes,
          mimeType: exportName.endsWith('.jpg') ? 'image/jpeg' : 'image/png',
          name: exportName,
        ).saveTo(exportName);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Gambar visualisasi diunduh: $exportName'),
              backgroundColor: SpaceColors.forestGreen,
            ),
          );
        return;
      }

      final exportedPath = await _storage.saveUserExportCopy(
        sourceImagePath: viz.afterImagePath,
        gardenRecordId: widget.record.id,
      );
      if (!mounted) return;
      final fileName = exportedPath.split(RegExp(r'[/\\]')).last;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gambar visualisasi tersimpan: $fileName'),
            backgroundColor: SpaceColors.forestGreen,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menyimpan salinan gambar visualisasi.'),
          backgroundColor: SpaceColors.tomatoRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingCopy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final systemName = _savedViz?.systemName ??
        widget.record.result?.recommendedSystem.name ??
        'Sistem Kebun Rekomendasi';

    return Scaffold(
      backgroundColor: SpaceColors.botanicalCream,
      appBar: AppBar(
        backgroundColor: SpaceColors.botanicalCream,
        foregroundColor: SpaceColors.forestGreen,
        title: const Text(
          'Visualisasi Before–After',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          _buildConceptLabelBanner(),
          const SizedBox(height: 14),
          if (_isLoadingSaved)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(color: SpaceColors.forestGreen),
              ),
            )
          else if (_savedViz != null) ...[
            _buildComparisonCard(_savedViz!),
            const SizedBox(height: 14),
            _buildActionButtonsRow(),
          ] else
            _buildInitialGenerateCard(),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            _buildErrorCard(_errorMessage!),
          ],
          const SizedBox(height: 14),
          GardenSectionCard(
            key: const Key('garden_viz_system_card'),
            title: 'Sistem Kebun yang Dipilih',
            icon: Icons.grid_view_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  systemName,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                if (widget.record.result?.recommendedSystem.suitabilityReason
                        .isNotEmpty ==
                    true) ...[
                  const SizedBox(height: 5),
                  Text(
                    widget.record.result!.recommendedSystem.suitabilityReason,
                    style: const TextStyle(fontSize: 12, height: 1.45),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          GardenSectionCard(
            key: const Key('garden_viz_description_card'),
            title: 'Deskripsi Perubahan Visual',
            icon: Icons.auto_fix_high_outlined,
            child: Text(
              _savedViz != null && _savedViz!.changeDescription.isNotEmpty
                  ? _savedViz!.changeDescription
                  : 'Visualisasi akan mempertahankan ruangan, dinding, lantai, '
                      'pintu, jendela, dan perspektif foto asli, lalu menambahkan '
                      'area kebun sesuai rekomendasi sistem budidaya.',
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
          if (_savedViz != null && _savedViz!.modelUsed.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Model AI gambar: ${_savedViz!.modelUsed}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black45, fontSize: 10.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConceptLabelBanner() {
    return Container(
      key: const Key('garden_viz_concept_label'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD99A1E).withValues(alpha: 0.7),
        ),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFF7A4F01), size: 19),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              kGardenVisualizationConceptLabel,
              style: TextStyle(
                color: Color(0xFF7A4F01),
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInitialGenerateCard() {
    return GardenSectionCard(
      title: 'Foto Lokasi Asli (Sebelum)',
      subtitle:
          'AI akan mengedit hanya area tanam pada foto ini sesuai rekomendasi sistem kebun tanpa mengubah struktur ruangan.',
      icon: Icons.compare_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: double.infinity,
              height: 220,
              child: CloudPhotoImage(
                localPath:
                    _customBeforePhoto?.localPath ?? widget.record.imagePath,
                memoryBytes: _customBeforePhoto?.bytes,
                cloudPhotoPath: _customBeforePhoto != null
                    ? null
                    : widget.record.cloudPhotoPath,
                cacheModule: 'solaspace',
                cacheRecordId: widget.record.id,
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: _buildImageFallback('Foto sebelum tidak tersedia'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('garden_viz_pick_before_button'),
            onPressed: _isGenerating
                ? null
                : () => _pickBeforePhoto(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined, size: 17),
            label: Text(
              _customBeforePhoto != null
                  ? 'Ganti Foto Sebelum'
                  : 'Pilih / Ganti Foto Sebelum',
              style: const TextStyle(fontSize: 12),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: SpaceColors.forestGreen,
              side: const BorderSide(color: SpaceColors.forestGreen),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('garden_viz_generate_button'),
              onPressed: _isGenerating ? null : _generateVisualization,
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isGenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome, size: 19),
              label: Text(
                _isGenerating
                    ? 'Membuat Visualisasi dengan AI...'
                    : 'Buat Visualisasi Kebun',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonCard(GardenVisualizationRecord viz) {
    final beforeCloud = (viz.cloudBeforePhotoPath?.isNotEmpty ?? false)
        ? viz.cloudBeforePhotoPath
        : widget.record.cloudPhotoPath;

    return GardenSectionCard(
      key: const Key('garden_viz_comparison_card'),
      title: 'Perbandingan Sebelum & Sesudah',
      subtitle: 'Geser slider untuk membandingkan foto lokasi asli dengan hasil konsep kebun.',
      icon: Icons.compare_rounded,
      child: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('garden_viz_mode_slider'),
                label: const Text('Slider', style: TextStyle(fontSize: 11.5)),
                selected: _viewMode == _BeforeAfterViewMode.slider,
                selectedColor: SpaceColors.forestGreen,
                labelStyle: TextStyle(
                  color: _viewMode == _BeforeAfterViewMode.slider
                      ? Colors.white
                      : SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) =>
                    setState(() => _viewMode = _BeforeAfterViewMode.slider),
              ),
              ChoiceChip(
                key: const Key('garden_viz_mode_before'),
                label: const Text('Sebelum', style: TextStyle(fontSize: 11.5)),
                selected: _viewMode == _BeforeAfterViewMode.beforeOnly,
                selectedColor: SpaceColors.forestGreen,
                labelStyle: TextStyle(
                  color: _viewMode == _BeforeAfterViewMode.beforeOnly
                      ? Colors.white
                      : SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) =>
                    setState(() => _viewMode = _BeforeAfterViewMode.beforeOnly),
              ),
              ChoiceChip(
                key: const Key('garden_viz_mode_after'),
                label: const Text('Sesudah', style: TextStyle(fontSize: 11.5)),
                selected: _viewMode == _BeforeAfterViewMode.afterOnly,
                selectedColor: SpaceColors.forestGreen,
                labelStyle: TextStyle(
                  color: _viewMode == _BeforeAfterViewMode.afterOnly
                      ? Colors.white
                      : SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) =>
                    setState(() => _viewMode = _BeforeAfterViewMode.afterOnly),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: double.infinity,
              height: 260,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final beforeWidget = CloudPhotoImage(
                    localPath: viz.beforeImagePath,
                    cloudPhotoPath: beforeCloud,
                    cacheModule: 'solaspace_viz_before',
                    cacheRecordId: viz.id,
                    width: width,
                    height: 260,
                    fit: BoxFit.cover,
                    placeholder: _buildImageFallback('Foto sebelum'),
                  );

                  final afterWidget = CloudPhotoImage(
                    localPath: viz.afterImagePath,
                    cloudPhotoPath: viz.cloudAfterPhotoPath,
                    cacheModule: 'solaspace_viz_after',
                    cacheRecordId: viz.id,
                    width: width,
                    height: 260,
                    fit: BoxFit.cover,
                    placeholder: _buildImageFallback('Foto sesudah'),
                  );

                  if (_viewMode == _BeforeAfterViewMode.beforeOnly) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        beforeWidget,
                        const _CornerTag(
                          alignment: Alignment.topLeft,
                          text: 'SEBELUM',
                        ),
                      ],
                    );
                  }
                  if (_viewMode == _BeforeAfterViewMode.afterOnly) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        afterWidget,
                        const _CornerTag(
                          alignment: Alignment.topRight,
                          text: 'SESUDAH (KONSEP AI)',
                        ),
                      ],
                    );
                  }

                  final splitX = width * _sliderPosition;
                  return GestureDetector(
                    onHorizontalDragUpdate: (details) {
                      final localX = details.localPosition.dx.clamp(0.0, width);
                      setState(() {
                        _sliderPosition =
                            width > 0 ? (localX / width).clamp(0.0, 1.0) : 0.5;
                      });
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Layer dasar: Foto SESUDAH (kanan)
                        afterWidget,
                        // Layer terpotong kiri: Foto SEBELUM (kiri)
                        ClipRect(
                          clipper: _HorizontalSplitClipper(_sliderPosition),
                          child: beforeWidget,
                        ),
                        // Garis pemisah vertikal + pegangan
                        Positioned(
                          left: (splitX - 1.5).clamp(0.0, width - 3),
                          top: 0,
                          bottom: 0,
                          child: Container(width: 3, color: Colors.white),
                        ),
                        Positioned(
                          left: (splitX - 16).clamp(0.0, width - 32),
                          top: 114,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: SpaceColors.forestGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.compare_arrows_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                        const _CornerTag(
                          alignment: Alignment.topLeft,
                          text: 'SEBELUM',
                        ),
                        const _CornerTag(
                          alignment: Alignment.topRight,
                          text: 'SESUDAH',
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_viewMode == _BeforeAfterViewMode.slider) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Sebelum',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
                Expanded(
                  child: Slider(
                    key: const Key('garden_viz_comparison_slider'),
                    value: _sliderPosition,
                    activeColor: SpaceColors.forestGreen,
                    onChanged: (v) => setState(() => _sliderPosition = v),
                  ),
                ),
                const Text(
                  'Sesudah',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButtonsRow() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            key: const Key('garden_viz_save_image_button'),
            onPressed: _isSavingCopy || _isGenerating ? null : _saveImageCopy,
            style: ElevatedButton.styleFrom(
              backgroundColor: SpaceColors.forestGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: _isSavingCopy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text(
              'Simpan Gambar',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('garden_viz_generate_button'),
            onPressed: _isGenerating ? null : _generateVisualization,
            style: OutlinedButton.styleFrom(
              foregroundColor: SpaceColors.forestGreen,
              side: const BorderSide(color: SpaceColors.forestGreen),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: _isGenerating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SpaceColors.forestGreen,
                    ),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              _isGenerating ? 'Memproses...' : 'Buat Ulang',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('garden_viz_error_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2F1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SpaceColors.tomatoRed.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            color: SpaceColors.tomatoRed,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: SpaceColors.tomatoRed,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageFallback(String label) {
    return Container(
      color: SpaceColors.infoBackground,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.image_outlined,
            color: SpaceColors.forestGreen,
            size: 34,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  final double fraction;

  const _HorizontalSplitClipper(this.fraction);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);
  }

  @override
  bool shouldReclip(covariant _HorizontalSplitClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}

class _CornerTag extends StatelessWidget {
  final Alignment alignment;
  final String text;

  const _CornerTag({
    required this.alignment,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}
