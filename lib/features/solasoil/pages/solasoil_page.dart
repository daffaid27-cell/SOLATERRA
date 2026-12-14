import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solasoil/models/soil_analysis_record.dart';
import 'package:solaterra/features/solasoil/models/soil_photo_analysis_result.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';
import 'package:solaterra/features/solasoil/widgets/soil_ui_tokens.dart';

/// Hasil pemilihan foto tanah (kompatibel lintas Android & Flutter Web).
class PickedSoilPhoto {
  final Uint8List bytes;
  final String fileName;
  final String? localPath;

  const PickedSoilPhoto({
    required this.bytes,
    required this.fileName,
    this.localPath,
  });
}

/// Halaman utama **SOLASOIL — AI Soil Photo Detection** mengikuti pola UX SOLACARE:
/// Foto tanah (Kamera/Galeri) → Analisis AI otomatis → Hasil visual terstruktur → Riwayat.
///
/// Tidak memerlukan pemilihan komoditas maupun input manual pH/kelembapan/tekstur.
class SolasoilPage extends StatefulWidget {
  final SoilController? controller;
  final Future<PickedSoilPhoto?> Function(ImageSource source)? onPickPhoto;

  const SolasoilPage({
    super.key,
    this.controller,
    this.onPickPhoto,
  });

  @override
  State<SolasoilPage> createState() => _SolasoilPageState();
}

class _SolasoilPageState extends State<SolasoilPage> {
  late final SoilController _controller;
  late final bool _ownsController;
  final ImagePicker _picker = ImagePicker();

