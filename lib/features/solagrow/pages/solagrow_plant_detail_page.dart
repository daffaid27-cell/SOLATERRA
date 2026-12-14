import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/widgets/crop_photo_widget.dart';
import 'package:solaterra/features/solacare/models/care_record.dart';
import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solacare/services/care_storage_service.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_photo_journal_section.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_realistic_plant_widget.dart';

/// Halaman detail tanaman pada SOLAGROW: foto besar dominan, kondisi aktual,
/// jadwal penyiraman & perawatan, grafik perkembangan aktual (jika tersedia),
/// serta riwayat aktivitas lintas SOLAGROW, SOLACARE, dan SOLAHARVEST.
class SolagrowPlantDetailPage extends StatefulWidget {
  final SolagrowPlantRecord plant;
  final List<SolagrowHarvestRecord> allHarvests;
  final Future<SolagrowPlantRecord?> Function(SolagrowPlantRecord plant)
  onLogGrowth;
  final Future<SolagrowPlantRecord> Function(SolagrowPlantRecord plant)
  onMarkWatered;
  final Future<void> Function(SolagrowPlantRecord plant) onLogHarvest;
  final Future<SolagrowPlantRecord?> Function(SolagrowPlantRecord plant)
  onEditPlant;
  final Future<bool> Function(SolagrowPlantRecord plant) onDeletePlant;
  final Future<void> Function(
    SolagrowPlantRecord plant,
    SolagrowPhotoJournalEntry entry,
  )? onSaveJournalEntry;

  const SolagrowPlantDetailPage({
    super.key,
    required this.plant,
    required this.allHarvests,
    required this.onLogGrowth,
    required this.onMarkWatered,
    required this.onLogHarvest,
    required this.onEditPlant,
    required this.onDeletePlant,
    this.onSaveJournalEntry,
  });

  @override
  State<SolagrowPlantDetailPage> createState() =>
      _SolagrowPlantDetailPageState();
}

class _SolagrowPlantDetailPageState extends State<SolagrowPlantDetailPage> {
  static const Color _forestGreen = Color(0xFF24543A);
  static const Color _cream = Color(0xFFF6F6EE);

  late SolagrowPlantRecord _plant;
  List<CareRecord> _relatedCare = const [];
  List<SolagrowHarvestRecord> _relatedHarvests = const [];

  @override
  void initState() {
    super.initState();
    _plant = widget.plant;
    _refreshRelatedHarvests(widget.allHarvests);
    _loadRelatedCare();
  }

  void _refreshRelatedHarvests(List<SolagrowHarvestRecord> harvests) {
    _relatedHarvests = harvests
        .where(
          (h) =>
              h.plantName.toLowerCase() == _plant.name.toLowerCase() ||
              h.cropId == _plant.cropId,
        )
        .toList()
      ..sort((a, b) => b.harvestDate.compareTo(a.harvestDate));
  }

