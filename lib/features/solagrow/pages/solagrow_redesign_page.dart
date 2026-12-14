// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/cultivation_flow/widgets/crop_photo_widget.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/pages/solagrow_plant_detail_page.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_photo_journal_section.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_realistic_plant_widget.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';

/// Halaman **SOLAGROW** modern:
/// - Bagian **Tanaman Saya** (kartu foto besar, nama, umur, fase, status aktual).
/// - Bagian **Jelajahi** untuk menambahkan salah satu dari 7 komoditas standar.
/// - Detail tanaman lengkap, jadwal penyiraman manual, grafik perkembangan aktual,
///   dan pencatatan aktivitas (pertumbuhan, pemeriksaan SOLACARE, panen).
class SolagrowRedesignPage extends StatefulWidget {
  final SpaceCropId? initialCropId;
  final SolagrowStorageService storageService;
  final CultivationContextService contextService;

  const SolagrowRedesignPage({
    super.key,
    this.initialCropId,
    this.storageService = const SolagrowStorageService(),
    this.contextService = const CultivationContextService(),
  });

  @override
  State<SolagrowRedesignPage> createState() => _SolagrowRedesignPageState();
}

class _SolagrowRedesignPageState extends State<SolagrowRedesignPage> {
  static const Color _forestGreen = Color(0xFF24543A);