  PickedSoilPhoto? _selectedPhoto;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? SoilController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_controller.isAnalyzingPhoto) return;
    try {
      PickedSoilPhoto? picked;
      if (widget.onPickPhoto != null) {
        picked = await widget.onPickPhoto!(source);
      } else {
        final file = await _picker.pickImage(
          source: source,
          imageQuality: 85,
          maxWidth: 1600,
        );
        if (file != null) {
          final bytes = await file.readAsBytes();
          picked = PickedSoilPhoto(
            bytes: bytes,
            fileName: file.name.isNotEmpty ? file.name : 'soil_photo.jpg',
            localPath: kIsWeb ? null : file.path,
          );
        }
      }

      if (picked == null || !mounted) return;
      _controller.clearPhotoError();
      setState(() {
        _selectedPhoto = picked;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final msg = e.code == 'camera_access_denied'
          ? 'Izin kamera ditolak. Aktifkan izin kamera pada pengaturan perangkat.'
          : e.code == 'photo_access_denied'
          ? 'Izin galeri ditolak. Aktifkan izin penyimpanan/foto pada pengaturan.'
          : 'Gagal mengambil foto tanah: ${e.message ?? e.code}';
      _showSnack(msg, isError: true);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Tidak dapat membuka kamera atau galeri pada perangkat ini.', isError: true);
    }
  }

  Future<void> _analyzeSelectedPhoto() async {
    final photo = _selectedPhoto;
    if (photo == null) {
      _showSnack('Pilih atau ambil foto tanah terlebih dahulu.', isError: true);
      return;
    }
    final saved = await _controller.analyzeSoilPhoto(
      bytes: photo.bytes,
      fileName: photo.fileName,
      localPath: photo.localPath,
    );
    if (!mounted) return;
    if (saved != null) {
      final sufficient = saved.photoResult?.isPhotoSufficient == true;
      _showSnack(
        sufficient
            ? 'Analisis visual tanah selesai dan tersimpan di riwayat.'
            : 'Foto kurang jelas atau bukan tanah. Silakan ambil ulang foto tanah.',
        isError: !sufficient,
      );
    }
  }

  Future<void> _reanalyze() async {
    if (_selectedPhoto != null) {
      await _analyzeSelectedPhoto();
      return;
    }
    if (_controller.canRetryPhoto) {
      await _controller.retryLastPhoto();
      return;
    }
    _showSnack('Pilih atau ambil foto tanah baru untuk menganalisis ulang.', isError: true);
  }

  Future<void> _confirmDelete(SoilAnalysisRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Riwayat Analisis Tanah?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: SoilUiTokens.forestGreen,
          ),
        ),
        content: const Text(
          'Rekaman analisis tanah ini akan dihapus dari riwayat lokal perangkat Anda.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('soil_confirm_delete_button'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB71C1C),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.deleteHistoryRecord(record.id);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? const Color(0xFFB71C1C)
            : SoilUiTokens.forestGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solasoil);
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
              'SOLASOIL',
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
          child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final current = _controller.currentResult;
          final isAnalyzing = _controller.isAnalyzingPhoto;
          final errorMsg = _controller.photoErrorMessage;

          return ListView(
            key: const Key('solasoil_scroll_view'),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            children: [
              _buildHeroHeader(_controller.history.length),
              const SizedBox(height: 12),
              _buildPhotoGuideCard(),
              const SizedBox(height: 14),
              _buildPhotoCaptureCard(isAnalyzing),
              if (errorMsg != null && errorMsg.isNotEmpty) ...[
                const SizedBox(height: 14),
                _buildErrorCard(errorMsg, isAnalyzing),
              ],
              if (current != null && current.photoResult != null) ...[
                const SizedBox(height: 16),
                _buildPhotoResultCard(current, current.photoResult!, isAnalyzing),
              ],
              const SizedBox(height: 20),
              _buildHistorySection(),
            ],
          );
        },
      ),
      ),
      ),
    );
  }

  Widget _buildHeroHeader(int savedCount) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solasoil);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            palette.primary,
            const Color(0xFFD97706),
            palette.secondary,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
            child: const Icon(
              Icons.terrain_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Analisis Visual Foto Tanah',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Foto permukaan tanah Anda untuk evaluasi warna, tekstur visual, agregat, dan saran perbaikan tanah secara otomatis ($savedCount riwayat).',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGuideCard() {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solasoil);
    return SolaterraGlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      accentColor: palette.primary,
      gradientColors: [
        Colors.white.withValues(alpha: 0.65),
        palette.cardGradient.last.withValues(alpha: 0.42),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: palette.tertiary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.photo_camera_outlined,
                  size: 16,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Panduan Mengambil Foto Tanah',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: palette.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            '• Ambil foto jarak dekat (20–30 cm) langsung mengarah ke permukaan tanah.\n'
            '• Gunakan pencahayaan alami yang merata dan hindari bayangan terlalu gelap.\n'
            '• Singkirkan plastik atau benda yang menutupi permukaan tanah agar tekstur terlihat jelas.',
            style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCaptureCard(bool isAnalyzing) {
    final photo = _selectedPhoto;
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solasoil);

    return SolaterraGlassCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      accentColor: palette.primary,
      gradientColors: [
        Colors.white.withValues(alpha: 0.68),
        palette.cardGradient.first.withValues(alpha: 0.44),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 210,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  palette.cardGradient.first.withValues(alpha: 0.65),
                  palette.cardGradient.last.withValues(alpha: 0.55),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: palette.primary.withValues(alpha: 0.22),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: photo == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 38,
                          color: palette.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada foto tanah dipilih',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Gunakan tombol Kamera atau Galeri di bawah',
                          style: TextStyle(fontSize: 11.5, color: Colors.black54),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(
                        photo.bytes,
                        key: const Key('solasoil_photo_preview'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.terrain_rounded,
                            size: 40,
                            color: palette.primary,
                          ),
                        ),
                      ),
                      if (!isAnalyzing)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filled(
                            onPressed: () =>
                                setState(() => _selectedPhoto = null),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Hapus foto pilihan',
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('solasoil_camera_button'),
                  onPressed: isAnalyzing
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Kamera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.secondary,
                    backgroundColor: Colors.white.withValues(alpha: 0.6),
                    side: BorderSide(color: palette.secondary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('solasoil_gallery_button'),
                  onPressed: isAnalyzing
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galeri'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.primary,
                    backgroundColor: Colors.white.withValues(alpha: 0.6),
                    side: BorderSide(color: palette.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: (isAnalyzing || photo == null)
                    ? [
                        palette.primary.withValues(alpha: 0.35),
                        palette.secondary.withValues(alpha: 0.35),
                      ]
                    : [palette.primary, const Color(0xFFD97706)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ElevatedButton.icon(
              key: const Key('solasoil_analyze_button'),
              onPressed: (isAnalyzing || photo == null)
                  ? null
                  : _analyzeSelectedPhoto,
              icon: isAnalyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                isAnalyzing ? 'Menganalisis foto tanah...' : 'Analisis Tanah',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String message, bool isAnalyzing) {
    return Container(
      key: const Key('solasoil_error_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFC62828).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFB71C1C),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB71C1C),
                  ),
                ),
              ),
            ],
          ),
          if (_controller.canRetryPhoto) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('solasoil_retry_button'),
              onPressed: isAnalyzing ? null : _controller.retryLastPhoto,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba Lagi'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoResultCard(
    SoilAnalysisRecord record,
    SoilPhotoAnalysisResult result,
    bool isAnalyzing,
  ) {
    final badgeColor = !result.isPhotoSufficient
        ? const Color(0xFFC62828)
        : result.confidenceLevel == 'tinggi'
        ? const Color(0xFF1B7F46)
        : const Color(0xFFD97706);

    final palette = SolaterraModulePalette.of(SolaterraModuleId.solasoil);
    return SolaterraGlassCard(
      key: const Key('solasoil_result_card'),
      padding: const EdgeInsets.all(16),
      radius: 20,
      accentColor: badgeColor,
      gradientColors: [
        Colors.white.withValues(alpha: 0.70),
        palette.cardGradient.first.withValues(alpha: 0.45),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!kIsWeb &&
              record.imagePath.isNotEmpty &&
              File(record.imagePath).existsSync()) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                File(record.imagePath),
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
          ] else if (_controller.lastPhotoBytes != null &&
              record.id == _controller.history.firstOrNull?.id) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                _controller.lastPhotoBytes!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
          ] else if (record.cloudPhotoPath != null &&
              record.cloudPhotoPath!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CloudPhotoImage(
                localPath: record.imagePath,
                cloudPhotoPath: record.cloudPhotoPath,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 12),
          ],

          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  result.visualCategory,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3EC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  result.confidenceDisplayLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: SoilUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _detailRow('Deskripsi Warna', result.colorDescription),
          _detailRow('Perkiraan Tekstur Visual', result.estimatedTexture),
          _detailRow('Struktur & Agregat', result.structureAndAggregates),
          _detailRow('Kondisi Permukaan', result.surfaceCondition),
          _detailRow('Indikasi Bahan Organik', result.organicMatterIndication),
          _detailRow('Kerikil / Material Lain', result.foreignMaterials),

          if (result.visualObservations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Pengamatan Visual AI', result.visualObservations),
          ],
          if (result.potentialStrengths.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Potensi Kelebihan', result.potentialStrengths),
          ],
          if (result.potentialWeaknesses.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Potensi Kekurangan', result.potentialWeaknesses),
          ],
          if (result.recommendations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Rekomendasi Perbaikan Tanah', result.recommendations),
          ],

          const SizedBox(height: 12),
          Container(
            key: const Key('solasoil_unmeasurable_notice'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFD97706).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Batasan Akurasi Pengukuran',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  result.unmeasurableParametersNotice,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
                if (result.limitations.length > 1) ...[
                  const SizedBox(height: 4),
                  for (final lim in result.limitations.skip(1))
                    Text(
                      '• $lim',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('solasoil_reanalyze_button'),
              onPressed: isAnalyzing ? null : _reanalyze,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Analisis Ulang'),
              style: OutlinedButton.styleFrom(
                foregroundColor: SoilUiTokens.forestGreen,
                side: const BorderSide(color: SoilUiTokens.forestGreen),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.black87,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bulletSection(String title, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: SoilUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 4),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              '• $item',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black87,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHistorySection() {
    final history = _controller.history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Riwayat SOLASOIL',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: SoilUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        if (_controller.isInitializing)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: SoilUiTokens.forestGreen),
            ),
          )
        else if (history.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'Belum ada riwayat analisis foto tanah. Ambil atau pilih foto tanah di atas untuk memulai.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
          )
        else
          for (final rec in history)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: Key('solasoil_history_item_${rec.id}'),
                  onTap: () => _controller.selectHistoryRecord(rec),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: CloudPhotoImage(
                              localPath: rec.imagePath,
                              cloudPhotoPath: rec.cloudPhotoPath,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              placeholder: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF3EC),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.terrain_rounded,
                                  color: SoilUiTokens.forestGreen,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.displayHeadline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: SoilUiTokens.forestGreen,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${SoilUiTokens.formatDateTime(rec.analyzedAt)} • ${rec.analysisStatus}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _confirmDelete(rec),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: Colors.black45,
                          ),
                          tooltip: 'Hapus riwayat',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
