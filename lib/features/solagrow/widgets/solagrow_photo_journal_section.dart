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
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/services/grow_ai_service.dart';

/// Komponen **Smart Photo Journal** untuk SOLAGROW:
/// - Pilih tanaman terdaftar (opsional jika sudah di halaman detail)
/// - Ambil foto harian lewat Kamera / Galeri (catatan manual opsional)
/// - Analisis otomatis oleh AI (`/grow-analyze`) dengan hasil jujur
/// - Simpan foto + hasil AI otomatis ke jurnal tanaman (persisten & cloud-synced)
/// - Dashboard Ringkasan Perkembangan + tampilan Timeline & Galeri
class SolagrowPhotoJournalSection extends StatefulWidget {
  final List<SolagrowPlantRecord> plants;
  final SolagrowPlantRecord? fixedPlant;
  final Future<void> Function(
    SolagrowPlantRecord plant,
    SolagrowPhotoJournalEntry entry,
  ) onEntrySaved;
  final GrowAiService aiService;
  final Future<XFile?> Function(ImageSource source)? imagePickerOverride;

  const SolagrowPhotoJournalSection({
    super.key,
    required this.plants,
    this.fixedPlant,
    required this.onEntrySaved,
    this.aiService = const GrowAiService(),
    this.imagePickerOverride,
  });

  @override
  State<SolagrowPhotoJournalSection> createState() =>
      _SolagrowPhotoJournalSectionState();
}