  Future<void> _loadRelatedCare() async {
    try {
      final allCare = await CareStorageService().loadRecords();
      final filtered = allCare
          .where(
            (c) =>
                SolaterraCropCatalog.tryResolveCropId(c.plantType) ==
                _plant.cropId,
          )
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!mounted) return;
      setState(() => _relatedCare = filtered);
    } catch (_) {
      // Abaikan jika gagal memuat riwayat SOLACARE.
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final profile = _plant.cropProfile;
    final phase = profile.phaseForAgeDays(_plant.ageDays);
    final remainingHarvestDays = profile.estimatedDaysToHarvest(_plant.ageDays);
    final totalHarvestKg = _relatedHarvests.fold<double>(
      0.0,
      (sum, item) => sum + item.weight,
    );

    final palette = SolaterraModulePalette.of(SolaterraModuleId.solagrow);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SolaterraGlassBackground(
        palette: palette,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 150,
              pinned: true,
              backgroundColor: palette.primary,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                tooltip: 'Edit tanaman',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final updated = await widget.onEditPlant(_plant);
                  if (updated != null && mounted) {
                    setState(() => _plant = updated);
                  }
                },
              ),
              IconButton(
                tooltip: 'Hapus tanaman',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final deleted = await widget.onDeletePlant(_plant);
                  if (deleted && context.mounted) {
                    Navigator.pop(context, true);
                  }
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 16, 14),
              title: Text(
                _plant.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  CropPhotoWidget(profile: profile),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.15),
                          Colors.black.withValues(alpha: 0.72),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildRealisticGrowthStageCard(profile),
                const SizedBox(height: 14),
                _buildConditionSummary(profile, phase, remainingHarvestDays),
                const SizedBox(height: 14),
                _buildActionBar(),
                const SizedBox(height: 14),
                SolagrowPhotoJournalSection(
                  plants: [_plant],
                  fixedPlant: _plant,
                  onEntrySaved: (plant, entry) async {
                    if (widget.onSaveJournalEntry != null) {
                      await widget.onSaveJournalEntry!(plant, entry);
                    }
                    if (!mounted) return;
                    setState(() {
                      _plant = _plant.copyWith(
                        photoJournal: [entry, ..._plant.photoJournal],
                      );
                    });
                  },
                ),
                const SizedBox(height: 14),
                _buildWateringAndCareCard(profile),
                const SizedBox(height: 14),
                _buildGrowthChartCard(),
                const SizedBox(height: 14),
                _buildActivityHistoryCard(totalHarvestKg),
              ]),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildRealisticGrowthStageCard(SolaterraCropProfile profile) {
    final measured = _plant.height > 0;
    return Container(
      key: const Key('solagrow_detail_3d_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Visualisasi Pertumbuhan 3D',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                  ),
                ),
              ),
              Text(
                profile.displayName,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: profile.accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            measured
                ? 'Skala batang, daun, cabang, dan buah mengikuti tinggi aktual (${_plant.height.toStringAsFixed(1)} cm).'
                : 'Belum ada pengukuran tinggi. Catat tinggi aktual di bawah agar visual pertumbuhan menyesuaikan.',
            style: const TextStyle(fontSize: 11.5, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          SolagrowRealisticPlantWidget(
            cropId: _plant.cropId,
            heightCm: measured ? _plant.height : null,
            height: 195,
          ),
        ],
      ),
    );
  }

  Widget _buildConditionSummary(
    SolaterraCropProfile profile,
    CropGrowthPhase phase,
    int? remainingHarvestDays,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kondisi & Status Tanaman',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _forestGreen,
                      ),
                    ),
                    Text(
                      'Tanam: ${_formatDate(_plant.plantingDate)} • Data aktual & estimasi fase',
                      style: const TextStyle(
                        fontSize: 11.5,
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
                  color: const Color(0xFFEAF3EC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_plant.ageDays} HST',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                  ),
                ),
              ),
            ],
          ),
          if (_plant.planTitle != null && _plant.planTitle!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.grid_view_rounded,
                    size: 14,
                    color: Color(0xFF4338CA),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Terhubung rencana SOLASPACE: ${_plant.planTitle}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4338CA),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statBox(
                  label: 'Tinggi Aktual',
                  value: '${_plant.height.toStringAsFixed(1)} cm',
                  tag: 'Aktual',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statBox(
                  label: 'Estimasi Fase',
                  value: phase.name,
                  tag: 'Estimasi',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _statBox(
                  label: 'Catatan Tumbuh',
                  value: '${_plant.history.length} kali',
                  tag: 'Aktual',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statBox(
                  label: 'Estimasi Awal Panen',
                  value: remainingHarvestDays == 0
                      ? 'Memasuki masa panen'
                      : '± $remainingHarvestDays hari lagi',
                  tag: 'Estimasi',
                ),
              ),
            ],
          ),
          if (_plant.note.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Catatan manual: ${_plant.note}',
              style: const TextStyle(fontSize: 12.5, color: Colors.black87),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBox({
    required String label,
    required String value,
    required String tag,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Colors.black54),
                ),
              ),
              Text(
                tag,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: _forestGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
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

  Widget _buildActionBar() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          key: const Key('solagrow_detail_log_growth'),
          onPressed: () async {
            final updated = await widget.onLogGrowth(_plant);
            if (updated != null && mounted) {
              setState(() => _plant = updated);
            }
          },
          icon: const Icon(Icons.trending_up_rounded, size: 18),
          label: const Text('Catat Pertumbuhan'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _forestGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        OutlinedButton.icon(
          key: const Key('solagrow_detail_open_solacare'),
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SolacarePage(
                  initialCropId: _plant.cropId,
                  linkedPlantName: _plant.name,
                ),
              ),
            );
            await _loadRelatedCare();
          },
          icon: const Icon(Icons.health_and_safety_outlined, size: 18),
          label: const Text('Periksa SOLACARE'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFC62828),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        OutlinedButton.icon(
          key: const Key('solagrow_detail_log_harvest'),
          onPressed: () async {
            await widget.onLogHarvest(_plant);
            final refreshed = await const SolagrowStorageService().loadHarvests();
            if (!mounted) return;
            setState(() => _refreshRelatedHarvests(refreshed));
          },
          icon: const Icon(Icons.inventory_2_outlined, size: 18),
          label: const Text('Catat Panen'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFD97706),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWateringAndCareCard(SolaterraCropProfile profile) {
    final due = _plant.isWateringDueToday;
    final lastWateredText = _plant.lastWateredAt == null
        ? 'Belum pernah dicatat'
        : _formatDate(_plant.lastWateredAt!);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jadwal Penyiraman & Perawatan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _forestGreen,
                      ),
                    ),
                    Text(
                      'Berdasarkan jadwal manual pengguna (bukan sensor otomatis).',
                      style: TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: due
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFEAF3EC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  due ? 'Jadwal Siram' : 'Sudah Disiram',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: due ? const Color(0xFFB45309) : _forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Interval: setiap ${_plant.wateringIntervalDays} hari • Terakhir: $lastWateredText',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ),
              TextButton.icon(
                key: const Key('solagrow_detail_mark_watered'),
                onPressed: () async {
                  final updated = await widget.onMarkWatered(_plant);
                  if (!mounted) return;
                  setState(() => _plant = updated);
                },
                icon: const Icon(Icons.water_drop_outlined, size: 16),
                label: const Text('Catat Siram'),
                style: TextButton.styleFrom(foregroundColor: _forestGreen),
              ),
            ],
          ),
          const Divider(height: 18),
          for (final guide in profile.careGuides.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 14,
                      color: _forestGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      guide,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGrowthChartCard() {
    final entries = _plant.history;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Statistik Perkembangan Tinggi',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 4),
          if (entries.isEmpty)
            const Text(
              'Belum ada riwayat pengukuran tinggi. Gunakan tombol "Catat Pertumbuhan" untuk membangun grafik perkembangan aktual.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            )
          else ...[
            Text(
              '${entries.length} pengukuran tercatat (satuan cm)',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: _forestGreen,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: _forestGreen.withValues(alpha: 0.12),
                      ),
                      spots: [
                        for (var i = 0; i < entries.length; i++)
                          FlSpot(i.toDouble(), entries[i].newHeight),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActivityHistoryCard(double totalHarvestKg) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Riwayat Aktivitas Tanaman',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 10),
          if (_plant.history.isEmpty &&
              _relatedCare.isEmpty &&
              _relatedHarvests.isEmpty)
            const Text(
              'Belum ada riwayat pertumbuhan, pemeriksaan kesehatan, atau panen untuk tanaman ini.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            )
          else ...[
            if (_plant.history.isNotEmpty) ...[
              const Text(
                'Pertumbuhan (SOLAGROW)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _forestGreen,
                ),
              ),
              const SizedBox(height: 6),
              for (final entry in _plant.history.reversed.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${_formatDate(entry.recordedAt)}: ${entry.previousHeight.toStringAsFixed(1)} → ${entry.newHeight.toStringAsFixed(1)} cm${entry.note.isNotEmpty ? ' (${entry.note})' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
            ],
            if (_relatedCare.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Pemeriksaan Kesehatan (SOLACARE)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFC62828),
                ),
              ),
              const SizedBox(height: 6),
              for (final care in _relatedCare.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${_formatDate(care.createdAt)}: ${care.analysisResult?.conditionName ?? care.analysisStatus}',
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
            ],
            if (_relatedHarvests.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Panen (SOLAHARVEST • Total ${totalHarvestKg.toStringAsFixed(1)} kg)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(height: 6),
              for (final h in _relatedHarvests.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${_formatDate(h.harvestDate)}: ${h.weight.toStringAsFixed(1)} kg${h.note.isNotEmpty ? ' (${h.note})' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
