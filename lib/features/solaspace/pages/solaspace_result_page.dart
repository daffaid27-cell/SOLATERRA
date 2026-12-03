// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solaly/services/solaly_context_builder.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_economics_tab.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';
import 'package:solaterra/features/solaspace/widgets/space_yield_section.dart';

/// Halaman hasil perhitungan kapasitas lahan, estimasi hasil panen (Yield Guard),
/// jejak asal parameter, sitasi sumber, dan tab Analisis Ekonomi deterministik.
class SolaspaceResultPage extends StatefulWidget {
  final SpacePlanRecord? record;
  final SpaceEconomicsService economicsService;
  final SpaceStorageService storageService;
  final int initialTabIndex;

  const SolaspaceResultPage({
    super.key,
    this.record,
    this.economicsService = const SpaceEconomicsService(),
    this.storageService = const SpaceStorageService(),
    this.initialTabIndex = 0,
  });

  @override
  State<SolaspaceResultPage> createState() => _SolaspaceResultPageState();
}

class _SolaspaceResultPageState extends State<SolaspaceResultPage> {
  late int _selectedSectionIndex;
  SpacePlanRecord? _currentRecord;

  @override
  void initState() {
    super.initState();
    _selectedSectionIndex = widget.initialTabIndex == 1 ? 1 : 0;
    _currentRecord = widget.record;
  }

