import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';
import 'package:solaterra/features/cloud_sync/services/session_photo_memory_cache.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_dimension_models.dart';
import 'package:solaterra/features/solaspace/models/garden_economics_models.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_equipment_models.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_water_models.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_garden_before_after_page.dart';
import 'package:solaterra/features/solaspace/services/garden_analysis_runner.dart';
import 'package:solaterra/features/solaspace/services/garden_storage_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_service.dart';
import 'package:solaterra/features/solaspace/services/garden_visualization_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/garden_recommendation_widgets.dart';
import 'package:solaterra/features/solaspace/widgets/garden_v2_tabs.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';

/// Halaman hasil terintegrasi AI Smart Garden Planner V2 (SOLASPACE).
///
/// Mengorganisasikan 12 bagian hasil ke dalam 5 tab agar ringkas dan nyaman
/// dinavigasikan:
/// 1. Ringkasan (Analisis lokasi, Estimasi dimensi + koreksi manual, Sistem & alternatif, Tanaman, Tata letak & langkah pemasangan, Peringatan keselamatan)
/// 2. Listrik (Kebutuhan pencahayaan + Analisis listrik deterministik + diagram konseptual)
/// 3. Air & Pompa (Perhitungan air, reservoir, debit, head & pompa deterministik)
/// 4. Ekonomi (Terintegrasi dengan `SpaceEconomicsService`)
/// 5. Peralatan (8 kategori peralatan, Estimasi biaya keseluruhan, Peringatan & asumsi)
class SolaspaceAiGardenResultPage extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenAnalysisRunner? runner;
  final GardenStorageService? storageService;
  final CloudSyncService? cloudSyncService;
  final GardenVisualizationService? visualizationService;
  final GardenVisualizationStorageService? visualizationStorageService;
  final ValueChanged<GardenPlanRecord>? onRecordUpdated;

  const SolaspaceAiGardenResultPage({
    super.key,
    required this.record,
    this.runner,
    this.storageService,
    this.cloudSyncService,
    this.visualizationService,
    this.visualizationStorageService,
    this.onRecordUpdated,
  });

  @override
  State<SolaspaceAiGardenResultPage> createState() =>
      _SolaspaceAiGardenResultPageState();
}

