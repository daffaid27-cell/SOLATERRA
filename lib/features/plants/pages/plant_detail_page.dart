import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/plants/widgets/plant_growth_visualizer_3d.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solaseed/services/seed_storage_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

class _PlantPhotoDocItem {
  final String sourceModule;
  final String caption;
  final String imagePath;
  final DateTime date;

  const _PlantPhotoDocItem({
    required this.sourceModule,
    required this.caption,
    required this.imagePath,
    required this.date,
  });
}

/// Halaman detail tanaman interaktif dengan identitas visual komoditas,
/// ilustrasi 3D berukuran dominan yang diskalakan mengikuti tinggi aktual (cm)
/// dari SOLAGROW, riwayat perubahan tinggi, panduan perawatan spesifik, serta
/// tombol langsung menuju SOLAGROW untuk memperbarui perkembangan.
class SolaterraPlantDetailPage extends StatefulWidget {
  final SpaceCropId cropId;
  final Widget Function(CultivationStageId stage)? stagePageBuilder;
  final CultivationContextService contextService;
  final SolagrowStorageService growStorageService;

  const SolaterraPlantDetailPage({
    super.key,
    required this.cropId,
    this.stagePageBuilder,
    this.contextService = const CultivationContextService(),
    this.growStorageService = const SolagrowStorageService(),
  });

  @override
  State<SolaterraPlantDetailPage> createState() =>
      _SolaterraPlantDetailPageState();
}

class _SolaterraPlantDetailPageState extends State<SolaterraPlantDetailPage> {
  static const Color _forestGreen = Color(0xFF24543A);
  static const Color _cream = Color(0xFFF6F6EE);

  SolagrowPlantRecord? _growRecord;
  List<_PlantPhotoDocItem> _photoDocs = const [];
  bool _isLoading = true;

  SolaterraCropProfile get _profile => SolaterraCropCatalog.byId(widget.cropId);

  @override
  void initState() {
    super.initState();
    _loadPlantData();
  }

  Future<void> _loadPlantData() async {
    try {
      final results = await Future.wait<dynamic>([
        widget.growStorageService.loadPlants(),
        const SeedStorageService().loadRecords(),
        CareStorageService().loadRecords(),
      ]);

      final plants = results[0] as List<SolagrowPlantRecord>;
      SolagrowPlantRecord? matchedPlant;
      for (final plant in plants) {
        if (plant.cropId == widget.cropId) {
          matchedPlant = plant;
          break;
        }
      }

      final docs = <_PlantPhotoDocItem>[];
      for (final rec in results[1] as List) {
        if (SolaterraCropCatalog.tryResolveCropId(rec.plantType) ==
                widget.cropId &&
            (rec.imagePath as String).trim().isNotEmpty) {
          docs.add(
            _PlantPhotoDocItem(
              sourceModule: 'SOLASEED',
              caption:
                  '${rec.sampleType.displayName} • ${rec.result?.visualGrade.label ?? rec.analysisStatus}',
              imagePath: rec.imagePath,
              date: rec.createdAt,
            ),
          );
        }
      }
      for (final rec in results[2] as List) {
        if (SolaterraCropCatalog.tryResolveCropId(rec.plantType) ==
                widget.cropId &&
            (rec.imagePath as String).trim().isNotEmpty) {
          docs.add(
            _PlantPhotoDocItem(
              sourceModule: 'SOLACARE',
              caption: rec.analysisResult?.conditionName ?? rec.analysisStatus,
              imagePath: rec.imagePath,
              date: rec.createdAt,
            ),
          );
        }
      }
      docs.sort((a, b) => b.date.compareTo(a.date));

      if (!mounted) return;
      setState(() {
        _growRecord = matchedPlant;
        _photoDocs = docs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _openStage(CultivationStageId targetStage) async {
    await widget.contextService.setActiveCrop(widget.cropId);
    if (!mounted) return;

    final builder = widget.stagePageBuilder;
    if (builder != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => builder(targetStage)),
      );
      if (!mounted) return;
      // Muat ulang tinggi & riwayat SOLAGROW setelah kembali agar ilustrasi 3D ikut terbarui.
      await _loadPlantData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_profile.displayName} dipilih untuk diperbarui di ${targetStage.moduleName}.',
          ),
          backgroundColor: _forestGreen,
        ),
      );
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final climate = profile.climateRule;
    final soil = profile.soilRule;
    final plant = _growRecord;
    final actualHeight =
        plant != null && plant.height > 0 ? plant.height : null;
    final activePhase = plant != null
        ? profile.phaseForAgeDays(plant.ageDays)
        : profile.phases.first;
    final visualStage = PlantGrowthScaleModel.visualStageLabel(
      cropId: profile.cropId,
      heightCm: actualHeight,
    );

