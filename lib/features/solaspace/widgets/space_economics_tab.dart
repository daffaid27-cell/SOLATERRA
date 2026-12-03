// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

/// Tab Analisis Ekonomi untuk [SpacePlanRecord] yang sudah memiliki hasil
/// kalkulasi kapasitas ([SpacePlanResult]).
///
/// Seluruh perhitungan biaya, penyusutan, hasil layak jual, pendapatan,
/// keuntungan bersih / surplus sementara, margin, R/C ratio, BEP, dan validasi
/// aset bersama aktif dijalankan secara deterministik oleh
/// [SpaceEconomicsService] dan disimpan lewat [SpaceStorageService.upsertRecord]
/// tanpa pernah menghitung ulang atau memutasi [SpacePlanResult].
class SpaceEconomicsTab extends StatefulWidget {
  final SpacePlanRecord record;
  final ValueChanged<SpacePlanRecord> onRecordUpdated;
  final SpaceEconomicsService economicsService;
  final SpaceStorageService storageService;

  const SpaceEconomicsTab({
    super.key,
    required this.record,
    required this.onRecordUpdated,
    this.economicsService = const SpaceEconomicsService(),
    this.storageService = const SpaceStorageService(),
  });

  @override
  State<SpaceEconomicsTab> createState() => _SpaceEconomicsTabState();
}

class _SpaceEconomicsTabState extends State<SpaceEconomicsTab> {
  final TextEditingController _marketablePercentController =
      TextEditingController();
  final TextEditingController _postHarvestLossController =
      TextEditingController();
  final TextEditingController _manualYieldValueController =
      TextEditingController();
  final TextEditingController _priceValueController = TextEditingController();
  final TextEditingController _priceLocationController =
      TextEditingController();
  final TextEditingController _priceSourceController = TextEditingController();

  bool _manualYieldIsPerPlant = true;
  SpacePriceUnit _priceUnit = SpacePriceUnit.perKilogram;
  SpacePriceOrigin _priceOrigin = SpacePriceOrigin.userInput;

  SpaceEconomicsResult? _previewResult;
  SpaceSharedAssetValidationResult _sharedAssetValidation =
      const SpaceSharedAssetValidationResult();
  List<String> _validationErrors = const [];
  bool _isSaving = false;
  int _itemCounter = 0;

  @override
  void initState() {
    super.initState();
    _syncControllersFromRecord(widget.record);
    _computeInitialPreviewAndValidate();
  }

