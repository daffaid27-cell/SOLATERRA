// ignore: deprecated_member_use
import 'package:flutter/material.dart';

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
  static const Color _forestGreen = Color(0xFF1B4D2E);
  static const Color _cream = Color(0xFFFFFFFF);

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
      MaterialPageRoute(
        builder: (_) => SolaterraPlantDetailPage(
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

    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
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
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: crop.tintColor,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('plant_catalog_card_${crop.cropId.name}'),
          onTap: () => _openDetail(crop),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: crop.accentColor.withValues(alpha: 0.24),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Area panggung ilustrasi 3D dengan skala pertumbuhan proporsional.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        crop.tintColor,
                        Colors.white.withValues(alpha: 0.85),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: PlantGrowthVisualizer3D(
                    profile: crop,
                    actualHeightCm: actualHeight,
                    stageHeight: 162,
                    showRuler: true,
                    showHeightBadge: true,
                  ),
                ),
                // Informasi komoditas & status aktual.
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: crop.accentColor,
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
                              color: crop.tintColor,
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Detail',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: crop.accentColor,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 15,
                                color: crop.accentColor,
                              ),
                            ],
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
