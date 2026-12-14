// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_ai_garden_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_plan_form_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

/// Halaman beranda SOLASPACE: ringkasan rencana aktual, peringatan konflik
/// aset bersama aktif, tab riwayat Aktif vs Selesai & Arsip, aksi siklus hidup
/// rencana, serta pintu masuk ke formulir perencanaan dan halaman hasil.
class SolaspacePage extends StatefulWidget {
  final SpaceStorageService storageService;
  final SpaceEconomicsService economicsService;
  final SpacePlannerService plannerService;

  const SolaspacePage({
    super.key,
    this.storageService = const SpaceStorageService(),
    this.economicsService = const SpaceEconomicsService(),
    this.plannerService = const SpacePlannerService(),
  });

  @override
  State<SolaspacePage> createState() => _SolaspacePageState();
}

class _SolaspacePageState extends State<SolaspacePage> {
  List<SpacePlanRecord> _activeRecords = const [];
  List<SpacePlanRecord> _archivedRecords = const [];
  SpaceSharedAssetValidationResult _sharedAssetValidation =
      const SpaceSharedAssetValidationResult();
  int _selectedTabIndex = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  int get _activeCount => _activeRecords.length;

  int get _completedCount => _archivedRecords
      .where((r) => r.lifecycleStatus == SpacePlanLifecycleStatus.completed)
      .length;

  int get _archivedCount => _archivedRecords
      .where((r) => r.lifecycleStatus == SpacePlanLifecycleStatus.archived)
      .length;

  Future<void> _loadAllData() async {
    final results = await Future.wait<List<SpacePlanRecord>>([
      widget.storageService.loadActiveRecords(),
      widget.storageService.loadArchivedRecords(),
    ]);
    final active = results[0];
    final archived = results[1];
    final validation =
        widget.economicsService.validateActiveSharedAssetAllocations(active);

    if (!mounted) return;
    setState(() {
      _activeRecords = active;
      _archivedRecords = archived;
      _sharedAssetValidation = validation;
      _isLoading = false;
    });
  }