class _SolaspaceAiGardenResultPageState
    extends State<SolaspaceAiGardenResultPage> {
  late GardenPlanRecord _record;
  bool _isRetrying = false;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
  }

  Future<void> _persistUpdate(GardenPlanRecord updated) async {
    if (!mounted) return;
    setState(() => _record = updated);
    widget.onRecordUpdated?.call(updated);
    final storage = widget.storageService ?? widget.runner?.storageService;
    if (storage != null) {
      try {
        await storage.updateRecord(updated);
      } catch (_) {
        // Pertahankan state UI meski penyimpanan gagal sementara.
      }
    }
  }

  Future<void> _handleRetry() async {
    final runner = widget.runner;
    if (runner == null || _isRetrying) return;

    setState(() => _isRetrying = true);
    try {
      final outcome = await runner.runOnExistingRecord(
        _record,
        cloudSyncService: widget.cloudSyncService,
        markPendingInStorage: true,
        onPendingSaved: (pending) {
          if (!mounted) return;
          setState(() => _record = pending);
          widget.onRecordUpdated?.call(pending);
        },
      );
      if (!mounted) return;
      setState(() => _record = outcome.record);
      widget.onRecordUpdated?.call(outcome.record);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor: outcome.isSuccess
              ? SpaceColors.forestGreen
              : SpaceColors.tomatoRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRetrying = false);
      }
    }
  }

  Future<void> _showCorrectDimensionDialog() async {
    final currentEst = _record.effectiveDimensionEstimation;
    final lengthCtrl = TextEditingController(
      text: (currentEst?.lengthRange.representativeM ??
                  _record.input.estimatedLengthM)
              ?.toStringAsFixed(1) ??
          '',
    );
    final widthCtrl = TextEditingController(
      text: (currentEst?.widthRange.representativeM ??
                  _record.input.estimatedWidthM)
              ?.toStringAsFixed(1) ??
          '',
    );
    final heightCtrl = TextEditingController(
      text: (currentEst?.heightRange?.representativeM ??
                  _record.input.estimatedHeightM)
              ?.toStringAsFixed(1) ??
          '',
    );

    final updated = await showDialog<GardenDimensionEstimation>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Koreksi Ukuran Ruang (Manual)',
          style: TextStyle(
            color: SpaceColors.forestGreen,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Masukkan hasil ukur meteran untuk memperbarui dimensi pada catatan ini.',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('garden_dim_dialog_length'),
                controller: lengthCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Panjang Aktual (m) *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('garden_dim_dialog_width'),
                controller: widthCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Lebar Aktual (m) *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('garden_dim_dialog_height'),
                controller: heightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Tinggi Bebas (m) — Opsional',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('garden_dim_dialog_save'),
            onPressed: () {
              double? parse(String s) =>
                  double.tryParse(s.trim().replaceAll(',', '.'));
              final l = parse(lengthCtrl.text);
              final w = parse(widthCtrl.text);
              final hRaw = heightCtrl.text.trim();
              final h = hRaw.isEmpty ? null : parse(hRaw);
              if (l == null ||
                  l < GardenPlantPreferences.minDimensionM ||
                  l > GardenPlantPreferences.maxDimensionM ||
                  w == null ||
                  w < GardenPlantPreferences.minDimensionM ||
                  w > GardenPlantPreferences.maxDimensionM) {
                return;
              }
              if (hRaw.isNotEmpty &&
                  (h == null ||
                      h < GardenPlantPreferences.minHeightM ||
                      h > GardenPlantPreferences.maxHeightM)) {
                return;
              }
              final base = currentEst ??
                  const GardenDimensionEstimation(
                    lengthRange: EstimatedDimensionRange(),
                    widthRange: EstimatedDimensionRange(),
                    confidence: DimensionConfidence.perkiraanKasar,
                    isRoughEstimateOnly: true,
                  );
              Navigator.pop(
                ctx,
                base.applyUserCorrection(lengthM: l, widthM: w, heightM: h),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SpaceColors.forestGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan Ukuran'),
          ),
        ],
      ),
    );

    if (updated != null) {
      await _persistUpdate(_record.copyWith(dimensionOverride: updated));
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$d/$m/${date.year} • $h:$min';
  }

  String _formatNum(double value) {
    final s = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1);
    return s.replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: SpaceColors.botanicalCream,
        appBar: AppBar(
          backgroundColor: SpaceColors.botanicalCream,
          foregroundColor: SpaceColors.forestGreen,
          title: const Text(
            'Hasil AI Garden Planner',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: SpaceColors.forestGreen,
            unselectedLabelColor: Colors.black54,
            indicatorColor: SpaceColors.forestGreen,
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            tabs: [
              Tab(key: Key('garden_result_tab_overview'), text: 'Ringkasan'),
              Tab(key: Key('garden_result_tab_electrical'), text: 'Listrik'),
              Tab(key: Key('garden_result_tab_water'), text: 'Air & Pompa'),
              Tab(key: Key('garden_result_tab_economics'), text: 'Ekonomi'),
              Tab(key: Key('garden_result_tab_equipment'), text: 'Peralatan'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildOverviewTab(),
            GardenElectricalTabView(
              record: _record,
              onInputChanged: (GardenElectricalCalculationInput next) {
                _persistUpdate(_record.copyWith(electricalInput: next));
              },
            ),
            GardenWaterTabView(
              record: _record,
              onInputChanged: (GardenWaterCalculationInput next) {
                _persistUpdate(_record.copyWith(waterInput: next));
              },
            ),
            GardenEconomicsTabView(
              record: _record,
              onConfigChanged: (GardenEconomicsConfig next) {
                _persistUpdate(_record.copyWith(economicsConfig: next));
              },
            ),
            GardenEquipmentAndCostTabView(
              record: _record,
              onPricesChanged: (Map<String, GardenEquipmentPriceEntry> next) {
                _persistUpdate(
                  _record.copyWith(equipmentPriceOverrides: next),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final result = _record.result;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _buildPhotoAndHeaderCard(),
        const SizedBox(height: 14),
        GardenDimensionDisclaimerBanner(
          text: result?.dimensionDisclaimer ?? kGardenDimensionDisclaimer,
        ),
        const SizedBox(height: 14),
        GardenDimensionEstimationCard(
          estimation: _record.effectiveDimensionEstimation,
          input: _record.input,
          onCorrectDimensions: _showCorrectDimensionDialog,
        ),
        const SizedBox(height: 14),
        if (result == null)
          _buildNoResultState()
        else ...[
          if (!result.isPhotoSufficient) ...[
            _buildPhotoLimitationBanner(result),
            const SizedBox(height: 14),
          ],
          _buildLocationOverviewCard(result),
          const SizedBox(height: 14),
          _buildRecommendedSystemCard(result),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('garden_result_create_visualization_button'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SolaspaceGardenBeforeAfterPage(
                      record: _record,
                      visualizationService: widget.visualizationService,
                      storageService: widget.visualizationStorageService,
                      cloudSyncService: widget.cloudSyncService,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.potatoGold,
                foregroundColor: SpaceColors.forestGreen,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.compare_rounded, size: 20),
              label: const Text(
                'Buat Visualisasi Kebun',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
            ),
          ),
          if (_record.analysisStatus == GardenAnalysisStatus.completed) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('garden_result_ask_solaly_button'),
                onPressed: () {
                  final gardenContext =
                      SolalyContextBuilder.buildAiGardenFocusContext(_record);
                  if (gardenContext == null) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SolalyPage(
                        initialPrompt:
                            'Tolong jelaskan dan evaluasi hasil rencana AI Garden "${_record.title}" ini.',
                        focusedSpaceContext: gardenContext,
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: SpaceColors.forestGreen,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: SpaceColors.forestGreen),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.smart_toy_outlined, size: 19),
                label: const Text(
                  'Tanya SOLALY tentang Rencana Ini',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          GardenSchematicDiagramCard(
            input: _record.input,
            result: result,
            dimensionEstimation: _record.effectiveDimensionEstimation,
          ),
          if (result.alternativeSystems.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildAlternativesCard(result),
          ],
          const SizedBox(height: 14),
          _buildSuitablePlantsCard(result),
          const SizedBox(height: 14),
          _buildRackAndContainerCard(result),
          const SizedBox(height: 14),
          GardenSafetyWarningCard(notes: result.safetyNotes),
          const SizedBox(height: 14),
          _buildInstallationStepsCard(result),
          const SizedBox(height: 14),
          _buildAssumptionsAndDisclaimerCard(result),
        ],
        if (widget.runner != null) ...[
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('garden_result_retry_button'),
              onPressed: _isRetrying ? null : _handleRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: SpaceColors.forestGreen,
                side: const BorderSide(color: SpaceColors.forestGreen),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isRetrying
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
                _isRetrying
                    ? 'Menganalisis Ulang...'
                    : 'Analisis Ulang dengan AI',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhotoAndHeaderCard() {
    final input = _record.input;
    final sync = widget.cloudSyncService ?? CloudSyncService.instance;
    final hasFile = !kIsWeb &&
        _record.imagePath.isNotEmpty &&
        localPhotoFileExistsSync(_record.imagePath);
    final hasCachedBytes = SessionPhotoMemoryCache.instance.getBytes(
          userId: sync.effectiveUserId,
          moduleName: 'solaspace',
          recordId: _record.id,
        ) !=
        null;
    final hasCloudPhoto = _record.cloudPhotoPath?.trim().isNotEmpty ?? false;
    final dimsText = input.hasManualLengthAndWidth
        ? (input.estimatedHeightM != null
            ? 'Input ${_formatNum(input.estimatedLengthM!)} × ${_formatNum(input.estimatedWidthM!)} × ${_formatNum(input.estimatedHeightM!)} m'
            : 'Input ${_formatNum(input.estimatedLengthM!)} × ${_formatNum(input.estimatedWidthM!)} m')
        : 'Dimensi dari estimasi foto';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasFile || hasCachedBytes || hasCloudPhoto)
            SizedBox(
              width: double.infinity,
              height: 200,
              child: CloudPhotoImage(
                localPath: _record.imagePath,
                cloudPhotoPath: _record.cloudPhotoPath,
                cacheModule: 'solaspace',
                cacheRecordId: _record.id,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: _buildMissingPhotoPlaceholder(),
              ),
            )
          else
            _buildMissingPhotoPlaceholder(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        _record.title,
                        style: const TextStyle(
                          color: SpaceColors.forestGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 16.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GardenStatusBadge(status: _record.analysisStatus),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(_record.createdAt),
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _InfoPill(
                      Icons.place_outlined,
                      _record.result != null
                          ? 'Lokasi AI: ${_record.result!.detectedLocationType.displayName}'
                          : (input.locationType != null
                              ? input.locationType!.displayName
                              : 'Lokasi: Deteksi AI'),
                    ),
                    _InfoPill(Icons.straighten_rounded, dimsText),
                    if (input.lightCondition != null)
                      _InfoPill(
                        Icons.wb_sunny_outlined,
                        input.lightCondition!.displayName,
                      ),
                    if (input.powerAvailability != null)
                      _InfoPill(
                        Icons.bolt_outlined,
                        input.powerAvailability!.displayName,
                      ),
                    if (input.waterAvailability != null)
                      _InfoPill(
                        Icons.water_drop_outlined,
                        input.waterAvailability!.displayName,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Preferensi tanaman: ${input.desiredPlantsSummary}',
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissingPhotoPlaceholder() {
    return Container(
      width: double.infinity,
      height: 140,
      color: SpaceColors.infoBackground,
      alignment: Alignment.center,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: SpaceColors.forestGreen,
            size: 32,
          ),
          SizedBox(height: 6),
          Text(
            'Pratinjau foto lokal tidak tersedia',
            style: TextStyle(color: Colors.black54, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultState() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _record.isAnalyzing
                ? 'Analisis Sedang Berlangsung'
                : 'Hasil Analisis Belum Tersedia',
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _record.errorMessage ??
                'Belum ada hasil rekomendasi yang tersimpan untuk catatan ini. '
                    'Anda dapat menekan tombol Analisis Ulang di bawah.',
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoLimitationBanner(GardenAnalysisResult result) {
    return Container(
      key: const Key('garden_result_photo_limitation_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.photo_camera_outlined,
                color: Color(0xFF7A4F01),
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'Keterbatasan Kualitas Foto',
                style: TextStyle(
                  color: Color(0xFF7A4F01),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GardenBulletList(
            items: result.photoQualityNotes,
            bulletColor: const Color(0xFF7A4F01),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationOverviewCard(GardenAnalysisResult result) {
    final locColor = result.isLocationUncertain
        ? const Color(0xFF7A4F01)
        : SpaceColors.forestGreen;
    final locBg = result.isLocationUncertain
        ? const Color(0xFFFFF6DE)
        : SpaceColors.infoBackground;

    return GardenSectionCard(
      title: 'Ringkasan Kondisi Lokasi',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const Key('garden_result_detected_location_badge'),
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: locBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: locColor.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 15, color: locColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Deteksi Lokasi dari Foto: ${result.detectedLocationType.displayName}',
                        style: TextStyle(
                          color: locColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Keyakinan deteksi: ${result.detectedLocationConfidence}'
                  '${result.detectedLocationReason.isNotEmpty ? ' — ${result.detectedLocationReason}' : ''}',
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            result.locationSummary,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          if (result.locationPotentials.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Potensi Lokasi',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            GardenBulletList(
              items: result.locationPotentials,
              bulletColor: SpaceColors.leafGreen,
            ),
          ],
          if (result.locationConstraints.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Hambatan Lokasi',
              style: TextStyle(
                color: SpaceColors.tomatoRed,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            GardenBulletList(
              items: result.locationConstraints,
              bulletColor: SpaceColors.tomatoRed,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecommendedSystemCard(GardenAnalysisResult result) {
    final sys = result.recommendedSystem;
    return Container(
      key: const Key('garden_result_recommended_system_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [SpaceColors.forestGreen, SpaceColors.forestGreenLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: SpaceColors.potatoGold,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'SISTEM KEBUN UTAMA YANG DIREKOMENDASIKAN',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            sys.name,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            sys.suitabilityReason,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          if (sys.spaceUsageNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                sys.spaceUsageNote,
                style: const TextStyle(
                  color: Color(0xFFEAF4EC),
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: GardenUtilitySummaryChips(result: result),
          ),
        ],
      ),
    );
  }

  Widget _buildAlternativesCard(GardenAnalysisResult result) {
    return GardenSectionCard(
      title: 'Alternatif Sistem Kebun',
      icon: Icons.alt_route_rounded,
      child: Column(
        children: result.alternativeSystems.map((alt) {
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SpaceColors.botanicalCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alt.name,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (alt.reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    alt.reason,
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  ),
                ],
                if (alt.tradeOff.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Pertimbangan: ${alt.tradeOff}',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSuitablePlantsCard(GardenAnalysisResult result) {
    return GardenSectionCard(
      title: 'Tanaman Solanaceae yang Cocok',
      subtitle:
          'Dibatasi pada 7 komoditas famili Solanaceae target SOLATERRA sesuai kondisi lokasi.',
      icon: Icons.eco_outlined,
      child: result.suitablePlants.isEmpty
          ? const Text(
              'Belum ada komoditas Solanaceae target yang langsung disarankan '
              'pada kondisi lokasi saat ini tanpa penyesuaian (misalnya penambahan '
              'pencahayaan/grow light, perbaikan sirkulasi udara, atau wadah bervolume memadai).',
              style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.45),
            )
          : Column(
              children: result.suitablePlants.map((plant) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SpaceColors.infoBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plant.name,
                        style: const TextStyle(
                          color: SpaceColors.forestGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      if (plant.reason.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          plant.reason,
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ],
                      if (plant.careNote.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Tips: ${plant.careNote}',
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildRackAndContainerCard(GardenAnalysisResult result) {
    final rack = result.rackAndContainerNeeds;
    return GardenSectionCard(
      title: 'Kebutuhan Rak & Wadah',
      icon: Icons.shelves,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rack.summary.isNotEmpty) ...[
            Text(
              rack.summary,
              style: const TextStyle(fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 8),
          ],
          GardenBulletList(items: rack.items),
        ],
      ),
    );
  }

  Widget _buildInstallationStepsCard(GardenAnalysisResult result) {
    return GardenSectionCard(
      title: 'Langkah Pemasangan',
      icon: Icons.format_list_numbered_rounded,
      child: GardenBulletList(
        items: result.installationSteps,
        numbered: true,
      ),
    );
  }

  Widget _buildAssumptionsAndDisclaimerCard(GardenAnalysisResult result) {
    return GardenSectionCard(
      title: 'Asumsi & Disclaimer',
      icon: Icons.info_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result.assumptions.isNotEmpty) ...[
            const Text(
              'Asumsi Perencanaan',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 5),
            GardenBulletList(items: result.assumptions),
            const SizedBox(height: 8),
          ],
          Text(
            result.generalDisclaimer,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: SpaceColors.forestGreen),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
