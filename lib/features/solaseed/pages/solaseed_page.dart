import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_record.dart';
import 'package:solaterra/features/solaseed/models/seed_analysis_result.dart';
import 'package:solaterra/features/solaseed/services/seed_controller.dart';
import 'package:solaterra/features/solaseed/widgets/seed_ui_components.dart';

/// Hasil pemilihan foto benih/bibit (kompatibel lintas Android & Flutter Web).
class PickedSeedPhoto {
  final Uint8List bytes;
  final String fileName;
  final String? localPath;

  const PickedSeedPhoto({
    required this.bytes,
    required this.fileName,
    this.localPath,
  });
}

/// Halaman utama **SOLASEED — Automatic Seed Identification & Quality Analysis**
/// mengikuti pola UX SOLACARE:
/// Foto benih/bibit (Kamera/Galeri) → Deteksi & evaluasi AI otomatis → Hasil → Riwayat.
///
/// Tidak memerlukan pemilihan komoditas maupun tipe sampel secara manual.
class SolaseedPage extends StatefulWidget {
  final SeedController? controller;
  final Future<XFile?> Function(ImageSource source)? imagePickerOverride;
  final Future<PickedSeedPhoto?> Function(ImageSource source)? onPickPhoto;

  const SolaseedPage({
    super.key,
    this.controller,
    this.imagePickerOverride,
    this.onPickPhoto,
  });

  @override
  State<SolaseedPage> createState() => _SolaseedPageState();
}

class _SolaseedPageState extends State<SolaseedPage> {
  late final SeedController _controller;
  late final bool _ownsController;
  final ImagePicker _picker = ImagePicker();

  PickedSeedPhoto? _selectedPhoto;
  String? _selectedPathOnly;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? SeedController();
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
    if (_controller.isBusy) return;
    try {
      if (widget.onPickPhoto != null) {
        final picked = await widget.onPickPhoto!(source);
        if (picked == null || !mounted) return;
        setState(() {
          _selectedPhoto = picked;
          _selectedPathOnly = picked.localPath;
        });
        return;
      }

      if (widget.imagePickerOverride != null) {
        final file = await widget.imagePickerOverride!(source);
        if (file == null || !mounted) return;
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() {
          _selectedPathOnly = kIsWeb ? null : file.path;
          _selectedPhoto = PickedSeedPhoto(
            bytes: bytes,
            fileName: file.name.isNotEmpty ? file.name : file.path,
            localPath: kIsWeb ? null : file.path,
          );
        });
        return;
      }