class _SolagrowPhotoJournalSectionState
    extends State<SolagrowPhotoJournalSection> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _optionalNoteController = TextEditingController();

  String? _selectedPlantId;
  bool _isAnalyzing = false;
  bool _isGalleryMode = false;
  String? _statusBanner;
  bool _statusIsError = false;
  SolagrowPhotoJournalEntry? _latestAnalyzedEntry;

  SolaterraModulePalette get _palette =>
      SolaterraModulePalette.of(SolaterraModuleId.solagrow);

  SolagrowPlantRecord? get _activePlant {
    if (widget.fixedPlant != null) return widget.fixedPlant;
    if (widget.plants.isEmpty) return null;
    if (_selectedPlantId != null) {
      for (final p in widget.plants) {
        if (p.effectiveId == _selectedPlantId) return p;
      }
    }
    return widget.plants.first;
  }

  @override
  void dispose() {
    _optionalNoteController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} • $hh:$mm';
  }

  Future<void> _captureAndAnalyze(ImageSource source) async {
    final plant = _activePlant;
    if (plant == null) {
      setState(() {
        _statusBanner =
            'Tambahkan minimal 1 tanaman di SOLAGROW terlebih dahulu.';
        _statusIsError = true;
      });
      return;
    }
    if (_isAnalyzing) return;

    try {
      final picked = widget.imagePickerOverride != null
          ? await widget.imagePickerOverride!(source)
          : await _picker.pickImage(
              source: source,
              imageQuality: 85,
              maxWidth: 1600,
            );
      if (picked == null || !mounted) return;

      final rawBytes = (!kIsWeb && picked.path.trim().isNotEmpty
              ? readLocalPhotoBytesIfExistsSync(picked.path)
              : null) ??
          await picked.readAsBytes();
      if (rawBytes.isEmpty) {
        setState(() {
          _statusBanner = 'File foto kosong atau tidak dapat dibaca.';
          _statusIsError = true;
        });
        return;
      }

      final prepared = await PhotoSizeGuard.preparePicked(
        CrossPlatformPickedPhoto(
          bytes: rawBytes,
          fileName: picked.name.isNotEmpty ? picked.name : 'grow_journal.jpg',
          localPath: kIsWeb ? null : picked.path,
        ),
      );
      if (!mounted) return;

      setState(() {
        _isAnalyzing = true;
        _statusBanner = null;
        _statusIsError = false;
      });

      final previousEntry =
          plant.photoJournal.isNotEmpty ? plant.photoJournal.first : null;
      final prevSummary = previousEntry?.aiAnalysis != null
          ? '${_formatDateTime(previousEntry!.recordedAt)}: ${previousEntry.aiAnalysis!.visualCondition} (${previousEntry.aiAnalysis!.growthObservation})'
          : null;

      final entryId = SolagrowPhotoJournalEntry.generateId();
      final sync = CloudSyncService.instance;
      await sync.cacheSessionPhotoBytes(
        moduleName: 'solagrow_journal',
        recordId: entryId,
        bytes: prepared.bytes,
        fileName: prepared.fileName,
      );

      String? cloudPath;
      if (sync.isCloudReady) {
        cloudPath = await sync.uploadModulePhotoBytes(
          moduleName: 'solagrow_journal',
          recordId: entryId,
          bytes: prepared.bytes,
          fileName: prepared.fileName,
        );
      }

      final analysis = await widget.aiService.analyzePlantJournalPhoto(
        imageBytes: prepared.bytes,
        fileName: prepared.fileName,
        plantName: plant.name,
        cropType: plant.cropId.displayName,
        ageDays: plant.ageDays,
        previousEntrySummary: prevSummary,
      );

      final entry = SolagrowPhotoJournalEntry(
        id: entryId,
        recordedAt: DateTime.now(),
        localImagePath: prepared.localPath ?? '',
        cloudPhotoPath: cloudPath,
        optionalNote: _optionalNoteController.text.trim(),
        aiAnalysis: analysis,
      );

      await widget.onEntrySaved(plant, entry);
      if (!mounted) return;

      _optionalNoteController.clear();
      setState(() {
        _isAnalyzing = false;
        _latestAnalyzedEntry = entry;
        _statusBanner = analysis.isPhotoSufficient
            ? 'Foto harian berhasil dianalisis & disimpan ke jurnal ${plant.name}.'
            : 'Foto disimpan, namun AI mendeteksi keterbatasan kejelasan foto.';
        _statusIsError = !analysis.isPhotoSufficient;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final msg = e.code == 'camera_access_denied'
          ? 'Izin kamera ditolak. Aktifkan izin kamera pada pengaturan perangkat.'
          : e.code == 'photo_access_denied'
              ? 'Izin galeri ditolak. Aktifkan izin foto pada pengaturan perangkat.'
              : 'Gagal membuka kamera/galeri: ${e.message ?? e.code}';
      setState(() {
        _isAnalyzing = false;
        _statusBanner = msg;
        _statusIsError = true;
      });
    } on GrowAiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusBanner = e.message;
        _statusIsError = true;
      });
    } on PhotoTooLargeException catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusBanner = e.message;
        _statusIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusBanner = 'Terjadi kendala saat memproses foto jurnal.';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plant = _activePlant;
    final journal = plant?.photoJournal ?? const <SolagrowPhotoJournalEntry>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Kartu Smart Photo Journal Capture
        SolaterraGlassCard(
          accentColor: _palette.primary,
          gradientColors: _palette.cardGradient,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SolaterraShapedLogo(
                    assetPath: _palette.assetPath,
                    width: 42,
                    height: 42,
                    shadowColor: _palette.primary,
                    shadowOpacity: 0.25,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Photo Journal',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: _palette.primary,
                          ),
                        ),
                        const Text(
                          'Foto harian dianalisis otomatis oleh AI — tanpa wajib isi catatan manual.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (widget.fixedPlant == null && widget.plants.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('solagrow_journal_plant_selector'),
                  initialValue: plant?.effectiveId,
                  decoration: InputDecoration(
                    labelText: 'Pilih Tanaman',
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.85),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: widget.plants
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.effectiveId,
                          child: Text(
                            '${p.name} (${p.ageDays} HST)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedPlantId = val;
                      _latestAnalyzedEntry = null;
                    });
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _optionalNoteController,
                decoration: InputDecoration(
                  hintText: 'Catatan singkat opsional (boleh dikosongkan)...',
                  hintStyle: const TextStyle(fontSize: 12, color: Colors.black45),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.82),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: SolaterraInteractiveMotion(
                      onTap: _isAnalyzing
                          ? null
                          : () => _captureAndAnalyze(ImageSource.camera),
                      borderRadius: BorderRadius.circular(16),
                      child: ElevatedButton.icon(
                        key: const Key('solagrow_journal_camera_btn'),
                        onPressed: _isAnalyzing
                            ? null
                            : () => _captureAndAnalyze(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 19),
                        label: const Text(
                          'Ambil Foto Harian',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _palette.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      key: const Key('solagrow_journal_gallery_btn'),
                      onPressed: _isAnalyzing
                          ? null
                          : () => _captureAndAnalyze(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text(
                        'Galeri',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _palette.tertiary,
                        backgroundColor: Colors.white.withValues(alpha: 0.88),
                        side: BorderSide(
                          color: _palette.secondary.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Animasi proses upload & AI analyzing
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: _isAnalyzing
                    ? Padding(
                        key: const ValueKey('analyzing'),
                        padding: const EdgeInsets.only(top: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: _palette.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Mengunggah foto & menyusun analisis perkembangan AI...',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _palette.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SolaterraShimmerBox(
                              height: 54,
                              baseColor: _palette.secondary,
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (_statusBanner != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? const Color(0xFFFFEBEE)
                        : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _statusBanner!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _statusIsError
                          ? const Color(0xFFC62828)
                          : const Color(0xFF1B5E20),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Hasil analisis AI terbaru (animasi muncul)
        if (_latestAnalyzedEntry?.aiAnalysis != null) ...[
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 12),
                child: child,
              ),
            ),
            child: _buildJournalEntryCard(_latestAnalyzedEntry!, highlight: true),
          ),
        ],

        if (plant != null) ...[
          const SizedBox(height: 16),
          // 2. Ringkasan Perkembangan Dashboard
          _buildDevelopmentSummary(plant, journal),
          const SizedBox(height: 16),

          // 3. Toggle Timeline & Galeri Perkembangan
          Row(
            children: [
              Expanded(
                child: Text(
                  'Timeline & Galeri (${journal.length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _palette.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _palette.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _modeChip('Timeline', !_isGalleryMode, () {
                      setState(() => _isGalleryMode = false);
                    }),
                    _modeChip('Galeri', _isGalleryMode, () {
                      setState(() => _isGalleryMode = true);
                    }),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (journal.isEmpty)
            SolaterraGlassCard(
              accentColor: _palette.secondary,
              child: const Text(
                'Belum ada dokumentasi foto harian untuk tanaman ini. Tekan "Ambil Foto Harian" di atas agar AI langsung mencatat perkembangannya.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            )
          else if (_isGalleryMode)
            _buildGalleryGrid(journal)
          else
            Column(
              children: [
                for (final entry in journal)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildJournalEntryCard(entry),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  Widget _modeChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _palette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : Colors.black54,
          ),
        ),
      ),
    );
  }

  Widget _buildDevelopmentSummary(
    SolagrowPlantRecord plant,
    List<SolagrowPhotoJournalEntry> journal,
  ) {
    final latest = journal.isNotEmpty ? journal.first : null;
    final ai = latest?.aiAnalysis;
    final nextRec = ai?.careRecommendations.isNotEmpty == true
        ? ai!.careRecommendations.first
        : 'Ambil foto harian pertama untuk menerima rekomendasi perawatan otomatis.';

    return SolaterraGlassCard(
      accentColor: _palette.secondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Perkembangan • ${plant.name}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _palette.primary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _summaryPill(
                  'Dokumentasi',
                  '${journal.length} foto',
                  _palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryPill(
                  'Kondisi Terakhir',
                  ai?.growthStatusLabel ?? 'Belum Ada Foto',
                  _palette.secondary,
                ),
              ),
            ],
          ),
          if (ai != null) ...[
            const SizedBox(height: 10),
            Text(
              'Perubahan teramati: ${ai.comparisonWithPrevious}',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black87,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Tindakan berikutnya: $nextRec',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _palette.primary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGalleryGrid(List<SolagrowPhotoJournalEntry> journal) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: journal.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (_, idx) {
        final entry = journal[idx];
        return SolaterraGlassCard(
          padding: EdgeInsets.zero,
          radius: 18,
          accentColor: _palette.primary,
          onTap: () => _showEntryDetailDialog(entry),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: CloudPhotoImage(
                    cacheModule: 'solagrow_journal',
                    cacheRecordId: entry.id,
                    localPath: entry.localImagePath,
                    cloudPhotoPath: entry.cloudPhotoPath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatDateTime(entry.recordedAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.aiAnalysis?.growthStatusLabel ?? 'Tersimpan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _palette.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildJournalEntryCard(
    SolagrowPhotoJournalEntry entry, {
    bool highlight = false,
  }) {
    final ai = entry.aiAnalysis;
    final statusColor = ai?.growthStatus == 'perlu_perhatian'
        ? const Color(0xFFD97706)
        : ai?.growthStatus == 'tidak_dapat_dinilai'
            ? const Color(0xFF6B7280)
            : _palette.primary;

    return SolaterraGlassCard(
      accentColor: highlight ? _palette.secondary : _palette.primary,
      gradientColors: highlight ? _palette.cardGradient : null,
      onTap: () => _showEntryDetailDialog(entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: CloudPhotoImage(
                    cacheModule: 'solagrow_journal',
                    cacheRecordId: entry.id,
                    localPath: entry.localImagePath,
                    cloudPhotoPath: entry.cloudPhotoPath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatDateTime(entry.recordedAt),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            ai?.growthStatusLabel ?? 'Tersimpan',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ai?.visualCondition ?? 'Dokumentasi foto tersimpan.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ai != null) ...[
            const SizedBox(height: 10),
            Text(
              'Pertumbuhan: ${ai.growthObservation}',
              style: const TextStyle(fontSize: 11.5, color: Colors.black87),
            ),
            const SizedBox(height: 4),
            Text(
              'Perbandingan: ${ai.comparisonWithPrevious}',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
            if (ai.careRecommendations.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Saran: ${ai.careRecommendations.first}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _palette.primary,
                ),
              ),
            ],
          ],
          if (entry.optionalNote.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Catatan: ${entry.optionalNote}',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Colors.black54,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showEntryDetailDialog(SolagrowPhotoJournalEntry entry) {
    final ai = entry.aiAnalysis;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Jurnal • ${_formatDateTime(entry.recordedAt)}',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _palette.primary,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: CloudPhotoImage(
                    cacheModule: 'solagrow_journal',
                    cacheRecordId: entry.id,
                    localPath: entry.localImagePath,
                    cloudPhotoPath: entry.cloudPhotoPath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              if (ai != null) ...[
                const SizedBox(height: 12),
                _detailItem('Kondisi Visual', ai.visualCondition),
                _detailItem('Ukuran & Pertumbuhan', ai.growthObservation),
                _detailItem('Daun / Batang / Bunga / Buah', ai.plantPartsObservation),
                _detailItem('Indikasi Gangguan / Stres', ai.stressOrIssueIndication),
                _detailItem('Perbandingan Sebelumnya', ai.comparisonWithPrevious),
                if (ai.careRecommendations.isNotEmpty)
                  _detailItem(
                    'Rekomendasi Perawatan',
                    ai.careRecommendations.map((e) => '• $e').join('\n'),
                  ),
                if (ai.limitations.isNotEmpty)
                  _detailItem('Keterbatasan Foto', ai.limitations.join('; ')),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _palette.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 12, color: Colors.black87),
          ),
        ],
      ),
    );
  }
}
