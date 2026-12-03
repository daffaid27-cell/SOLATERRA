import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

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

  const SolaspaceGardenBeforeAfterPage({
    super.key,
    required this.record,
    this.visualizationService,
    this.storageService,
  });

  @override
  State<SolaspaceGardenBeforeAfterPage> createState() =>
      _SolaspaceGardenBeforeAfterPageState();
}

class _SolaspaceGardenBeforeAfterPageState
    extends State<SolaspaceGardenBeforeAfterPage> {
  late final GardenVisualizationService _service;
  late final bool _ownsService;
  late final GardenVisualizationStorageService _storage;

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
    final hasValidAfterFile = existing != null &&
        existing.afterImagePath.isNotEmpty &&
        File(existing.afterImagePath).existsSync();
    setState(() {
      _savedViz = hasValidAfterFile ? existing : null;
      _isLoadingSaved = false;
    });
  }

  Future<void> _generateVisualization() async {
    if (_isGenerating) return;
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final response = await _service.generateBeforeAfterVisualization(
        record: widget.record,
      );

      final savedAfterPath = await _storage.saveVisualizationImageBytes(
        gardenRecordId: widget.record.id,
        bytes: response.imageBytes,
        mimeType: response.mimeType,
      );

      final vizRecord = GardenVisualizationRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        gardenRecordId: widget.record.id,
        beforeImagePath: widget.record.imagePath,
        afterImagePath: savedAfterPath,
        createdAt: DateTime.now(),
        systemName: widget.record.result?.recommendedSystem.name ??
            'Sistem Kebun Rekomendasi',
        changeDescription: response.changeDescription,
        modelUsed: response.modelUsed,
        conceptLabel: response.conceptLabel,
      );

      await _storage.upsertVisualization(vizRecord);
      if (!mounted) return;

      setState(() {
        _savedViz = vizRecord;
        _sliderPosition = 0.5;
        _viewMode = _BeforeAfterViewMode.slider;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Visualisasi kebun Before–After berhasil dibuat!'),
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
    final beforeExists = widget.record.imagePath.isNotEmpty &&
        File(widget.record.imagePath).existsSync();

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
              child: beforeExists
                  ? Image.file(
                      File(widget.record.imagePath),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _buildImageFallback('Foto sebelum'),
                    )
                  : _buildImageFallback('Foto sebelum tidak tersedia'),
            ),
          ),
          const SizedBox(height: 14),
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
    final beforeFile = File(viz.beforeImagePath);
    final afterFile = File(viz.afterImagePath);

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
                  final beforeWidget = beforeFile.existsSync()
                      ? Image.file(
                          beforeFile,
                          fit: BoxFit.cover,
                          width: width,
                          height: 260,
                          errorBuilder: (_, _, _) =>
                              _buildImageFallback('Foto sebelum'),
                        )
                      : _buildImageFallback('Foto sebelum');

                  final afterWidget = afterFile.existsSync()
                      ? Image.file(
                          afterFile,
                          fit: BoxFit.cover,
                          width: width,
                          height: 260,
                          errorBuilder: (_, _, _) =>
                              _buildImageFallback('Foto sesudah'),
                        )
                      : _buildImageFallback('Foto sesudah');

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
