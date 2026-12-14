// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/plants/pages/plant_detail_page.dart';
import 'package:solaterra/features/plants/widgets/plant_growth_visualizer_3d.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Katalog tanaman interaktif berbasis ilustrasi 3D untuk 7 komoditas standar
/// Solanaceae SOLATERRA.
///
/// Terhubung langsung ke data aktual SOLAGROW (`SolagrowStorageService`) tanpa
/// membuat penyimpanan kedua sehingga skala ilustrasi 3D dan tinggi (cm) pada
/// setiap kartu selalu sinkron dengan catatan pertumbuhan pengguna.
class PlantsCatalogPage extends StatefulWidget {
  final Widget Function(CultivationStageId stage)? stagePageBuilder;
  final SolagrowStorageService growStorageService;

  const PlantsCatalogPage({
    super.key,
    this.stagePageBuilder,
    this.growStorageService = const SolagrowStorageService(),
  });

  @override
  State<PlantsCatalogPage> createState() => _PlantsCatalogPageState();
}

class _PlantsCatalogPageState extends State<PlantsCatalogPage> {
  static const Color _forestGreen = Color(0xFFD84355);

  String _searchQuery = '';
  Map<SpaceCropId, SolagrowPlantRecord> _latestPlantByCrop = const {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGrowData();
  }

  Future<void> _loadGrowData() async {
    try {
      final plants = await widget.growStorageService.loadPlants();
      final mapped = <SpaceCropId, SolagrowPlantRecord>{};
      for (final plant in plants) {
        // Ambil record pertama (terbaru) per komoditas standar.
        mapped.putIfAbsent(plant.cropId, () => plant);
      }
      if (!mounted) return;
      setState(() {
        _latestPlantByCrop = mapped;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  List<SolaterraCropProfile> get _filteredCrops {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return SolaterraCropCatalog.all;
    return SolaterraCropCatalog.all.where((crop) {
      return crop.displayName.toLowerCase().contains(q) ||
          crop.scientificName.toLowerCase().contains(q) ||
          crop.tagline.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openDetail(SolaterraCropProfile profile) async {
    await Navigator.push(
      context,
      buildSolaterraPageRoute(
        SolaterraPlantDetailPage(
          cropId: profile.cropId,
          stagePageBuilder: widget.stagePageBuilder,
          growStorageService: widget.growStorageService,
        ),
      ),
    );
    if (!mounted) return;
    await _loadGrowData();
  }

  @override
  Widget build(BuildContext context) {
    final crops = _filteredCrops;
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solacare);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
        child: RefreshIndicator(
          color: _forestGreen,
          onRefresh: _loadGrowData,
          child: ListView(
            key: const Key('plants_catalog_list'),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 112),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Katalog Tanaman',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: _forestGreen,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Jelajahi 7 komoditas Solanaceae & pantau pertumbuhan visualnya',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Segarkan data pertumbuhan',
                    onPressed: _loadGrowData,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: _forestGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('plants_search_field'),
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Cari cabai, tomat, terong, kentang, paprika...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Colors.black45,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: _forestGreen,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF7F4E8),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading && _latestPlantByCrop.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: CircularProgressIndicator(color: _forestGreen),
                  ),
                ),
              if (crops.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Komoditas tidak ditemukan. Gunakan kata kunci dari 7 komoditas standar SOLATERRA.',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                )
              else
                for (final crop in crops)
                  _buildInteractivePlantCard(
                    crop: crop,
                    growRecord: _latestPlantByCrop[crop.cropId],
                  ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildInteractivePlantCard({
    required SolaterraCropProfile crop,
    required SolagrowPlantRecord? growRecord,
  }) {
    final actualHeight = growRecord != null && growRecord.height > 0
        ? growRecord.height
        : null;
    final visualStage = PlantGrowthScaleModel.visualStageLabel(
      cropId: crop.cropId,
      heightCm: actualHeight,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: crop.heroColor,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: crop.heroColor.withValues(alpha: 0.35),
        child: InkWell(
          key: Key('plant_catalog_card_${crop.cropId.name}'),
          onTap: () => _openDetail(crop),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Panggung vibrant colourful-minimalist dengan 3D tanaman melayang + bayangan.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      crop.heroColor,
                      Color.lerp(crop.heroColor, Colors.black, 0.08)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: PlantGrowthVisualizer3D(
                  profile: crop,
                  actualHeightCm: actualHeight,
                  stageHeight: 168,
                  showRuler: true,
                  showHeightBadge: true,
                  onVibrantBackground: true,
                ),
              ),
              // Sheet putih minimalis di bawah panggung warna.
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                crop.displayName,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: _forestGreen,
                                ),
                              ),
                              Text(
                                crop.scientificName,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: crop.heroColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            growRecord != null
                                ? '${growRecord.ageDays} HST'
                                : crop.harvestWindowLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: crop.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      crop.tagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            growRecord != null
                                ? 'Fase visual: $visualStage'
                                : 'Belum dipantau di SOLAGROW',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: growRecord != null
                                  ? _forestGreen
                                  : Colors.black45,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: crop.heroColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Detail',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 3),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Membuka halaman detail komoditas standar dari ID [SpaceCropId].
void openSolaterraPlantDetail(
  BuildContext context,
  SpaceCropId cropId, {
  Widget Function(CultivationStageId stage)? stagePageBuilder,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SolaterraPlantDetailPage(
        cropId: cropId,
        stagePageBuilder: stagePageBuilder,
      ),
    ),
  );
}