    final harvestProgress = plant != null
        ? (plant.ageDays / profile.estimatedHarvestMinDays).clamp(0.05, 1.0)
        : 0.0;
    final harvestPercent = (harvestProgress * 100).round();

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        color: profile.heroColor,
        onRefresh: _loadPlantData,
        child: ListView(
          key: const Key('plant_detail_scroll_view'),
          padding: EdgeInsets.zero,
          children: [
            // 1. Hero Colourful Minimalist: background berubah sesuai komoditas
            // (mis. merah untuk Cabai, ungu untuk Terong, hijau untuk Paprika)
            // dengan ilustrasi 3D melayang + bayangan lembut.
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    profile.heroColor,
                    Color.lerp(profile.heroColor, Colors.black, 0.06)!,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    // Top bar minimalis di atas warna dinamis
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const BackButton(color: Colors.white),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SOLATERRA',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                      color: Colors.white.withValues(alpha: 0.8),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    profile.displayName,
                                    style: const TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    profile.scientificName,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: Colors.white.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Ring progres panen minimalis (kanan atas)
                          Column(
                            children: [
                              SizedBox(
                                width: 46,
                                height: 46,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CircularProgressIndicator(
                                      value: plant != null ? harvestProgress : 0.15,
                                      strokeWidth: 3,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.28),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                    Text(
                                      plant != null ? '$harvestPercent%' : 'HST',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                plant != null
                                    ? '${plant.ageDays} HST'
                                    : profile.harvestWindowLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Panggung 3D melayang + bayangan lembut
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: PlantGrowthVisualizer3D(
                        profile: profile,
                        actualHeightCm: actualHeight,
                        stageHeight: 236,
                        showRuler: true,
                        showHeightBadge: true,
                        onVibrantBackground: true,
                      ),
                    ),

                    // Pill fase visual ringkas
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          visualStage,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),

                    // Sheet putih bulat di bawah hero warna
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Aksi cepat minimalis
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: ElevatedButton.icon(
                                  key: const Key('plant_detail_start_solagrow'),
                                  onPressed: () =>
                                      _openStage(CultivationStageId.solagrow),
                                  icon: const Icon(
                                    Icons.trending_up_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    plant != null
                                        ? 'Perbarui di SOLAGROW'
                                        : 'Catat di SOLAGROW',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: profile.heroColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                      horizontal: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: OutlinedButton.icon(
                                  key: const Key('plant_detail_start_solaspace'),
                                  onPressed: () =>
                                      _openStage(CultivationStageId.solaspace),
                                  icon: const Icon(
                                    Icons.grid_view_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Lahan',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _forestGreen,
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Colors.black12,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                      horizontal: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // 2. Ringkasan Data Aktual Tanaman
                          _buildActualMetricsGrid(profile, plant, activePhase),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Container(
              color: profile.tintColor.withValues(alpha: 0.45),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // 4. Kondisi & Perkembangan + Riwayat Perubahan Tinggi
                  _sectionCard(
                    title: 'Kondisi & Perkembangan',
                    subtitle: plant != null
                        ? 'Data aktual tersinkron dari catatan SOLAGROW.'
                        : 'Belum ada data pertumbuhan untuk komoditas ini di SOLAGROW.',
                    accentColor: profile.accentColor,
                    child: _buildConditionAndHeightHistory(plant),
                  ),
                  const SizedBox(height: 14),

                  // 5. Fase Pertumbuhan & Estimasi Panen
                  _sectionCard(
                    title: 'Fase Pertumbuhan & Estimasi Panen',
                    subtitle: profile.harvestNote,
                    accentColor: profile.accentColor,
                    child: Column(
                      children: [
                        for (var i = 0; i < profile.phases.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: i == profile.phases.length - 1 ? 0 : 10,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: plant != null &&
                                            profile.phases[i].name ==
                                                activePhase.name
                                        ? profile.accentColor
                                        : profile.tintColor,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: plant != null &&
                                              profile.phases[i].name ==
                                                  activePhase.name
                                          ? Colors.white
                                          : profile.accentColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              profile.phases[i].name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: _forestGreen,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            profile.phases[i].dayRangeLabel,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.black54,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        profile.phases[i].focus,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black87,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 6. Panduan Perawatan Spesifik Komoditas
                  _sectionCard(
                    title: 'Panduan Perawatan Spesifik',
                    accentColor: profile.accentColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final guide in profile.careGuides)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    size: 14,
                                    color: profile.accentColor,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    guide,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 18),
                        _kvRow(
                          'Suhu Optimal (SOLACLIMATE)',
                          '${climate.optimalTempMinC.toStringAsFixed(0)}–${climate.optimalTempMaxC.toStringAsFixed(0)}°C',
                        ),
                        const SizedBox(height: 5),
                        _kvRow(
                          'Kelembapan Optimal',
                          '${climate.optimalHumidityMin}–${climate.optimalHumidityMax}%',
                        ),
                        const SizedBox(height: 5),
                        _kvRow(
                          'pH Tanah Optimal (SOLASOIL)',
                          '${soil.phThreshold.optimalMin.toStringAsFixed(1)}–${soil.phThreshold.optimalMax.toStringAsFixed(1)}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 7. Riwayat Dokumentasi Foto Aktual (SOLASEED & SOLACARE)
                  _sectionCard(
                    title: 'Riwayat Dokumentasi Foto (${_photoDocs.length})',
                    subtitle:
                        'Foto aktual yang tersimpan dari pemeriksaan SOLASEED dan SOLACARE.',
                    accentColor: profile.accentColor,
                    child: _buildPhotoDocsSection(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActualMetricsGrid(
    SolaterraCropProfile profile,
    SolagrowPlantRecord? plant,
    CropGrowthPhase activePhase,
  ) {
    final hasHeight = plant != null && plant.height > 0;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _metricTile(
                label: 'Tinggi Aktual',
                value: hasHeight
                    ? '${plant.height.toStringAsFixed(1)} cm'
                    : 'Belum dicatat',
                icon: Icons.height_rounded,
                color: profile.accentColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _metricTile(
                label: 'Umur Tanaman',
                value: plant != null ? '${plant.ageDays} hari (HST)' : 'Belum dicatat',
                icon: Icons.calendar_today_outlined,
                color: _forestGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _metricTile(
                label: 'Mulai Tanam',
                value: plant != null
                    ? _formatDate(plant.plantingDate)
                    : 'Belum dicatat',
                icon: Icons.event_outlined,
                color: const Color(0xFF0284C7),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _metricTile(
                label: plant != null ? 'Fase Saat Ini' : 'Fase Awal',
                value: activePhase.name,
                icon: Icons.spa_outlined,
                color: profile.accentColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9F5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConditionAndHeightHistory(SolagrowPlantRecord? plant) {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: CircularProgressIndicator(color: _forestGreen),
        ),
      );
    }

    if (plant == null) {
      return const Text(
        'Tinggi dan umur tanaman belum dicatat di SOLAGROW. Ilustrasi 3D di atas menampilkan fase awal. Tekan tombol "Catat Tanaman Ini di SOLAGROW" untuk mulai memantau pertumbuhan aktual.',
        style: TextStyle(fontSize: 12.5, color: Colors.black54, height: 1.4),
      );
    }

    final history = plant.history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plant.note.trim().isNotEmpty) ...[
          Text(
            'Catatan kondisi: ${plant.note}',
            style: const TextStyle(fontSize: 12.5, color: Colors.black87),
          ),
          const SizedBox(height: 10),
        ],
        const Text(
          'Riwayat Perubahan Tinggi',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _forestGreen,
          ),
        ),
        const SizedBox(height: 6),
        if (history.isEmpty)
          const Text(
            'Belum ada riwayat perubahan tinggi. Gunakan SOLAGROW untuk mencatat pengukuran tinggi berikutnya.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          )
        else
          for (final entry in history.reversed.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Expanded(
                    child: Text(
                      '${_formatDate(entry.recordedAt)}: ${entry.previousHeight.toStringAsFixed(1)} → ${entry.newHeight.toStringAsFixed(1)} cm${entry.note.isNotEmpty ? ' (${entry.note})' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildPhotoDocsSection() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Center(child: CircularProgressIndicator(color: _forestGreen)),
      );
    }
    if (_photoDocs.isEmpty) {
      return const Text(
        'Belum ada dokumentasi foto untuk komoditas ini. Foto dari SOLASEED atau SOLACARE akan muncul otomatis di sini.',
        style: TextStyle(fontSize: 12.5, color: Colors.black54),
      );
    }
    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _photoDocs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, index) {
          final doc = _photoDocs[index];
          return Container(
            width: 150,
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.black12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: kIsWeb
                      ? const Center(
                          child: Icon(
                            Icons.photo_outlined,
                            color: _forestGreen,
                          ),
                        )
                      : Image.file(
                          File(doc.imagePath),
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.black38,
                            ),
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    '${doc.sourceModule} • ${doc.caption}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    String? subtitle,
    required Color accentColor,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _forestGreen,
          ),
        ),
      ],
    );
  }
}