  List<SolagrowPlantRecord> _plants = [];
  List<SolagrowHarvestRecord> _harvests = [];
  List<SpacePlanRecord> _spacePlans = [];
  CultivationContext _activeContext = const CultivationContext();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final results = await Future.wait<dynamic>([
        widget.storageService.loadPlants(),
        widget.storageService.loadHarvests(),
        const SpaceStorageService().loadRecords(),
        widget.contextService.loadContext(),
      ]);
      if (!mounted) return;
      setState(() {
        _plants = results[0] as List<SolagrowPlantRecord>;
        _harvests = results[1] as List<SolagrowHarvestRecord>;
        _spacePlans = (results[2] as List<SpacePlanRecord>)
            .where((p) => p.isActivePlan)
            .toList();
        _activeContext = results[3] as CultivationContext;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _persistPlants({Iterable<String> deletedIds = const []}) async {
    await widget.storageService.savePlants(_plants, deletedIds: deletedIds);
  }

  Future<void> _persistHarvests() async {
    await widget.storageService.saveHarvests(_harvests);
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  Future<void> _showAddOrEditPlantDialog({
    SpaceCropId? presetCrop,
    SolagrowPlantRecord? editingPlant,
    int? editingIndex,
  }) async {
    SpaceCropId selectedCrop =
        editingPlant?.cropId ??
        presetCrop ??
        widget.initialCropId ??
        _activeContext.activeCropId;
    DateTime selectedDate = editingPlant?.plantingDate ?? DateTime.now();
    String heightText =
        editingPlant != null ? editingPlant.height.toStringAsFixed(1) : '10';
    String noteText = editingPlant?.note ?? '';
    int wateringInterval = editingPlant?.wateringIntervalDays ?? 1;

    // Otomatis hubungkan dengan rencana SOLASPACE aktif jika tersedia
    String? linkedPlanId =
        editingPlant?.planId ??
        (_activeContext.hasActivePlan ? _activeContext.activePlanId : null);
    String? linkedPlanTitle =
        editingPlant?.planTitle ??
        (_activeContext.hasActivePlan ? _activeContext.activePlanTitle : null);

    if (linkedPlanId == null && _spacePlans.isNotEmpty) {
      final matching = _spacePlans.where((p) => p.cropId == selectedCrop);
      if (matching.isNotEmpty) {
        linkedPlanId = matching.first.id;
        linkedPlanTitle = matching.first.title;
      }
    }

    final saved = await showDialog<SolagrowPlantRecord>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                editingPlant == null
                    ? 'Tambah ke Tanaman Saya'
                    : 'Edit Data Tanaman',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _forestGreen,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<SpaceCropId>(
                      key: const Key('solagrow_crop_dropdown'),
                      initialValue: selectedCrop,
                      decoration: const InputDecoration(
                        labelText: 'Komoditas (7 Standar Solanaceae)',
                        border: OutlineInputBorder(),
                      ),
                      items: SpaceCropId.values
                          .map(
                            (crop) => DropdownMenuItem(
                              value: crop,
                              child: Text(crop.displayName),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedCrop = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tanggal Tanam',
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        child: Text(_formatDate(selectedDate)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('solagrow_height_field'),
                      initialValue: heightText,
                      onChanged: (v) => heightText = v,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Tinggi Awal / Saat Ini (cm)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: wateringInterval,
                      decoration: const InputDecoration(
                        labelText: 'Jadwal Siram Manual',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('Setiap 1 hari')),
                        DropdownMenuItem(value: 2, child: Text('Setiap 2 hari')),
                        DropdownMenuItem(value: 3, child: Text('Setiap 3 hari')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => wateringInterval = val);
                        }
                      },
                    ),
                    if (_spacePlans.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        initialValue: _spacePlans.any((p) => p.id == linkedPlanId)
                            ? linkedPlanId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Hubungkan Rencana SOLASPACE (Opsional)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tidak dihubungkan'),
                          ),
                          ..._spacePlans.map(
                            (plan) => DropdownMenuItem<String?>(
                              value: plan.id,
                              child: Text(
                                '${plan.title} (${plan.cropId.displayName})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setDialogState(() {
                            linkedPlanId = val;
                            linkedPlanTitle = val == null
                                ? null
                                : _spacePlans
                                    .firstWhere((p) => p.id == val)
                                    .title;
                          });
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('solagrow_note_field'),
                      initialValue: noteText,
                      onChanged: (v) => noteText = v,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Budidaya (Opsional)',
                        border: OutlineInputBorder(),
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
                  key: const Key('solagrow_save_plant_button'),
                  onPressed: () {
                    final parsedHeight =
                        double.tryParse(
                          heightText.trim().replaceAll(',', '.'),
                        ) ??
                        0.0;
                    if (parsedHeight < 0) return;

                    final record = SolagrowPlantRecord(
                      id: (editingPlant != null &&
                              editingPlant.id.trim().isNotEmpty)
                          ? editingPlant.id
                          : SolagrowPlantRecord.generateId(),
                      name: selectedCrop.displayName,
                      cropId: selectedCrop,
                      plantingDate: selectedDate,
                      height: parsedHeight,
                      note: noteText.trim(),
                      history: editingPlant?.history ?? const [],
                      planId: linkedPlanId,
                      planTitle: linkedPlanTitle,
                      wateringIntervalDays: wateringInterval,
                      lastWateredAt: editingPlant?.lastWateredAt,
                    );
                    Navigator.pop(ctx, record);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == null) return;

    setState(() {
      var targetIdx = editingIndex ?? -1;
      if (editingPlant != null && editingPlant.id.trim().isNotEmpty) {
        final byId = _plants.indexWhere((p) => p.id == editingPlant.id);
        if (byId >= 0) targetIdx = byId;
      }
      if (targetIdx >= 0 && targetIdx < _plants.length) {
        _plants[targetIdx] = saved;
      } else {
        _plants.insert(0, saved);
      }
    });
    await _persistPlants();
    await widget.contextService.setActiveCrop(
      saved.cropId,
      plantName: saved.name,
    );
  }

  Future<SolagrowPlantRecord?> _logGrowthForPlant(
    SolagrowPlantRecord plant,
  ) async {
    String heightText = plant.height.toStringAsFixed(1);
    String noteText = '';

    final entry = await showDialog<SolagrowGrowthEntry>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Catat Pertumbuhan • ${plant.name}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('solagrow_growth_height_field'),
                initialValue: heightText,
                onChanged: (v) => heightText = v,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tinggi Terbaru (cm)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('solagrow_growth_note_field'),
                initialValue: noteText,
                onChanged: (v) => noteText = v,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan Aktivitas / Kondisi',
                  hintText: 'Contoh: daun baru bertambah, ajir terpasang',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('solagrow_growth_save_button'),
              onPressed: () {
                final newHeight = double.tryParse(
                  heightText.trim().replaceAll(',', '.'),
                );
                if (newHeight == null || newHeight < 0) return;
                Navigator.pop(
                  ctx,
                  SolagrowGrowthEntry(
                    recordedAt: DateTime.now(),
                    previousHeight: plant.height,
                    newHeight: newHeight,
                    note: noteText.trim(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (entry == null) return null;

    final idx = _plants.indexOf(plant);
    final updated = plant.copyWith(
      height: entry.newHeight,
      history: [...plant.history, entry],
    );
    if (idx != -1) {
      setState(() => _plants[idx] = updated);
      await _persistPlants();
    }
    return updated;
  }

  Future<SolagrowPlantRecord> _markPlantWatered(
    SolagrowPlantRecord plant,
  ) async {
    final idx = _plants.indexOf(plant);
    final updated = plant.copyWith(lastWateredAt: DateTime.now());
    if (idx != -1) {
      setState(() => _plants[idx] = updated);
      await _persistPlants();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Penyiraman ${plant.name} hari ini telah dicatat.'),
          backgroundColor: _forestGreen,
        ),
      );
    }
    return updated;
  }

  Future<void> _logHarvestForPlant(SolagrowPlantRecord plant) async {
    String weightText = '';
    String noteText = '';
    DateTime harvestDate = DateTime.now();

    final record = await showDialog<SolagrowHarvestRecord>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Catat Panen • ${plant.name}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('solagrow_harvest_weight_field'),
                initialValue: weightText,
                onChanged: (v) => weightText = v,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Berat Panen (kg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: noteText,
                onChanged: (v) => noteText = v,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan Panen (Opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('solagrow_harvest_save_button'),
              onPressed: () {
                final weight = double.tryParse(
                  weightText.trim().replaceAll(',', '.'),
                );
                if (weight == null || weight <= 0) return;
                Navigator.pop(
                  ctx,
                  SolagrowHarvestRecord(
                    id: SolagrowHarvestRecord.generateId(),
                    plantName: plant.name,
                    cropId: plant.cropId,
                    harvestDate: harvestDate,
                    weight: weight,
                    note: noteText.trim(),
                    planId: plant.planId,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (record == null) return;
    setState(() => _harvests.insert(0, record));
    await _persistHarvests();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Panen ${record.plantName} (${record.weight.toStringAsFixed(1)} kg) tersimpan ke SOLAHARVEST.',
          ),
          backgroundColor: _forestGreen,
        ),
      );
    }
  }

  Future<bool> _confirmDeletePlant(SolagrowPlantRecord plant) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Tanaman?'),
        content: Text(
          'Hapus "${plant.name}" beserta catatan pertumbuhannya dari SOLAGROW?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    setState(() {
      _plants.removeWhere((p) =>
          (plant.id.isNotEmpty && p.id == plant.id) || identical(p, plant));
    });
    await _persistPlants(deletedIds: [plant.effectiveId]);
    return true;
  }

  Future<void> _savePhotoJournalEntry(
    SolagrowPlantRecord plant,
    SolagrowPhotoJournalEntry entry,
  ) async {
    final idx = _plants.indexWhere((p) => p.effectiveId == plant.effectiveId);
    if (idx < 0) return;
    final current = _plants[idx];
    final updatedPlant = current.copyWith(
      photoJournal: [entry, ...current.photoJournal],
    );
    setState(() {
      _plants[idx] = updatedPlant;
    });
    await _persistPlants();
  }

  Future<void> _openPlantDetail(SolagrowPlantRecord plant) async {
    await Navigator.push(
      context,
      buildSolaterraPageRoute(
        SolagrowPlantDetailPage(
          plant: plant,
          allHarvests: _harvests,
          onLogGrowth: _logGrowthForPlant,
          onMarkWatered: _markPlantWatered,
          onLogHarvest: _logHarvestForPlant,
          onEditPlant: (p) async {
            final idx = _plants.indexOf(p);
            await _showAddOrEditPlantDialog(
              editingPlant: p,
              editingIndex: idx >= 0 ? idx : null,
            );
            return idx >= 0 && idx < _plants.length ? _plants[idx] : null;
          },
          onDeletePlant: _confirmDeletePlant,
          onSaveJournalEntry: _savePhotoJournalEntry,
        ),
      ),
    );
    if (!mounted) return;
    await _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solagrow);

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
              width: 30,
              height: 30,
              shadowColor: palette.primary,
              shadowOpacity: 0.24,
            ),
            const SizedBox(width: 8),
            Text(
              'SOLAGROW',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: palette.primary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('solagrow_add_plant_fab'),
            tooltip: 'Tambah tanaman',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _showAddOrEditPlantDialog(),
          ),
        ],
      ),
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: palette.primary))
              : RefreshIndicator(
                  color: palette.primary,
                  onRefresh: _loadAll,
                  child: ListView(
                    key: const Key('solagrow_list'),
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
                    children: [
                      _buildHeaderSummary(),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Tanaman Saya',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: palette.primary,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('solagrow_add_button'),
                            onPressed: () => _showAddOrEditPlantDialog(),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Tambah'),
                            style: TextButton.styleFrom(
                              foregroundColor: palette.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_plants.isEmpty)
                        _buildEmptyMyPlants()
                      else
                        for (var i = 0; i < _plants.length; i++)
                          _buildMyPlantCard(_plants[i], i),
                      if (_plants.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        SolagrowPhotoJournalSection(
                          plants: _plants,
                          onEntrySaved: _savePhotoJournalEntry,
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        'Jelajahi Komoditas',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Tambahkan salah satu dari 7 komoditas standar SOLATERRA ke kebun Anda.',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 196,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: SolaterraCropCatalog.all.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (_, index) {
                            final crop = SolaterraCropCatalog.all[index];
                            return _buildExploreCropCard(crop);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildHeaderSummary() {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solagrow);
    final totalMeasurements = _plants.fold<int>(
      0,
      (sum, p) => sum + p.history.length,
    );
    final totalJournals = _plants.fold<int>(
      0,
      (sum, p) => sum + p.photoJournal.length,
    );
    return SolaterraGlassCard(
      accentColor: palette.primary,
      gradientColors: palette.cardGradient,
      child: Row(
        children: [
          SolaterraShapedLogo(
            assetPath: palette.assetPath,
            width: 44,
            height: 44,
            shadowColor: palette.primary,
            shadowOpacity: 0.25,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pelaksanaan & Smart Photo Journal',
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_plants.length} tanaman • $totalMeasurements catat tinggi • $totalJournals foto jurnal',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMyPlants() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(Icons.spa_outlined, size: 42, color: _forestGreen),
          const SizedBox(height: 10),
          const Text(
            'Belum Ada Tanaman Dipantau',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih komoditas dari bagian Jelajahi di bawah atau tekan Tambah untuk mulai mencatat pertumbuhan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildMyPlantCard(SolagrowPlantRecord plant, int index) {
    final profile = plant.cropProfile;
    final phase = profile.phaseForAgeDays(plant.ageDays);
    final dueWater = plant.isWateringDueToday;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('solagrow_my_plant_$index'),
          onTap: () => _openPlantDetail(plant),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _forestGreen.withValues(alpha: 0.12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SolagrowRealisticPlantWidget(
                      cropId: plant.cropId,
                      heightCm: plant.height > 0 ? plant.height : null,
                      height: 152,
                      showRuler: false,
                      showHeightBadge: false,
                      compact: true,
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.45),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: dueWater
                              ? const Color(0xFFD97706)
                              : const Color(0xFF1B7F46),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          dueWater ? 'Jadwal Siram' : 'Sudah Disiram',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 10,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  plant.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Umur ${plant.ageDays} HST • ${phase.name}',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 11.5,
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
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${plant.height.toStringAsFixed(1)} cm',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _forestGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          plant.planTitle != null && plant.planTitle!.isNotEmpty
                              ? 'Rencana: ${plant.planTitle}'
                              : 'Tanam: ${_formatDate(plant.plantingDate)} • ${plant.history.length} catatan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _logGrowthForPlant(plant),
                        style: TextButton.styleFrom(
                          foregroundColor: _forestGreen,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Catat Tumbuh',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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

  Widget _buildExploreCropCard(SolaterraCropProfile crop) {
    return SizedBox(
      width: 158,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('solagrow_explore_${crop.cropId.name}'),
          onTap: () => _showAddOrEditPlantDialog(presetCrop: crop.cropId),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CropPhotoWidget(
                  profile: crop,
                  width: 158,
                  height: 98,
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        crop.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _forestGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        crop.harvestWindowLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.add_circle_rounded,
                            size: 15,
                            color: crop.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Tanam Sekarang',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: crop.accentColor,
                              ),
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
      ),
    );
  }
}