  Future<void> _openCreatePlanForm() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SolaspacePlanFormPage(
          plannerService: widget.plannerService,
          storageService: widget.storageService,
        ),
      ),
    );
    await _loadAllData();
  }

  Future<void> _openAiGardenPlanner() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SolaspaceAiGardenPage(),
      ),
    );
  }

  Future<void> _openRecordDetail(SpacePlanRecord record) async {
    final latestRecords = await widget.storageService.loadRecords();
    SpacePlanRecord freshRecord = record;
    for (final item in latestRecords) {
      if (item.id == record.id) {
        freshRecord = item;
        break;
      }
    }

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SolaspaceResultPage(
          record: freshRecord,
          economicsService: widget.economicsService,
          storageService: widget.storageService,
        ),
      ),
    );
    await _loadAllData();
  }

  Future<void> _updateStatus(
    SpacePlanRecord record,
    SpacePlanLifecycleStatus targetStatus,
  ) async {
    await widget.storageService.updateLifecycleStatus(record.id, targetStatus);
    await _loadAllData();
  }

  Future<void> _confirmAndDelete(SpacePlanRecord record) async {
    final title =
        record.title.trim().isEmpty ? record.cropId.displayName : record.title;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Hapus Rencana?',
          style: TextStyle(
            color: SpaceColors.forestGreen,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        content: Text(
          'Rencana "$title" beserta data analisis ekonominya akan dihapus '
          'permanen dari penyimpanan perangkat.',
          style: const TextStyle(fontSize: 12.5, height: 1.45),
        ),
        actions: [
          TextButton(
            key: const Key('solaspace_delete_cancel_button'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('solaspace_delete_confirm_button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: SpaceColors.tomatoRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await widget.storageService.deleteRecord(record.id);
    await _loadAllData();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final displayedRecords =
        _selectedTabIndex == 0 ? _activeRecords : _archivedRecords;
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solaspace);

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
              'SOLASPACE',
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
          child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _buildHeroCard(),
          const SizedBox(height: 16),
          _buildStatsRow(),
          if (_sharedAssetValidation.errors.isNotEmpty ||
              _sharedAssetValidation.warnings.isNotEmpty) ...[
            const SizedBox(height: 16),
            SpaceSharedAssetNoticeBanner(
              key: const Key('solaspace_home_shared_asset_banner'),
              validation: _sharedAssetValidation,
            ),
          ],
          const SizedBox(height: 18),
          _buildHistoryTabSwitcher(),
          const SizedBox(height: 14),
          if (_isLoading)
            _buildLoadingCard()
          else if (displayedRecords.isEmpty)
            _buildEmptyStateCard(_selectedTabIndex == 0)
          else
            ...displayedRecords.map(_buildRecordCard),
        ],
      ),
      ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [SpaceColors.forestGreen, SpaceColors.forestGreenLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.calculate_outlined,
            color: SpaceColors.potatoGold,
            size: 32,
          ),
          const SizedBox(height: 10),
          const Text(
            'Perencanaan Lahan & Analisis Usaha Tani',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Hitung kapasitas tanam, tata letak wadah atau bedengan, estimasi '
            'hasil panen tervalidasi, serta biaya produksi dan keuntungan '
            'berbasis data agronomi teraudit.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('solaspace_create_plan_button'),
              onPressed: _openCreatePlanForm,
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.potatoGold,
                foregroundColor: const Color(0xFF0F3D22),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline, size: 19),
              label: const Text(
                'Perencanaan Manual',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('solaspace_ai_garden_planner_button'),
              onPressed: _openAiGardenPlanner,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                foregroundColor: Colors.white,
                side: BorderSide(
                  color: SpaceColors.potatoGold.withValues(alpha: 0.85),
                  width: 1.2,
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(
                Icons.auto_awesome,
                size: 19,
                color: SpaceColors.potatoGold,
              ),
              label: const Text(
                'AI Smart Garden Planner',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _StatPill(
            key: const Key('solaspace_stat_active'),
            label: 'Rencana Aktif',
            value: SpaceUiFormatters.formatInteger(_activeCount),
            accent: SpaceColors.forestGreen,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatPill(
            key: const Key('solaspace_stat_completed'),
            label: 'Selesai',
            value: SpaceUiFormatters.formatInteger(_completedCount),
            accent: SpaceColors.leafGreen,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatPill(
            key: const Key('solaspace_stat_archived'),
            label: 'Arsip',
            value: SpaceUiFormatters.formatInteger(_archivedCount),
            accent: SpaceColors.eggplantPurple,
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTabSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _HistoryTabButton(
              key: const Key('solaspace_tab_active'),
              label: 'Aktif ($_activeCount)',
              selected: _selectedTabIndex == 0,
              onTap: () => setState(() => _selectedTabIndex = 0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _HistoryTabButton(
              key: const Key('solaspace_tab_archived'),
              label: 'Selesai & Arsip (${_archivedRecords.length})',
              selected: _selectedTabIndex == 1,
              onTap: () => setState(() => _selectedTabIndex = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: SpaceColors.forestGreen),
      ),
    );
  }

  Widget _buildEmptyStateCard(bool isActiveTab) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.folder_open_outlined,
            color: Colors.black38,
            size: 34,
          ),
          const SizedBox(height: 10),
          Text(
            isActiveTab
                ? 'Belum ada rencana aktif tersimpan.'
                : 'Belum ada rencana selesai atau arsip.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isActiveTab
                ? 'Tekan "Buat Rencana Baru" untuk menghitung kapasitas lahan '
                    'dan menyimpan rencana budidaya pertama Anda.'
                : 'Rencana yang ditandai selesai atau diarsipkan akan muncul '
                    'di sini tanpa memengaruhi validasi aset bersama aktif.',
            textAlign: TextAlign.center,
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

  Widget _buildRecordCard(SpacePlanRecord record) {
    final title = record.title.trim().isEmpty
        ? record.cropId.displayName
        : record.title.trim();
    final lengthM = SpaceUiFormatters.formatDecimal(
      record.dimensions.lengthCm / 100.0,
    );
    final widthM = SpaceUiFormatters.formatDecimal(
      record.dimensions.widthCm / 100.0,
    );
    final areaText = SpaceUiFormatters.formatAreaSqm(record.dimensions.areaSqm);
    final capacityText = record.result?.estimatedPlantCapacity != null
        ? '${SpaceUiFormatters.formatInteger(record.result!.estimatedPlantCapacity)} tanaman'
        : 'Belum dihitung';
    final econResult = record.economicsResult;

    final statusColor = switch (record.lifecycleStatus) {
      SpacePlanLifecycleStatus.active => SpaceColors.forestGreen,
      SpacePlanLifecycleStatus.completed => SpaceColors.leafGreen,
      SpacePlanLifecycleStatus.archived => SpaceColors.eggplantPurple,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('solaspace_record_card_${record.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openRecordDetail(record),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: SpaceColors.forestGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${record.cropId.displayName} • '
                            '${record.method.displayName}',
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        record.lifecycleStatus.displayName,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _MiniInfo(
                      icon: Icons.straighten_rounded,
                      text: '$lengthM × $widthM m ($areaText)',
                    ),
                    _MiniInfo(
                      icon: Icons.eco_outlined,
                      text: capacityText,
                    ),
                    _MiniInfo(
                      icon: Icons.calendar_today_outlined,
                      text: _formatDate(record.createdAt),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (econResult != null)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SpaceEconomicReliabilityBadge(
                        status: econResult.reliabilityStatus,
                        compact: true,
                      ),
                      SpaceCostCompletenessBadge(
                        completeness: econResult.costCompleteness,
                        compact: true,
                      ),
                    ],
                  )
                else
                  const Text(
                    'Analisis ekonomi belum diisi',
                    style: TextStyle(
                      color: Colors.black45,
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                const SizedBox(height: 8),
                const Divider(height: 12),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  alignment: WrapAlignment.end,
                  children: [
                    if (record.lifecycleStatus ==
                        SpacePlanLifecycleStatus.active)
                      TextButton.icon(
                        key: Key('solaspace_action_complete_${record.id}'),
                        onPressed: () => _updateStatus(
                          record,
                          SpacePlanLifecycleStatus.completed,
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 15),
                        label: const Text(
                          'Tandai Selesai',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    if (record.lifecycleStatus !=
                        SpacePlanLifecycleStatus.archived)
                      TextButton.icon(
                        key: Key('solaspace_action_archive_${record.id}'),
                        onPressed: () => _updateStatus(
                          record,
                          SpacePlanLifecycleStatus.archived,
                        ),
                        icon: const Icon(Icons.archive_outlined, size: 15),
                        label: const Text(
                          'Arsipkan',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    if (record.lifecycleStatus !=
                        SpacePlanLifecycleStatus.active)
                      TextButton.icon(
                        key: Key('solaspace_action_activate_${record.id}'),
                        onPressed: () => _updateStatus(
                          record,
                          SpacePlanLifecycleStatus.active,
                        ),
                        icon: const Icon(Icons.restore_rounded, size: 15),
                        label: const Text(
                          'Aktifkan Kembali',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    TextButton.icon(
                      key: Key('solaspace_action_delete_${record.id}'),
                      onPressed: () => _confirmAndDelete(record),
                      style: TextButton.styleFrom(
                        foregroundColor: SpaceColors.tomatoRed,
                      ),
                      icon: const Icon(Icons.delete_outline, size: 15),
                      label: const Text(
                        'Hapus',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _StatPill({
    super.key,
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HistoryTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? SpaceColors.forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : SpaceColors.forestGreen,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MiniInfo({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: SpaceColors.forestGreen),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