      final file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedPhoto = PickedSeedPhoto(
          bytes: bytes,
          fileName: file.name.isNotEmpty ? file.name : 'seed_photo.jpg',
          localPath: kIsWeb ? null : file.path,
        );
        _selectedPathOnly = kIsWeb ? null : file.path;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final msg = e.code == 'camera_access_denied'
          ? 'Izin kamera ditolak. Aktifkan izin kamera pada pengaturan perangkat.'
          : e.code == 'photo_access_denied'
          ? 'Izin galeri ditolak. Aktifkan izin penyimpanan/foto pada pengaturan.'
          : 'Gagal mengambil foto: ${e.message ?? e.code}';
      _showSnack(msg, isError: true);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Tidak dapat membuka kamera atau galeri pada perangkat ini.', isError: true);
    }
  }

  Future<void> _analyzeSelected() async {
    final photo = _selectedPhoto;
    final pathOnly = _selectedPathOnly;
    if (photo == null && (pathOnly == null || pathOnly.isEmpty)) {
      _showSnack('Ambil atau pilih foto benih/bibit terlebih dahulu.', isError: true);
      return;
    }

    final record = photo != null
        ? await _controller.analyzeSeedBytes(
            bytes: photo.bytes,
            fileName: photo.fileName,
            localPath: photo.localPath,
          )
        : await _controller.analyzeImage(pathOnly!);

    if (!mounted || record == null) return;
    if (record.isCompleted) {
      _showSnack('Identifikasi dan analisis visual benih selesai.');
    } else if (record.analysisStatus == SeedAnalysisStatus.photoInsufficient) {
      _showSnack(
        'Foto belum memadai untuk identifikasi. Ambil foto yang lebih jelas.',
        isError: true,
      );
    }
  }

  Future<void> _reanalyze() async {
    if (_selectedPhoto != null || (_selectedPathOnly?.isNotEmpty ?? false)) {
      await _analyzeSelected();
      return;
    }
    final active = _controller.activeRecord;
    if (active != null) {
      await _controller.retryRecord(active);
      return;
    }
    _showSnack('Pilih foto benih atau bibit untuk analisis ulang.', isError: true);
  }

  Future<void> _confirmDelete(SeedAnalysisRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Riwayat SOLASEED?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: SeedUiTokens.forestGreen,
          ),
        ),
        content: const Text(
          'Rekaman analisis ini akan dihapus dari riwayat lokal perangkat Anda.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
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
      await _controller.deleteRecord(record.id);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? const Color(0xFFB71C1C)
            : SeedUiTokens.forestGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solaseed);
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
              'SOLASEED',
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
          final active = _controller.activeRecord;
          final isBusy = _controller.isBusy;
          final errorMsg = _controller.errorMessage;
          final hasPhoto =
              _selectedPhoto != null || (_selectedPathOnly?.isNotEmpty ?? false);

          return ListView(
            key: const Key('solaseed_scroll_view'),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            children: [
              _buildHeroHeader(_controller.records.length),
              const SizedBox(height: 12),
              _buildAutoPhotoGuideCard(),
              const SizedBox(height: 14),
              _buildPhotoCaptureCard(isBusy, hasPhoto),
              if (errorMsg != null && errorMsg.isNotEmpty) ...[
                const SizedBox(height: 14),
                _buildErrorCard(errorMsg, active, isBusy),
              ],
              if (active != null && active.result != null) ...[
                const SizedBox(height: 16),
                _buildAutoResultCard(active, active.result!, isBusy),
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFFEA580C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.grain_rounded,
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
                  'Identifikasi & Evaluasi Benih Otomatis',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Cukup potret benih kering atau bibit semai. AI otomatis mengenali tanaman, jenis sampel, kondisi visual, dan rekomendasi ($savedCount riwayat).',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.9),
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

  Widget _buildAutoPhotoGuideCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SeedUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.tips_and_updates_outlined,
                size: 18,
                color: SeedUiTokens.forestGreen,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Panduan Foto Benih / Bibit',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: SeedUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            '• Benih kering: sebar di atas alas polos kontras agar bentuk, warna, dan kebersihan biji terlihat tajam.\n'
            '• Bibit semai: potret dari samping-atas agar batang, daun, dan kesegaran bibit tampak jelas.\n'
            '• Gunakan cahaya terang merata dan hindari foto buram.',
            style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCaptureCard(bool isBusy, bool hasPhoto) {
    final photo = _selectedPhoto;
    final pathOnly = _selectedPathOnly;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 210,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F6F1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: SeedUiTokens.forestGreen.withValues(alpha: 0.18),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: !hasPhoto
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 38,
                          color: SeedUiTokens.forestGreen,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada foto benih atau bibit',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: SeedUiTokens.forestGreen,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Ambil foto dengan Kamera atau pilih dari Galeri',
                          style: TextStyle(fontSize: 11.5, color: Colors.black54),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photo != null)
                        Image.memory(
                          photo.bytes,
                          key: const Key('solaseed_photo_preview'),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.image_outlined,
                              size: 40,
                              color: SeedUiTokens.forestGreen,
                            ),
                          ),
                        )
                      else if (!kIsWeb &&
                          pathOnly != null &&
                          File(pathOnly).existsSync())
                        Image.file(
                          File(pathOnly),
                          key: const Key('solaseed_photo_preview'),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.image_outlined,
                              size: 40,
                              color: SeedUiTokens.forestGreen,
                            ),
                          ),
                        )
                      else
                        const Center(
                          child: Icon(
                            Icons.image_outlined,
                            size: 40,
                            color: SeedUiTokens.forestGreen,
                          ),
                        ),
                      if (!isBusy)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filled(
                            onPressed: () => setState(() {
                              _selectedPhoto = null;
                              _selectedPathOnly = null;
                            }),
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
                  key: const Key('solaseed_camera_button'),
                  onPressed: isBusy ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Kamera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SeedUiTokens.forestGreen,
                    side: const BorderSide(color: SeedUiTokens.forestGreen),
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
                  key: const Key('solaseed_gallery_button'),
                  onPressed: isBusy
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galeri'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SeedUiTokens.forestGreen,
                    side: const BorderSide(color: SeedUiTokens.forestGreen),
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
          ElevatedButton.icon(
            key: const Key('solaseed_analyze_button'),
            onPressed: (isBusy || !hasPhoto) ? null : _analyzeSelected,
            icon: isBusy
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
              isBusy ? 'Menganalisis benih...' : 'Analisis Benih',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: SeedUiTokens.forestGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(
    String message,
    SeedAnalysisRecord? active,
    bool isBusy,
  ) {
    return Container(
      key: const Key('solaseed_error_card'),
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
          if (active != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('solaseed_retry_button'),
              onPressed: isBusy ? null : () => _controller.retryRecord(active),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba Lagi'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAutoResultCard(
    SeedAnalysisRecord record,
    SeedAnalysisResult result,
    bool isBusy,
  ) {
    final gradeColor = switch (result.visualGrade) {
      SeedVisualGrade.baik => const Color(0xFF1B7F46),
      SeedVisualGrade.cukup => const Color(0xFFD97706),
      SeedVisualGrade.kurang => const Color(0xFFC62828),
      SeedVisualGrade.fotoTidakMemadai => const Color(0xFF6B7280),
    };

    return Container(
      key: const Key('solaseed_result_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gradeColor.withValues(alpha: 0.3), width: 1.2),
      ),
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
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 12),
          ] else if (_controller.lastPhotoBytes != null &&
              record.id == _controller.records.firstOrNull?.id) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                _controller.lastPhotoBytes!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: gradeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  result.visualGrade.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: gradeColor,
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
                    color: SeedUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _infoRow('Identifikasi Tanaman', result.identifiedPlant),
          _infoRow('Jenis Sampel', result.sampleType.displayName),
          _infoRow('Kondisi Visual', result.visualConditionSummary),

          if (result.visualObservations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Observasi AI', result.visualObservations),
          ],
          if (result.visibleIssues.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Temuan / Indikasi Masalah', result.visibleIssues),
          ],
          if (result.recommendations.isNotEmpty) ...[
            const SizedBox(height: 10),
            _bulletSection('Rekomendasi Penanganan', result.recommendations),
          ],

          const SizedBox(height: 12),
          Container(
            key: const Key('solaseed_limitations_box'),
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
                  'Keterbatasan Analisis Visual',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  result.disclaimer,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
                for (final lim in result.limitations)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '• $lim',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('solaseed_reanalyze_button'),
              onPressed: isBusy ? null : _reanalyze,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Analisis Ulang'),
              style: OutlinedButton.styleFrom(
                foregroundColor: SeedUiTokens.forestGreen,
                side: const BorderSide(color: SeedUiTokens.forestGreen),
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

  Widget _infoRow(String label, String value) {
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
              fontSize: 13,
              fontWeight: FontWeight.w600,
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
            color: SeedUiTokens.forestGreen,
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
    final records = _controller.records;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Riwayat SOLASEED',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: SeedUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        if (_controller.isLoadingHistory)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: SeedUiTokens.forestGreen),
            ),
          )
        else if (records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'Belum ada riwayat analisis benih atau bibit. Ambil atau pilih foto di atas untuk memulai.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
          )
        else
          for (final rec in records)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: Key('solaseed_history_item_${rec.id}'),
                  onTap: () => _controller.selectRecord(rec),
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
                                  Icons.grain_rounded,
                                  color: SeedUiTokens.forestGreen,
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
                                '${rec.plantType} • ${rec.sampleType.displayName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: SeedUiTokens.forestGreen,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                rec.result?.visualGrade.label ??
                                    rec.analysisStatus,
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