  @override
  void didUpdateWidget(covariant SpaceEconomicsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record != widget.record) {
      _syncControllersFromRecord(widget.record);
      _computeInitialPreviewAndValidate();
    }
  }

  @override
  void dispose() {
    _marketablePercentController.dispose();
    _postHarvestLossController.dispose();
    _manualYieldValueController.dispose();
    _priceValueController.dispose();
    _priceLocationController.dispose();
    _priceSourceController.dispose();
    super.dispose();
  }

  SpaceEconomicsInput get _currentInput =>
      widget.record.economicsInput ?? const SpaceEconomicsInput();

  SpaceEconomicsResult? get _activeResult =>
      widget.record.economicsResult ?? _previewResult;

  void _syncControllersFromRecord(SpacePlanRecord record) {
    final input = record.economicsInput ?? const SpaceEconomicsInput();
    final market = input.marketableConfig;
    final price = input.sellingPrice;

    _marketablePercentController.text =
        market.marketablePercent != null ? _rawNum(market.marketablePercent!) : '';
    _postHarvestLossController.text = market.postHarvestLossPercent != null
        ? _rawNum(market.postHarvestLossPercent!)
        : '';

    if (market.manualTotalYieldKg != null) {
      _manualYieldIsPerPlant = false;
      _manualYieldValueController.text = _rawNum(market.manualTotalYieldKg!);
    } else if (market.manualYieldPerPlantGram != null) {
      _manualYieldIsPerPlant = true;
      _manualYieldValueController.text =
          _rawNum(market.manualYieldPerPlantGram!);
    } else {
      _manualYieldValueController.text = '';
    }

    _priceValueController.text =
        price?.pricePerUnitIdr != null ? _rawNum(price!.pricePerUnitIdr!) : '';
    _priceUnit = price?.unit ?? SpacePriceUnit.perKilogram;
    _priceOrigin = price?.origin ?? SpacePriceOrigin.userInput;
    _priceLocationController.text = price?.location ?? '';
    _priceSourceController.text = price?.sourceName ?? '';
  }

  String _rawNum(double value) {
    if ((value - value.roundToDouble()).abs() < 1e-9) {
      return value.round().toString();
    }
    return value.toString();
  }

  void _computeInitialPreviewAndValidate() {
    final planResult = widget.record.result;
    if (planResult == null) {
      _previewResult = null;
    } else if (widget.record.economicsResult != null) {
      _previewResult = widget.record.economicsResult;
    } else {
      try {
        _previewResult = widget.economicsService.calculateEconomics(
          method: widget.record.method,
          planResult: planResult,
          input: _currentInput,
        );
      } on SpaceValidationException catch (e) {
        _previewResult = null;
        _validationErrors = e.errors;
      }
    }
    _refreshActiveSharedAssetValidation(widget.record);
  }

  Future<void> _refreshActiveSharedAssetValidation(
    SpacePlanRecord currentRecord,
  ) async {
    final storedActive = await widget.storageService.loadActiveRecords();
    final merged = <SpacePlanRecord>[];
    var replaced = false;

    for (final item in storedActive) {
      if (item.id == currentRecord.id) {
        merged.add(currentRecord);
        replaced = true;
      } else {
        merged.add(item);
      }
    }
    if (!replaced && currentRecord.isActivePlan) {
      merged.insert(0, currentRecord);
    }

    final validation =
        widget.economicsService.validateActiveSharedAssetAllocations(merged);
    if (!mounted) return;
    setState(() {
      _sharedAssetValidation = validation;
    });
  }

  Future<bool> _applyAndPersistInput(SpaceEconomicsInput nextInput) async {
    if (widget.record.result == null) return false;
    setState(() {
      _isSaving = true;
      _validationErrors = const [];
    });

    try {
      // Hitung ulang melalui SpaceEconomicsService tanpa menyentuh SpacePlanResult.
      final updatedRecord = widget.economicsService.attachEconomicsToRecord(
        widget.record,
        nextInput,
      );
      await widget.storageService.upsertRecord(updatedRecord);
      await _refreshActiveSharedAssetValidation(updatedRecord);

      if (!mounted) return true;
      setState(() {
        _isSaving = false;
        _previewResult = updatedRecord.economicsResult;
        _validationErrors = const [];
      });
      widget.onRecordUpdated(updatedRecord);
      return true;
    } on SpaceValidationException catch (e) {
      if (!mounted) return false;
      setState(() {
        _isSaving = false;
        _validationErrors = e.errors;
      });
      return false;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _isSaving = false;
        _validationErrors = ['Gagal menyimpan analisis ekonomi: $e'];
      });
      return false;
    }
  }

  double? _parseOptionalDouble(
    TextEditingController controller,
    String label,
    List<String> errors,
  ) {
    final raw = controller.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return null;
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite) {
      errors.add('$label harus berupa angka yang valid.');
      return null;
    }
    return parsed;
  }

  Future<void> _saveYieldAndPriceConfig() async {
    final errors = <String>[];
    final marketablePercent = _parseOptionalDouble(
      _marketablePercentController,
      'Persentase hasil layak jual (%)',
      errors,
    );
    final postHarvestLossPercent = _parseOptionalDouble(
      _postHarvestLossController,
      'Persentase susut pascapanen (%)',
      errors,
    );
    final manualYieldVal = _parseOptionalDouble(
      _manualYieldValueController,
      'Simulasi hasil panen manual',
      errors,
    );
    final priceVal = _parseOptionalDouble(
      _priceValueController,
      'Harga jual',
      errors,
    );

    if (errors.isNotEmpty) {
      setState(() {
        _validationErrors = errors;
      });
      return;
    }

    final location = _priceLocationController.text.trim();
    final sourceName = _priceSourceController.text.trim();

    final marketableConfig = SpaceMarketableYieldConfig(
      marketablePercent: marketablePercent,
      postHarvestLossPercent: postHarvestLossPercent,
      manualYieldPerPlantGram:
          manualYieldVal != null && _manualYieldIsPerPlant ? manualYieldVal : null,
      manualTotalYieldKg:
          manualYieldVal != null && !_manualYieldIsPerPlant ? manualYieldVal : null,
    );

    final SpaceSellingPriceSpec? sellingPrice;
    if (priceVal == null && location.isEmpty && sourceName.isEmpty) {
      sellingPrice = null;
    } else {
      sellingPrice = SpaceSellingPriceSpec(
        pricePerUnitIdr: priceVal,
        unit: _priceUnit,
        origin: _priceOrigin,
        location: location.isEmpty ? null : location,
        sourceName: sourceName.isEmpty ? null : sourceName,
      );
    }

    final nextInput = _currentInput.copyWith(
      marketableConfig: marketableConfig,
      sellingPrice: sellingPrice,
      clearSellingPrice: sellingPrice == null,
    );

    await _applyAndPersistInput(nextInput);
  }

  String _nextItemId(String prefix) {
    _itemCounter++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_itemCounter';
  }

  Future<void> _openOperationalCostDialog({
    SpaceOperationalCostItem? existing,
  }) async {
    final savedItem = await showDialog<SpaceOperationalCostItem>(
      context: context,
      builder: (_) => _OperationalCostDialog(
        existing: existing,
        generatedId: existing?.id ?? _nextItemId('op'),
      ),
    );
    if (savedItem == null) return;

    final nextInput = widget.economicsService.upsertOperationalCost(
      _currentInput,
      savedItem,
    );
    await _applyAndPersistInput(nextInput);
  }

  Future<void> _deleteOperationalCost(String itemId) async {
    final nextInput = widget.economicsService.removeOperationalCost(
      _currentInput,
      itemId,
    );
    await _applyAndPersistInput(nextInput);
  }

  Future<void> _openInvestmentCostDialog({
    SpaceInvestmentCostItem? existing,
  }) async {
    final savedItem = await showDialog<SpaceInvestmentCostItem>(
      context: context,
      builder: (_) => _InvestmentCostDialog(
        existing: existing,
        generatedId: existing?.id ?? _nextItemId('inv'),
      ),
    );
    if (savedItem == null) return;

    final nextInput = widget.economicsService.upsertInvestmentCost(
      _currentInput,
      savedItem,
    );
    await _applyAndPersistInput(nextInput);
  }

  Future<void> _deleteInvestmentCost(String itemId) async {
    final nextInput = widget.economicsService.removeInvestmentCost(
      _currentInput,
      itemId,
    );
    await _applyAndPersistInput(nextInput);
  }

  SpaceCostLineBreakdown? _findOpBreakdown(
    SpaceEconomicsResult? result,
    String itemId,
  ) {
    if (result == null) return null;
    for (final line in result.operationalBreakdowns) {
      if (line.itemId == itemId) return line;
    }
    return null;
  }

  SpaceCostLineBreakdown? _findInvBreakdown(
    SpaceEconomicsResult? result,
    String itemId,
  ) {
    if (result == null) return null;
    for (final line in result.investmentSummary.items) {
      if (line.itemId == itemId) return line;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final planResult = widget.record.result;
    if (planResult == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
        children: [
          _buildCard(
            title: 'Analisis Ekonomi Belum Tersedia',
            subtitle:
                'Rencana ini belum memiliki hasil kalkulasi kapasitas tanaman.',
            child: const Text(
              'Hitung kapasitas lahan terlebih dahulu sebelum menambahkan biaya '
              'produksi, aset investasi, dan harga jual.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
        ],
      );
    }

    final result = _activeResult;
    final input = _currentInput;
    final canUseManualYieldSimulation =
        planResult.yieldBasis != SpaceYieldBasis.perPlantGram ||
            input.marketableConfig.hasManualYieldInput;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        if (_validationErrors.isNotEmpty) ...[
          SpaceWarningBanner.sharedAssetConflict(
            key: const Key('space_econ_error_banner'),
            title: 'Periksa Input Analisis Ekonomi',
            messages: _validationErrors,
          ),
          const SizedBox(height: 14),
        ],
        if (_sharedAssetValidation.errors.isNotEmpty ||
            _sharedAssetValidation.warnings.isNotEmpty) ...[
          SpaceSharedAssetNoticeBanner(
            key: const Key('space_econ_shared_asset_banner'),
            validation: _sharedAssetValidation,
          ),
          const SizedBox(height: 14),
        ],
        if (result != null) ...[
          _buildReliabilityAndSummaryCard(result),
          const SizedBox(height: 16),
          _buildScenariosCard(result),
          const SizedBox(height: 16),
          _buildCostChecklistCard(result),
          const SizedBox(height: 16),
        ],
        _buildOperationalCostsCard(input, result),
        const SizedBox(height: 16),
        _buildInvestmentCostsCard(input, result),
        const SizedBox(height: 16),
        _buildYieldAndPriceFormCard(
          planResult: planResult,
          canUseManualYieldSimulation: canUseManualYieldSimulation,
          result: result,
        ),
        if (result != null &&
            (result.warnings.isNotEmpty || result.assumptions.isNotEmpty)) ...[
          const SizedBox(height: 16),
          _buildDomainNoticesCard(result),
        ],
      ],
    );
  }

  Widget _buildReliabilityAndSummaryCard(SpaceEconomicsResult result) {
    final inv = result.investmentSummary;
    return _buildCard(
      title: 'Status Keandalan & Ringkasan Biaya',
      subtitle:
          'Dimensi keandalan data dan kelengkapan biaya dipisahkan secara tegas '
          'dari angka untung/rugi.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SpaceEconomicReliabilityBadge(status: result.reliabilityStatus),
              SpaceCostCompletenessBadge(completeness: result.costCompleteness),
            ],
          ),
          if (result.yieldOrigin == SpaceYieldInputOrigin.manualUserSimulation) ...[
            const SizedBox(height: 10),
            SpaceWarningBanner.yieldAssumptions(
              title: 'SIMULASI MANUAL PENGGUNA',
              messages: const [
                'Analisis ekonomi menggunakan input simulasi hasil panen manual '
                    'pengguna. Hasil Yield Guard pada tab Kapasitas & Panen tidak diubah.',
              ],
            ),
          ],
          const SizedBox(height: 14),
          _buildKeyValueRow(
            'Biaya Operasional Tetap / Siklus',
            SpaceUiFormatters.formatRupiah(
              result.baseOperationalCostPerCycleIdr,
            ),
          ),
          if (result.variableCostPerSellableKgIdr > 0)
            _buildKeyValueRow(
              'Biaya Operasional Variabel / kg Layak Jual',
              '${SpaceUiFormatters.formatRupiah(result.variableCostPerSellableKgIdr)}/kg',
            ),
          _buildKeyValueRow(
            'Alokasi Penyusutan Investasi / Siklus',
            SpaceUiFormatters.formatRupiah(inv.totalAllocationPerCycleIdr),
          ),
          _buildKeyValueRow(
            'Total Modal Beli Aset Penuh (Bukan Beban 1 Siklus)',
            SpaceUiFormatters.formatRupiah(inv.totalFullPurchaseCostIdr),
            subtle: true,
          ),
          _buildKeyValueRow(
            'Modal Aset Teralokasi ke Rencana Ini',
            SpaceUiFormatters.formatRupiah(inv.totalAllocatedInitialCapitalIdr),
            subtle: true,
          ),
          _buildKeyValueRow(
            'Layak Jual / Susut Pascapanen Efektif',
            '${SpaceUiFormatters.formatPercent(result.effectiveMarketablePercent)}'
                '${result.isMarketablePercentAssumed ? ' (asumsi)' : ''} • '
                'Susut ${SpaceUiFormatters.formatPercent(result.effectivePostHarvestLossPercent)}'
                '${result.isPostHarvestLossAssumed ? ' (asumsi)' : ''}',
            subtle: true,
          ),
        ],
      ),
    );
  }

  Widget _buildScenariosCard(SpaceEconomicsResult result) {
    return _buildCard(
      title: 'Ringkasan Skenario Hasil Ekonomi',
      subtitle:
          'Seluruh angka pendapatan, keuntungan, margin, R/C, dan BEP berasal '
          'langsung dari SpaceEconomicsService.',
      child: result.scenarios.isEmpty
          ? const Text(
              'Belum ada skenario pendapatan/keuntungan yang dapat dihitung '
              'karena data estimasi hasil panen per tanaman tidak tersedia. '
              'Anda dapat mengisi simulasi hasil panen manual di bawah bila '
              'ingin menyimulasikan usaha tani.',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 12,
                height: 1.45,
              ),
            )
          : Column(
              children: result.scenarios.map((scenario) {
                final profitLabel = scenario.isProvisionalBecausePartialCost
                    ? 'Surplus / Defisit Sementara'
                    : 'Keuntungan Bersih';
                final bepPriceText = scenario.breakEvenPricePerKgIdr != null
                    ? '${SpaceUiFormatters.formatRupiah(scenario.breakEvenPricePerKgIdr)}/kg'
                    : SpaceUiFormatters.defaultPlaceholder;

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SpaceColors.botanicalCream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: SpaceColors.forestGreen.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scenario.label,
                        style: const TextStyle(
                          color: SpaceColors.forestGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SpaceProfitOutcomeBadge(
                        status: scenario.outcomeStatus,
                        displayLabel: scenario.displayOutcomeLabel,
                      ),
                      const SizedBox(height: 10),
                      _buildKeyValueRow(
                        'Hasil Layak Jual Bersih',
                        SpaceUiFormatters.formatKilograms(
                          scenario.netSellableKg,
                        ),
                      ),
                      _buildKeyValueRow(
                        'Estimasi Pendapatan Kotor',
                        SpaceUiFormatters.formatRupiah(scenario.grossRevenueIdr),
                      ),
                      _buildKeyValueRow(
                        'Biaya Operasional',
                        SpaceUiFormatters.formatRupiah(
                          scenario.totalOperationalCostIdr,
                        ),
                      ),
                      _buildKeyValueRow(
                        'Biaya Investasi Teralokasi / Siklus',
                        SpaceUiFormatters.formatRupiah(
                          scenario.investmentAllocationPerCycleIdr,
                        ),
                      ),
                      _buildKeyValueRow(
                        'Total Biaya Produksi / Siklus',
                        SpaceUiFormatters.formatRupiah(scenario.totalCostIdr),
                      ),
                      const Divider(height: 14),
                      _buildKeyValueRow(
                        profitLabel,
                        SpaceUiFormatters.formatRupiah(scenario.netProfitIdr),
                        emphasize: true,
                      ),
                      _buildKeyValueRow(
                        'Margin Keuntungan',
                        SpaceUiFormatters.formatPercent(
                          scenario.profitMarginPercent,
                        ),
                      ),
                      _buildKeyValueRow(
                        'R/C Ratio',
                        SpaceUiFormatters.formatDecimal(
                          scenario.revenueCostRatio,
                          decimals: 2,
                        ),
                      ),
                      _buildKeyValueRow(
                        'BEP Volume',
                        SpaceUiFormatters.formatKilograms(
                          scenario.breakEvenSellableKg,
                        ),
                      ),
                      _buildKeyValueRow(
                        'BEP Harga',
                        bepPriceText,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildCostChecklistCard(SpaceEconomicsResult result) {
    return _buildCard(
      title: 'Checklist Kelengkapan Biaya (${widget.record.method.displayName})',
      subtitle:
          'Membedakan pos biaya terisi, eksplisit Rp0, biaya inti belum diisi, '
          'dan kategori yang tidak relevan untuk metode ini.',
      child: Column(
        children: result.costRequirementChecks.map((check) {
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: SpaceColors.botanicalCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    check.label,
                    style: const TextStyle(
                      color: SpaceColors.forestGreen,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SpaceCostCategoryStatusBadge(
                  status: check.status,
                  compact: true,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildOperationalCostsCard(
    SpaceEconomicsInput input,
    SpaceEconomicsResult? result,
  ) {
    return _buildCard(
      title: 'Biaya Operasional',
      subtitle:
          'Biaya habis pakai per siklus. Kuantitas diisi per 1 satuan basis '
          '(bukan total seluruh lahan, kecuali basis Total per Siklus).',
      trailing: ElevatedButton.icon(
        key: const Key('space_econ_add_op_button'),
        onPressed: _isSaving ? null : () => _openOperationalCostDialog(),
        style: ElevatedButton.styleFrom(
          backgroundColor: SpaceColors.forestGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.add, size: 16),
        label: const Text(
          'Tambah Biaya',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
        ),
      ),
      child: input.operationalCosts.isEmpty
          ? const Text(
              'Belum ada biaya operasional yang dicatat. Tambahkan biaya sesuai '
              'kondisi aktual usaha tani Anda.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            )
          : Column(
              children: input.operationalCosts.map((item) {
                final breakdown = _findOpBreakdown(result, item.id);
                final costText = breakdown == null
                    ? SpaceUiFormatters.formatRupiah(item.unitCostIdr)
                    : (breakdown.isPerKgRate
                        ? '${SpaceUiFormatters.formatRupiah(breakdown.computedCostIdr)}/kg'
                        : '${SpaceUiFormatters.formatRupiah(breakdown.computedCostIdr)}/siklus');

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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                color: SpaceColors.forestGreen,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          Text(
                            costText,
                            style: const TextStyle(
                              color: SpaceColors.forestGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.category.displayName} • ${item.basisUnit.displayName} • '
                        '${SpaceUiFormatters.formatRupiah(item.unitCostIdr)} × '
                        '${SpaceUiFormatters.formatDecimal(item.quantityPerBasis)}',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                      if (item.isExplicitZero) ...[
                        const SizedBox(height: 6),
                        const SpaceCostCategoryStatusBadge(
                          status: SpaceCostCategoryStatus.explicitZero,
                          compact: true,
                        ),
                      ],
                      if (breakdown != null &&
                          breakdown.formulaNote.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          breakdown.formulaNote,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            key: Key('space_econ_edit_op_${item.id}'),
                            onPressed: _isSaving
                                ? null
                                : () => _openOperationalCostDialog(
                                      existing: item,
                                    ),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                          TextButton.icon(
                            key: Key('space_econ_delete_op_${item.id}'),
                            onPressed: _isSaving
                                ? null
                                : () => _deleteOperationalCost(item.id),
                            style: TextButton.styleFrom(
                              foregroundColor: SpaceColors.tomatoRed,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 15),
                            label: const Text('Hapus',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildInvestmentCostsCard(
    SpaceEconomicsInput input,
    SpaceEconomicsResult? result,
  ) {
    return _buildCard(
      title: 'Biaya Investasi & Penyusutan Aset',
      subtitle:
          'Harga beli aset penuh disusutkan sesuai umur manfaat dan persentase '
          'alokasi sehingga hanya beban penyusutan per siklus yang masuk biaya '
          'siklus ini.',
      trailing: ElevatedButton.icon(
        key: const Key('space_econ_add_inv_button'),
        onPressed: _isSaving ? null : () => _openInvestmentCostDialog(),
        style: ElevatedButton.styleFrom(
          backgroundColor: SpaceColors.forestGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.add, size: 16),
        label: const Text(
          'Tambah Investasi',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
        ),
      ),
      child: input.investmentCosts.isEmpty
          ? const Text(
              'Belum ada aset investasi yang dicatat (mis. pot pakai ulang, '
              'instalasi irigasi, atau greenhouse milik sendiri).',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            )
          : Column(
              children: input.investmentCosts.map((item) {
                final breakdown = _findInvBreakdown(result, item.id);
                final depCycleText = breakdown != null
                    ? '${SpaceUiFormatters.formatRupiah(breakdown.computedCostIdr)}/siklus'
                    : SpaceUiFormatters.defaultPlaceholder;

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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                color: SpaceColors.forestGreen,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          Text(
                            depCycleText,
                            style: const TextStyle(
                              color: SpaceColors.forestGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.category.displayName} • Harga beli penuh: '
                        '${SpaceUiFormatters.formatRupiah(item.purchaseCostIdr)} • '
                        'Alokasi: ${SpaceUiFormatters.formatPercent(breakdown?.effectiveAllocationPercent ?? item.assetAllocationPercent ?? 100)}'
                        '${breakdown?.isAllocationAssumedFull == true ? ' (asumsi 100%)' : ''}',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                      if (item.sharedAssetGroupId != null &&
                          item.sharedAssetGroupId!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Grup Aset Bersama: ${item.sharedAssetGroupId}',
                          style: const TextStyle(
                            color: SpaceColors.eggplantPurple,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (item.isExplicitZero) ...[
                        const SizedBox(height: 6),
                        const SpaceCostCategoryStatusBadge(
                          status: SpaceCostCategoryStatus.explicitZero,
                          compact: true,
                        ),
                      ],
                      if (breakdown != null &&
                          breakdown.formulaNote.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          breakdown.formulaNote,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            key: Key('space_econ_edit_inv_${item.id}'),
                            onPressed: _isSaving
                                ? null
                                : () => _openInvestmentCostDialog(
                                      existing: item,
                                    ),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                          TextButton.icon(
                            key: Key('space_econ_delete_inv_${item.id}'),
                            onPressed: _isSaving
                                ? null
                                : () => _deleteInvestmentCost(item.id),
                            style: TextButton.styleFrom(
                              foregroundColor: SpaceColors.tomatoRed,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 15),
                            label: const Text('Hapus',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildYieldAndPriceFormCard({
    required SpacePlanResult planResult,
    required bool canUseManualYieldSimulation,
    required SpaceEconomicsResult? result,
  }) {
    return _buildCard(
      title: 'Hasil Layak Jual, Susut & Harga Jual',
      subtitle:
          'Kosongkan persentase layak jual/susut jika belum diketahui (sistem '
          'akan menandainya sebagai asumsi 100%/0% dan membatasi keandalan).',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_econ_marketable_field'),
                  controller: _marketablePercentController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Hasil Layak Jual (%)',
                    hint: 'Kosong = asumsi 100%',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_econ_postharvest_field'),
                  controller: _postHarvestLossController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Susut Pascapanen (%)',
                    hint: 'Kosong = asumsi 0%',
                  ),
                ),
              ),
            ],
          ),
          if (canUseManualYieldSimulation) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SpaceColors.eggplantPurple.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SpaceColors.eggplantPurple.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SIMULASI MANUAL PENGGUNA (Opsional)',
                    style: TextStyle(
                      color: SpaceColors.eggplantPurple,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Data hasil panen per tanaman dari katalog tidak tersedia '
                    'untuk rencana ini. Isi simulasi panen manual di bawah hanya '
                    'untuk perhitungan ekonomi; tab Kapasitas & Panen tidak berubah.',
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        key: const Key('space_econ_manual_yield_mode_per_plant'),
                        label: const Text('Per Tanaman (g)',
                            style: TextStyle(fontSize: 11)),
                        selected: _manualYieldIsPerPlant,
                        onSelected: (_) {
                          setState(() => _manualYieldIsPerPlant = true);
                        },
                      ),
                      ChoiceChip(
                        key: const Key('space_econ_manual_yield_mode_total'),
                        label: const Text('Total Lahan (kg)',
                            style: TextStyle(fontSize: 11)),
                        selected: !_manualYieldIsPerPlant,
                        onSelected: (_) {
                          setState(() => _manualYieldIsPerPlant = false);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('space_econ_manual_yield_value_field'),
                    controller: _manualYieldValueController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _inputDecoration(
                      label: _manualYieldIsPerPlant
                          ? 'Simulasi Panen per Tanaman (gram)'
                          : 'Simulasi Total Panen Lahan (kg)',
                      hint: _manualYieldIsPerPlant ? 'Mis. 500' : 'Mis. 20',
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: const Key('space_econ_price_field'),
                  controller: _priceValueController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Harga Jual (Rp)',
                    hint: 'Masukkan harga aktual',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<SpacePriceUnit>(
                  key: const Key('space_econ_price_unit_dropdown'),
                  initialValue: _priceUnit,
                  isExpanded: true,
                  decoration: _inputDecoration(label: 'Satuan'),
                  items: SpacePriceUnit.values
                      .map(
                        (u) => DropdownMenuItem<SpacePriceUnit>(
                          value: u,
                          child: Text(u.displayName,
                              style: const TextStyle(fontSize: 12)),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _priceUnit = val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<SpacePriceOrigin>(
            key: const Key('space_econ_price_origin_dropdown'),
            initialValue: _priceOrigin,
            isExpanded: true,
            decoration: _inputDecoration(label: 'Asal Data Harga'),
            items: SpacePriceOrigin.values
                .map(
                  (origin) => DropdownMenuItem<SpacePriceOrigin>(
                    value: origin,
                    child: Text(origin.displayName,
                        style: const TextStyle(fontSize: 12)),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              setState(() => _priceOrigin = val);
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_econ_price_location_field'),
                  controller: _priceLocationController,
                  decoration: _inputDecoration(
                    label: 'Lokasi Pasar (opsional)',
                    hint: 'Mis. Pasar Induk',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_econ_price_source_field'),
                  controller: _priceSourceController,
                  decoration: _inputDecoration(
                    label: 'Sumber Harga (opsional)',
                    hint: 'Mis. Catatan petani',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('space_econ_save_yield_price_button'),
              onPressed: _isSaving ? null : _saveYieldAndPriceConfig,
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text(
                'Simpan & Hitung Ulang Ekonomi',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDomainNoticesCard(SpaceEconomicsResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.warnings.isNotEmpty)
          SpaceWarningBanner.incompleteCost(
            title: 'Peringatan Analisis Ekonomi',
            messages: result.warnings,
          ),
        if (result.warnings.isNotEmpty && result.assumptions.isNotEmpty)
          const SizedBox(height: 12),
        if (result.assumptions.isNotEmpty)
          SpaceWarningBanner.yieldAssumptions(
            title: 'Asumsi Analisis Ekonomi',
            messages: result.assumptions,
          ),
      ],
    );
  }

  Widget _buildKeyValueRow(
    String label,
    String value, {
    bool subtle = false,
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: subtle ? Colors.black54 : Colors.black87,
                fontSize: emphasize ? 12.5 : 11.5,
                fontWeight: emphasize ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontSize: emphasize ? 13 : 11.5,
              fontWeight: emphasize ? FontWeight.bold : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required String subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing,
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 11.5),
      hintStyle: const TextStyle(fontSize: 11, color: Colors.black38),
      filled: true,
      fillColor: SpaceColors.botanicalCream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SpaceColors.forestGreen.withValues(alpha: 0.25),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SpaceColors.forestGreen.withValues(alpha: 0.2),
        ),
      ),
    );
  }
}

class _OperationalCostDialog extends StatefulWidget {
  final SpaceOperationalCostItem? existing;
  final String generatedId;

  const _OperationalCostDialog({
    required this.existing,
    required this.generatedId,
  });

  @override
  State<_OperationalCostDialog> createState() => _OperationalCostDialogState();
}

class _OperationalCostDialogState extends State<_OperationalCostDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _unitCostController;
  late final TextEditingController _qtyController;
  late final TextEditingController _noteController;

  late SpaceOperationalCostCategory _category;
  late SpaceCostBasisUnit _basisUnit;
  late bool _isExplicitZero;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _nameController = TextEditingController(text: item?.name ?? '');
    _unitCostController = TextEditingController(
      text: item != null ? item.unitCostIdr.toString() : '',
    );
    _qtyController = TextEditingController(
      text: item != null ? item.quantityPerBasis.toString() : '1',
    );
    _noteController = TextEditingController(text: item?.note ?? '');
    _category = item?.category ?? SpaceOperationalCostCategory.seedOrSeedling;
    _basisUnit = item?.basisUnit ?? SpaceCostBasisUnit.perCycleLumpSum;
    _isExplicitZero = item?.isExplicitZero ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitCostController.dispose();
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _basisExplanation(SpaceCostBasisUnit basis) {
    switch (basis) {
      case SpaceCostBasisUnit.perCycleLumpSum:
        return 'Total 1 siklus: harga satuan × jumlah unit untuk seluruh siklus.';
      case SpaceCostBasisUnit.perPlant:
        return 'Per tanaman: kuantitas adalah kebutuhan per 1 tanaman, lalu dikalikan kapasitas tanaman.';
      case SpaceCostBasisUnit.perContainer:
        return 'Per wadah: kuantitas adalah kebutuhan per 1 polibag/wadah, lalu dikalikan jumlah wadah.';
      case SpaceCostBasisUnit.perBed:
        return 'Per bedengan: kuantitas adalah kebutuhan per 1 bedengan, lalu dikalikan jumlah bedengan.';
      case SpaceCostBasisUnit.perSquareMeterEffective:
        return 'Per m² efektif: kuantitas per 1 m², lalu dikalikan luas efektif lahan.';
      case SpaceCostBasisUnit.perKgSellable:
        return 'Per kg layak jual: biaya variabel per 1 kg hasil panen bersih yang siap dijual.';
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nama biaya wajib diisi.');
      return;
    }

    final unitCost = _isExplicitZero
        ? 0.0
        : double.tryParse(_unitCostController.text.trim().replaceAll(',', '.'));
    final qty =
        double.tryParse(_qtyController.text.trim().replaceAll(',', '.'));

    if (unitCost == null || !unitCost.isFinite || unitCost < 0) {
      setState(() => _error = 'Harga satuan harus angka >= 0.');
      return;
    }
    if (qty == null || !qty.isFinite || qty < 0) {
      setState(() => _error = 'Kuantitas per basis harus angka >= 0.');
      return;
    }

    Navigator.pop(
      context,
      SpaceOperationalCostItem(
        id: widget.generatedId,
        name: name,
        category: _category,
        basisUnit: _basisUnit,
        unitCostIdr: unitCost,
        quantityPerBasis: qty,
        isExplicitZero: _isExplicitZero,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Tambah Biaya Operasional'
            : 'Edit Biaya Operasional',
        style: const TextStyle(
          color: SpaceColors.forestGreen,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('space_op_name_field'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama Biaya *'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<SpaceOperationalCostCategory>(
              key: const Key('space_op_category_dropdown'),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori Biaya'),
              items: SpaceOperationalCostCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.displayName,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<SpaceCostBasisUnit>(
              key: const Key('space_op_basis_dropdown'),
              initialValue: _basisUnit,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Basis Pengali'),
              items: SpaceCostBasisUnit.values
                  .map(
                    (b) => DropdownMenuItem(
                      value: b,
                      child: Text(b.displayName,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _basisUnit = val);
              },
            ),
            const SizedBox(height: 6),
            Text(
              _basisExplanation(_basisUnit),
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Eksplisit Rp0 (disengaja, mis. tenaga kerja sendiri)',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                Switch(
                  key: const Key('space_op_explicit_zero_switch'),
                  activeThumbColor: SpaceColors.forestGreen,
                  value: _isExplicitZero,
                  onChanged: (val) {
                    setState(() {
                      _isExplicitZero = val;
                      if (val) _unitCostController.text = '0';
                    });
                  },
                ),
              ],
            ),
            TextField(
              key: const Key('space_op_unit_cost_field'),
              controller: _unitCostController,
              enabled: !_isExplicitZero,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Harga Satuan (Rp)'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_op_qty_field'),
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Kuantitas per Basis'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_op_note_field'),
              controller: _noteController,
              decoration:
                  const InputDecoration(labelText: 'Catatan (opsional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: SpaceColors.tomatoRed,
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('space_op_save_button'),
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: SpaceColors.forestGreen,
            foregroundColor: Colors.white,
          ),
          child: const Text('Simpan Biaya'),
        ),
      ],
    );
  }
}

class _InvestmentCostDialog extends StatefulWidget {
  final SpaceInvestmentCostItem? existing;
  final String generatedId;

  const _InvestmentCostDialog({
    required this.existing,
    required this.generatedId,
  });

  @override
  State<_InvestmentCostDialog> createState() => _InvestmentCostDialogState();
}

class _InvestmentCostDialogState extends State<_InvestmentCostDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _purchaseController;
  late final TextEditingController _salvageController;
  late final TextEditingController _usableCyclesController;
  late final TextEditingController _lifeYearsController;
  late final TextEditingController _cyclesPerYearController;
  late final TextEditingController _allocationController;
  late final TextEditingController _sharedGroupController;
  late final TextEditingController _noteController;

  late SpaceInvestmentCategory _category;
  late SpaceDepreciationBasis _depBasis;
  late bool _isExplicitZero;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _nameController = TextEditingController(text: item?.name ?? '');
    _purchaseController = TextEditingController(
      text: item != null ? item.purchaseCostIdr.toString() : '',
    );
    _salvageController = TextEditingController(
      text: item != null ? item.salvageValueIdr.toString() : '0',
    );
    _usableCyclesController = TextEditingController(
      text: item?.usableCycles != null ? item!.usableCycles.toString() : '',
    );
    _lifeYearsController = TextEditingController(
      text: item?.usefulLifeYears != null
          ? item!.usefulLifeYears.toString()
          : '',
    );
    _cyclesPerYearController = TextEditingController(
      text: item?.cyclesPerYear != null ? item!.cyclesPerYear.toString() : '',
    );
    _allocationController = TextEditingController(
      text: item?.assetAllocationPercent != null
          ? item!.assetAllocationPercent.toString()
          : '',
    );
    _sharedGroupController = TextEditingController(
      text: item?.sharedAssetGroupId ?? '',
    );
    _noteController = TextEditingController(text: item?.note ?? '');
    _category = item?.category ?? SpaceInvestmentCategory.reusableContainer;
    _depBasis = item?.depreciationBasis ?? SpaceDepreciationBasis.byTotalCycles;
    _isExplicitZero = item?.isExplicitZero ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _purchaseController.dispose();
    _salvageController.dispose();
    _usableCyclesController.dispose();
    _lifeYearsController.dispose();
    _cyclesPerYearController.dispose();
    _allocationController.dispose();
    _sharedGroupController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nama aset investasi wajib diisi.');
      return;
    }

    final purchase = _isExplicitZero
        ? 0.0
        : double.tryParse(_purchaseController.text.trim().replaceAll(',', '.'));
    final salvage = _isExplicitZero
        ? 0.0
        : (double.tryParse(_salvageController.text.trim().replaceAll(',', '.')) ??
            0.0);

    if (purchase == null || !purchase.isFinite || purchase < 0) {
      setState(() => _error = 'Harga pembelian harus angka >= 0.');
      return;
    }

    int? usableCycles;
    double? lifeYears;
    double? cyclesPerYear;

    if (!_isExplicitZero) {
      if (_depBasis == SpaceDepreciationBasis.byTotalCycles) {
        usableCycles = int.tryParse(_usableCyclesController.text.trim());
        if (usableCycles == null || usableCycles < 1) {
          setState(
            () => _error = 'Jumlah siklus pemakaian wajib bilangan bulat >= 1.',
          );
          return;
        }
      } else {
        lifeYears = double.tryParse(
          _lifeYearsController.text.trim().replaceAll(',', '.'),
        );
        cyclesPerYear = double.tryParse(
          _cyclesPerYearController.text.trim().replaceAll(',', '.'),
        );
        if (lifeYears == null ||
            lifeYears <= 0 ||
            cyclesPerYear == null ||
            cyclesPerYear <= 0) {
          setState(
            () => _error =
                'Umur manfaat (tahun) dan siklus/tahun wajib diisi > 0.',
          );
          return;
        }
      }
    }

    final rawAlloc = _allocationController.text.trim().replaceAll(',', '.');
    double? allocationPercent;
    if (rawAlloc.isNotEmpty) {
      allocationPercent = double.tryParse(rawAlloc);
      if (allocationPercent == null ||
          !allocationPercent.isFinite ||
          allocationPercent <= 0 ||
          allocationPercent > 100) {
        setState(
          () => _error = 'Persentase alokasi aset harus antara > 0 hingga 100.',
        );
        return;
      }
    }

    final sharedGroup = _sharedGroupController.text.trim();
    final note = _noteController.text.trim();

    Navigator.pop(
      context,
      SpaceInvestmentCostItem(
        id: widget.generatedId,
        name: name,
        category: _category,
        purchaseCostIdr: purchase,
        salvageValueIdr: salvage,
        depreciationBasis: _depBasis,
        usableCycles: usableCycles,
        usefulLifeYears: lifeYears,
        cyclesPerYear: cyclesPerYear,
        assetAllocationPercent: allocationPercent,
        sharedAssetGroupId: sharedGroup.isEmpty ? null : sharedGroup,
        isExplicitZero: _isExplicitZero,
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Tambah Aset Investasi'
            : 'Edit Aset Investasi',
        style: const TextStyle(
          color: SpaceColors.forestGreen,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('space_inv_name_field'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama Aset *'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<SpaceInvestmentCategory>(
              key: const Key('space_inv_category_dropdown'),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori Aset'),
              items: SpaceInvestmentCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.displayName,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Eksplisit Rp0 (aset sudah lunas / tanpa beban siklus)',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                Switch(
                  key: const Key('space_inv_explicit_zero_switch'),
                  activeThumbColor: SpaceColors.forestGreen,
                  value: _isExplicitZero,
                  onChanged: (val) {
                    setState(() {
                      _isExplicitZero = val;
                      if (val) {
                        _purchaseController.text = '0';
                        _salvageController.text = '0';
                      }
                    });
                  },
                ),
              ],
            ),
            TextField(
              key: const Key('space_inv_purchase_field'),
              controller: _purchaseController,
              enabled: !_isExplicitZero,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Harga Pembelian Penuh (Rp)'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_inv_salvage_field'),
              controller: _salvageController,
              enabled: !_isExplicitZero,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Nilai Sisa (Rp)'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<SpaceDepreciationBasis>(
              key: const Key('space_inv_dep_basis_dropdown'),
              initialValue: _depBasis,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Mode Penyusutan'),
              items: SpaceDepreciationBasis.values
                  .map(
                    (d) => DropdownMenuItem(
                      value: d,
                      child: Text(d.displayName,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _depBasis = val);
              },
            ),
            const SizedBox(height: 8),
            if (_depBasis == SpaceDepreciationBasis.byTotalCycles)
              TextField(
                key: const Key('space_inv_usable_cycles_field'),
                controller: _usableCyclesController,
                enabled: !_isExplicitZero,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah Siklus Pemakaian *',
                  hintText: 'Mis. 10',
                ),
              )
            else ...[
              TextField(
                key: const Key('space_inv_life_years_field'),
                controller: _lifeYearsController,
                enabled: !_isExplicitZero,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Umur Manfaat (Tahun) *'),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('space_inv_cycles_per_year_field'),
                controller: _cyclesPerYearController,
                enabled: !_isExplicitZero,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Siklus per Tahun *'),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_inv_allocation_field'),
              controller: _allocationController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Alokasi Aset untuk Rencana Ini (%)',
                hintText: 'Kosong = asumsi 100%',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_inv_shared_group_field'),
              controller: _sharedGroupController,
              decoration: const InputDecoration(
                labelText: 'Shared Asset Group ID (opsional)',
                hintText: 'Mis. gh-utama',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('space_inv_note_field'),
              controller: _noteController,
              decoration:
                  const InputDecoration(labelText: 'Catatan (opsional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: SpaceColors.tomatoRed,
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('space_inv_save_button'),
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: SpaceColors.forestGreen,
            foregroundColor: Colors.white,
          ),
          child: const Text('Simpan Investasi'),
        ),
      ],
    );
  }
}