  @override
  void didUpdateWidget(covariant SolaspaceResultPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record != widget.record) {
      _currentRecord = widget.record;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentRecord = _currentRecord;

    return Scaffold(
      backgroundColor: SpaceColors.botanicalCream,
      appBar: AppBar(
        backgroundColor: SpaceColors.botanicalCream,
        foregroundColor: SpaceColors.forestGreen,
        title: const Text(
          'Hasil SOLASPACE',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: currentRecord == null
          ? ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [_buildEmptyRecordCard()],
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: _buildSectionSwitcher(),
                ),
                Expanded(
                  child: _selectedSectionIndex == 0
                      ? _buildCapacityAndYieldTab(currentRecord)
                      : SpaceEconomicsTab(
                          record: currentRecord,
                          economicsService: widget.economicsService,
                          storageService: widget.storageService,
                          onRecordUpdated: (updated) {
                            setState(() {
                              _currentRecord = updated;
                            });
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildSectionSwitcher() {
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
            child: _SectionTabButton(
              key: const Key('space_result_tab_capacity'),
              label: 'Kapasitas & Panen',
              icon: Icons.grid_view_rounded,
              selected: _selectedSectionIndex == 0,
              onTap: () => setState(() => _selectedSectionIndex = 0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SectionTabButton(
              key: const Key('space_result_tab_economics'),
              label: 'Analisis Ekonomi',
              icon: Icons.analytics_outlined,
              selected: _selectedSectionIndex == 1,
              onTap: () => setState(() => _selectedSectionIndex = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapacityAndYieldTab(SpacePlanRecord currentRecord) {
    final result = currentRecord.result;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        _buildHeaderSummaryCard(currentRecord, result),
        const SizedBox(height: 16),
        if (result == null)
          _buildNoCalculationCard()
        else ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('space_result_ask_solaly_button'),
              onPressed: () {
                final planContext =
                    SolalyContextBuilder.buildManualPlanFocusContext(
                  currentRecord,
                );
                if (planContext == null) return;
                final label = currentRecord.title.trim().isEmpty
                    ? currentRecord.cropId.displayName
                    : currentRecord.title.trim();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SolalyPage(
                      initialPrompt:
                          'Tolong jelaskan dan evaluasi rencana kebun "$label" ini.',
                      focusedSpaceContext: planContext,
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
          const SizedBox(height: 16),
          _buildCapacityMetricsCard(currentRecord, result),
          const SizedBox(height: 16),
          _buildLayoutCard(currentRecord, result),
          const SizedBox(height: 16),
          SpaceYieldSection(result: result),
          if (result.warnings.isNotEmpty) ...[
            const SizedBox(height: 16),
            SpaceWarningBanner.agronomic(messages: result.warnings),
          ],
          if (result.assumptions.isNotEmpty ||
              result.agronomicNotes.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildAssumptionsAndNotesCard(result),
          ],
          if (result.parameterProvenances.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildProvenanceCard(result),
          ],
          const SizedBox(height: 16),
          _buildSourcesCard(result),
        ],
      ],
    );
  }

  Widget _buildHeaderSummaryCard(
    SpacePlanRecord currentRecord,
    SpacePlanResult? result,
  ) {
    final studyCtx = result?.studyContextSnapshot;
    final contextParts = <String>[
      if (studyCtx?.variety != null) 'Varietas: ${studyCtx!.variety}',
      if (studyCtx?.location != null) 'Lokasi studi: ${studyCtx!.location}',
      if (studyCtx?.altitudeMasl != null) '${studyCtx!.altitudeMasl} mdpl',
      if (studyCtx?.environment != null &&
          studyCtx!.environment != SpaceGrowingEnvironment.unspecified)
        studyCtx.environment!.displayName,
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  currentRecord.title.isEmpty
                      ? currentRecord.cropId.displayName
                      : currentRecord.title,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: SpaceColors.botanicalCream,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  currentRecord.lifecycleStatus.displayName,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${currentRecord.cropId.displayName} • '
            '${currentRecord.method.displayName}',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (contextParts.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              contextParts.join(' • '),
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
          if (currentRecord.siteCondition != null &&
              currentRecord.siteCondition!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              key: const Key('space_result_site_condition_chips'),
              spacing: 6,
              runSpacing: 6,
              children: [
                if (currentRecord.siteCondition!.locationType != null)
                  _buildSitePill(
                    'Lokasi: ${currentRecord.siteCondition!.locationType!.displayName}',
                  ),
                if (currentRecord.siteCondition!.lightCondition != null)
                  _buildSitePill(
                    'Cahaya: ${currentRecord.siteCondition!.lightCondition!.displayName}',
                  ),
                if (currentRecord.siteCondition!.powerAvailability != null)
                  _buildSitePill(
                    'Listrik: ${currentRecord.siteCondition!.powerAvailability!.displayName}',
                  ),
                if (currentRecord.siteCondition!.waterAvailability != null)
                  _buildSitePill(
                    'Air: ${currentRecord.siteCondition!.waterAvailability!.displayName}',
                  ),
              ],
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SpaceValidationStatusBadge.capacity(
                  status: result.capacityStatus,
                ),
                SpaceValidationStatusBadge.yieldEstimate(
                  status: result.yieldStatus,
                ),
              ],
            ),
          ],
          if (currentRecord.note.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Catatan: ${currentRecord.note.trim()}',
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSitePill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: SpaceColors.forestGreen,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildCapacityMetricsCard(
    SpacePlanRecord currentRecord,
    SpacePlanResult result,
  ) {
    final metrics = <_MetricEntry>[
      _MetricEntry(
        label: 'Luas Lahan Total',
        value: SpaceUiFormatters.formatAreaSqm(result.totalAreaSqm),
        icon: Icons.crop_free_rounded,
      ),
      _MetricEntry(
        label: 'Luas Efektif',
        value: SpaceUiFormatters.formatAreaSqm(result.effectiveAreaSqm),
        icon: Icons.straighten_rounded,
      ),
      _MetricEntry(
        label: 'Kapasitas Tanaman',
        value:
            '${SpaceUiFormatters.formatInteger(result.estimatedPlantCapacity)} tanaman',
        icon: Icons.eco_outlined,
        highlight: true,
      ),
      if (result.containerCount != null)
        _MetricEntry(
          label: 'Jumlah Polibag / Wadah',
          value:
              '${SpaceUiFormatters.formatInteger(result.containerCount)} wadah',
          icon: Icons.shopping_bag_outlined,
        ),
      if (result.bedCount != null)
        _MetricEntry(
          label: 'Jumlah Bedengan',
          value: '${SpaceUiFormatters.formatInteger(result.bedCount)} bedengan',
          icon: Icons.view_stream_outlined,
        ),
      if (result.plantsPerBed != null)
        _MetricEntry(
          label: 'Tanaman / Bedengan',
          value:
              '${SpaceUiFormatters.formatInteger(result.plantsPerBed)} tanaman',
          icon: Icons.format_list_numbered_rounded,
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Kapasitas Lahan',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: metrics.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.05,
            ),
            itemBuilder: (context, index) {
              final item = metrics[index];
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: item.highlight
                      ? SpaceColors.infoBackground
                      : SpaceColors.botanicalCream,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: item.highlight
                        ? SpaceColors.forestGreen
                        : SpaceColors.forestGreen.withValues(alpha: 0.16),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Icon(
                          item.icon,
                          size: 14,
                          color: SpaceColors.forestGreen,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (result.bedOrientation != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: SpaceColors.botanicalCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Orientasi Bedengan: ${result.bedOrientation!.displayName}'
                '${result.includeOuterFurrows == true ? ' (dengan parit tepi luar)' : ''}',
                style: const TextStyle(
                  color: SpaceColors.forestGreen,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLayoutCard(
    SpacePlanRecord currentRecord,
    SpacePlanResult result,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tata Letak Lahan',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          SpaceLayoutCanvas(
            method: currentRecord.method,
            dimensions: currentRecord.dimensions,
            result: result,
          ),
        ],
      ),
    );
  }

  Widget _buildAssumptionsAndNotesCard(SpacePlanResult result) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Asumsi & Catatan Agronomi',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          if (result.assumptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Asumsi Perhitungan',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            ...result.assumptions.map((item) => _buildBulletLine(item)),
          ],
          if (result.agronomicNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Catatan Agronomi',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            ...result.agronomicNotes.map((item) => _buildBulletLine(item)),
          ],
        ],
      ),
    );
  }

  Widget _buildProvenanceCard(SpacePlanResult result) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Asal Parameter (Katalog vs Input Manual)',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            result.hasManualParameters
                ? 'Sebagian atau seluruh parameter dilengkapi/diubah secara manual.'
                : 'Seluruh parameter geometris berasal langsung dari studi katalog.',
            style: const TextStyle(color: Colors.black54, fontSize: 11.5),
          ),
          const SizedBox(height: 12),
          ...result.parameterProvenances.map((prov) {
            final isManual = prov.origin == SpaceParameterOrigin.manualInput ||
                prov.origin == SpaceParameterOrigin.manualOverride;
            final originColor = isManual
                ? SpaceColors.eggplantPurple
                : SpaceColors.forestGreen;

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SpaceColors.botanicalCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          prov.label ?? prov.parameterKey,
                          style: const TextStyle(
                            color: SpaceColors.forestGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (prov.valueSummary != null)
                        Text(
                          prov.valueSummary!,
                          style: const TextStyle(
                            color: SpaceColors.forestGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: originColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          prov.origin.displayName,
                          style: TextStyle(
                            color: originColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SpaceValidationStatusBadge(
                        status: prov.validationStatus,
                        compact: true,
                      ),
                    ],
                  ),
                  if (prov.note != null && prov.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      prov.note!,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSourcesCard(SpacePlanResult result) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sumber Studi & Sitasi',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          if (result.sourceSnapshots.isEmpty)
            const Text(
              'Tidak ada rujukan studi katalog (rencana menggunakan mode input '
              'manual pengguna).',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 12,
                height: 1.4,
              ),
            )
          else
            ...result.sourceSnapshots.map((src) {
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
                      '${src.authors} (${src.year})',
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      src.title,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${src.publication} • ${src.pageOrTable}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                      ),
                    ),
                    if (src.sourceType != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Jenis sumber: ${src.sourceType!.displayName}',
                        style: const TextStyle(
                          color: SpaceColors.forestGreen,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (src.doi != null && src.doi!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'DOI: ${src.doi}',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildBulletLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 6, top: 1),
            child: Text(
              '•',
              style: TextStyle(
                color: SpaceColors.forestGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyRecordCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Belum Ada Hasil Perhitungan',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Buat rencana budidaya terlebih dahulu untuk melihat kapasitas '
            'tanaman, denah lahan, dan estimasi hasil panen tervalidasi.',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoCalculationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Text(
        'Rencana ini belum memiliki hasil perhitungan kapasitas.',
        style: TextStyle(color: Colors.black54, fontSize: 12),
      ),
    );
  }
}

class _SectionTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SectionTabButton({
    super.key,
    required this.label,
    required this.icon,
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : SpaceColors.forestGreen,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : SpaceColors.forestGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricEntry {
  final String label;
  final String value;
  final IconData icon;
  final bool highlight;

  const _MetricEntry({
    required this.label,
    required this.value,
    required this.icon,
    this.highlight = false,
  });
}
