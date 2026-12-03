// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/garden_economics_models.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_equipment_models.dart';
import 'package:solaterra/features/solaspace/models/garden_plan_record.dart';
import 'package:solaterra/features/solaspace/models/garden_water_models.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/services/garden_economics_adapter.dart';
import 'package:solaterra/features/solaspace/services/garden_electrical_service.dart';
import 'package:solaterra/features/solaspace/services/garden_equipment_service.dart';
import 'package:solaterra/features/solaspace/services/garden_water_service.dart';
import 'package:solaterra/features/solaspace/widgets/garden_recommendation_widgets.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

InputDecoration _v2InputDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: SpaceColors.botanicalCream,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: SpaceColors.forestGreen.withValues(alpha: 0.25),
      ),
    ),
  );
}

double? _parseOptDouble(String raw) {
  final clean = raw.trim().replaceAll(',', '.');
  if (clean.isEmpty) return null;
  final v = double.tryParse(clean);
  return (v != null && v.isFinite) ? v : null;
}

int? _parseOptInt(String raw) {
  final clean = raw.trim();
  if (clean.isEmpty) return null;
  return int.tryParse(clean);
}

// ============================================================================
// TAB 2: CAHAYA & LISTRIK (FITUR 3)
// ============================================================================

class GardenElectricalTabView extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenElectricalService electricalService;
  final ValueChanged<GardenElectricalCalculationInput> onInputChanged;

  const GardenElectricalTabView({
    super.key,
    required this.record,
    this.electricalService = const GardenElectricalService(),
    required this.onInputChanged,
  });

  @override
  State<GardenElectricalTabView> createState() =>
      _GardenElectricalTabViewState();
}

class _GardenElectricalTabViewState extends State<GardenElectricalTabView> {
  late GardenElectricalCalculationInput _input;
  late TextEditingController _tariffController;
  late TextEditingController _tariffSourceController;

  @override
  void initState() {
    super.initState();
    _input = widget.record.electricalInput ??
        const GardenElectricalCalculationInput();
    _tariffController = TextEditingController(
      text: _input.electricityTariffPerKwhIdr != null
          ? _input.electricityTariffPerKwhIdr!.toStringAsFixed(0)
          : '',
    );
    _tariffSourceController =
        TextEditingController(text: _input.tariffSourceNote);
  }

  @override
  void dispose() {
    _tariffController.dispose();
    _tariffSourceController.dispose();
    super.dispose();
  }

  void _emit(GardenElectricalCalculationInput next) {
    setState(() => _input = next);
    widget.onInputChanged(next);
  }

  Future<void> _showAddDeviceDialog() async {
    var category = GardenElectricalDeviceCategory.growLight;
    final nameCtrl = TextEditingController(text: category.displayName);
    final wattCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final hoursCtrl = TextEditingController();

    final created = await showDialog<GardenElectricalDevice>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Tambah Perangkat Listrik',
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
                DropdownButtonFormField<GardenElectricalDeviceCategory>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: _v2InputDecoration('Kategori Perangkat'),
                  items: GardenElectricalDeviceCategory.values
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setDialogState(() {
                      category = val;
                      nameCtrl.text = val.displayName;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('garden_elec_dialog_name'),
                  controller: nameCtrl,
                  decoration: _v2InputDecoration('Nama Perangkat'),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('garden_elec_dialog_watt'),
                  controller: wattCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _v2InputDecoration(
                    'Daya per Unit (Watt) *',
                    hint: 'Sesuai label produk, mis. 20',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('garden_elec_dialog_qty'),
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _v2InputDecoration('Jumlah Unit *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('garden_elec_dialog_hours'),
                        controller: hoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _v2InputDecoration(
                          'Jam/Hari *',
                          hint: '0 - 24',
                        ),
                      ),
                    ),
                  ],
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
              key: const Key('garden_elec_dialog_save'),
              onPressed: () {
                final watt = _parseOptDouble(wattCtrl.text);
                final qty = _parseOptInt(qtyCtrl.text);
                final hours = _parseOptDouble(hoursCtrl.text);
                if (watt == null ||
                    watt < 0 ||
                    qty == null ||
                    qty <= 0 ||
                    hours == null ||
                    hours < 0 ||
                    hours > 24) {
                  return;
                }
                Navigator.pop(
                  ctx,
                  GardenElectricalDevice(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    name: nameCtrl.text.trim().isEmpty
                        ? category.displayName
                        : nameCtrl.text.trim(),
                    category: category,
                    wattage: watt,
                    quantity: qty,
                    hoursPerDay: hours,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.forestGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (created != null) {
      _emit(_input.copyWith(devices: [..._input.devices, created]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final aiResult = widget.record.result;
    final calc = widget.electricalService.calculate(_input);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        if (aiResult != null) ...[
          GardenSectionCard(
            title: 'Kebutuhan Pencahayaan (Grow Light)',
            subtitle: aiResult.growLightNeeds.isRequired
                ? 'Direkomendasikan karena cahaya alami terbatas.'
                : 'Tidak wajib untuk kondisi pencahayaan yang dilaporkan.',
            icon: Icons.wb_incandescent_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  aiResult.growLightNeeds.summary,
                  style: const TextStyle(fontSize: 12, height: 1.45),
                ),
                if (aiResult.growLightNeeds.specifications.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GardenBulletList(items: aiResult.growLightNeeds.specifications),
                ],
                if (aiResult.growLightNeeds.placementNote.isNotEmpty)
                  Text(
                    'Penempatan: ${aiResult.growLightNeeds.placementNote}',
                    style: const TextStyle(fontSize: 11.5, height: 1.4),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        GardenSectionCard(
          key: const Key('garden_electrical_calc_card'),
          title: 'Analisis Kebutuhan Listrik (Deterministik)',
          subtitle:
              'Masukkan spesifikasi daya (Watt) dan jam operasi aktual dari label perangkat.',
          icon: Icons.bolt_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (calc.hasDevices) ...[
                _MetricGrid(
                  entries: [
                    _QuickMetric(
                      'Total Daya Terpasang',
                      '${SpaceUiFormatters.formatDecimal(calc.totalInstalledWatt)} W',
                    ),
                    _QuickMetric(
                      'Energi Harian',
                      '${SpaceUiFormatters.formatDecimal(calc.dailyEnergyWh)} Wh (${SpaceUiFormatters.formatDecimal(calc.dailyEnergyKwh, decimals: 3)} kWh)',
                    ),
                    _QuickMetric(
                      'Energi Bulanan (${calc.daysPerMonth} hr)',
                      '${SpaceUiFormatters.formatDecimal(calc.monthlyEnergyKwh)} kWh',
                    ),
                    _QuickMetric(
                      'Estimasi Biaya / Bulan',
                      calc.monthlyCostIdr != null
                          ? SpaceUiFormatters.formatRupiah(calc.monthlyCostIdr!)
                          : 'Masukkan tarif Rp/kWh',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (_input.devices.isNotEmpty) ...[
                const Text(
                  'Daftar Perangkat Terdaftar',
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                ...calc.deviceBreakdowns.map(
                  (b) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SpaceColors.botanicalCream,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${b.device.name} (${b.device.quantity} unit)',
                                style: const TextStyle(
                                  color: SpaceColors.forestGreen,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                '${SpaceUiFormatters.formatDecimal(b.totalWatt)} W • ${SpaceUiFormatters.formatDecimal(b.device.hoursPerDay)} jam/hari • ${SpaceUiFormatters.formatDecimal(b.monthlyEnergyKwh)} kWh/bln',
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: SpaceColors.tomatoRed,
                          ),
                          onPressed: () {
                            _emit(
                              _input.copyWith(
                                devices: _input.devices
                                    .where((d) => d.id != b.device.id)
                                    .toList(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('garden_elec_add_device_button'),
                  onPressed: _showAddDeviceDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SpaceColors.forestGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah Perangkat Listrik'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_elec_tariff_field'),
                      controller: _tariffController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _v2InputDecoration(
                        'Tarif Listrik (Rp/kWh) — Opsional',
                        hint: 'Sesuai golongan PLN Anda',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('garden_elec_apply_tariff_button'),
                    onPressed: () {
                      final tariff = _parseOptDouble(_tariffController.text);
                      _emit(
                        _input.copyWith(
                          electricityTariffPerKwhIdr: tariff,
                          clearTariff: tariff == null,
                          tariffSourceNote: _tariffSourceController.text.trim(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SpaceColors.potatoGold,
                      foregroundColor: SpaceColors.forestGreen,
                    ),
                    child: const Text('Hitung'),
                  ),
                ],
              ),
              if (calc.missingDataPrompts.isNotEmpty) ...[
                const SizedBox(height: 10),
                GardenBulletList(
                  items: calc.missingDataPrompts,
                  bulletColor: const Color(0xFF8A5A00),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        GardenElectricalDiagramCard(breakdowns: calc.deviceBreakdowns),
        const SizedBox(height: 14),
        GardenSafetyWarningCard(notes: calc.safetyWarnings),
      ],
    );
  }
}

// ============================================================================
// TAB 3: AIR & POMPA (FITUR 4)
// ============================================================================

class GardenWaterTabView extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenWaterService waterService;
  final ValueChanged<GardenWaterCalculationInput> onInputChanged;

  const GardenWaterTabView({
    super.key,
    required this.record,
    this.waterService = const GardenWaterService(),
    required this.onInputChanged,
  });

  @override
  State<GardenWaterTabView> createState() => _GardenWaterTabViewState();
}

class _GardenWaterTabViewState extends State<GardenWaterTabView> {
  late GardenWaterCalculationInput _input;
  late TextEditingController _plantCountCtrl;
  late TextEditingController _waterPerPlantCtrl;
  late TextEditingController _systemDailyWaterCtrl;
  late TextEditingController _pointsCtrl;
  late TextEditingController _flowPerPointCtrl;
  late TextEditingController _pipeLengthCtrl;
  late TextEditingController _elevationCtrl;
  late TextEditingController _pipeDiameterCtrl;
  late TextEditingController _pumpFlowCtrl;
  late TextEditingController _pumpHeadCtrl;

  @override
  void initState() {
    super.initState();
    final aiCat = widget.record.result?.recommendedSystem.category ?? 'rak_pot';
    final aiPump =
        widget.record.result?.waterAndPumpNeeds.isPumpRequired ?? false;
    _input = widget.record.waterInput ??
        GardenWaterCalculationInput(
          cultivationSystemCategory: aiCat,
          usePumpedIrrigation: aiPump,
        );

    String sNum(num? v) => v == null ? '' : v.toString();
    _plantCountCtrl = TextEditingController(text: sNum(_input.plantCount));
    _waterPerPlantCtrl =
        TextEditingController(text: sNum(_input.waterPerPlantLitersPerDay));
    _systemDailyWaterCtrl =
        TextEditingController(text: sNum(_input.systemDailyWaterLiters));
    _pointsCtrl = TextEditingController(text: sNum(_input.distributionPoints));
    _flowPerPointCtrl =
        TextEditingController(text: sNum(_input.flowRatePerPointLph));
    _pipeLengthCtrl = TextEditingController(text: sNum(_input.pipeLengthM));
    _elevationCtrl = TextEditingController(text: sNum(_input.elevationHeightM));
    _pipeDiameterCtrl =
        TextEditingController(text: sNum(_input.pipeDiameterMm));
    _pumpFlowCtrl =
        TextEditingController(text: sNum(_input.pumpSpecMaxFlowLph));
    _pumpHeadCtrl = TextEditingController(text: sNum(_input.pumpSpecMaxHeadM));
  }

  @override
  void dispose() {
    _plantCountCtrl.dispose();
    _waterPerPlantCtrl.dispose();
    _systemDailyWaterCtrl.dispose();
    _pointsCtrl.dispose();
    _flowPerPointCtrl.dispose();
    _pipeLengthCtrl.dispose();
    _elevationCtrl.dispose();
    _pipeDiameterCtrl.dispose();
    _pumpFlowCtrl.dispose();
    _pumpHeadCtrl.dispose();
    super.dispose();
  }

  void _applyInputs() {
    final next = GardenWaterCalculationInput(
      cultivationSystemCategory: _input.cultivationSystemCategory,
      usePumpedIrrigation: _input.usePumpedIrrigation,
      plantCount: _parseOptInt(_plantCountCtrl.text),
      waterPerPlantLitersPerDay: _parseOptDouble(_waterPerPlantCtrl.text),
      systemDailyWaterLiters: _parseOptDouble(_systemDailyWaterCtrl.text),
      reservoirBufferDays: _input.reservoirBufferDays,
      distributionPoints: _parseOptInt(_pointsCtrl.text),
      flowRatePerPointLph: _parseOptDouble(_flowPerPointCtrl.text),
      pipeLengthM: _parseOptDouble(_pipeLengthCtrl.text),
      elevationHeightM: _parseOptDouble(_elevationCtrl.text),
      pipeDiameterMm: _parseOptDouble(_pipeDiameterCtrl.text),
      pumpSpecMaxFlowLph: _parseOptDouble(_pumpFlowCtrl.text),
      pumpSpecMaxHeadM: _parseOptDouble(_pumpHeadCtrl.text),
    );
    setState(() => _input = next);
    widget.onInputChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final calc = widget.waterService.calculate(_input);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        GardenSectionCard(
          key: const Key('garden_water_input_card'),
          title: 'Parameter Kebutuhan Air & Pipa',
          subtitle:
              'Isi data yang Anda ketahui; sistem tidak mengarang debit tanaman dan tidak memaksa pompa bila tidak diperlukan.',
          icon: Icons.water_drop_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile.adaptive(
                  key: const Key('garden_water_pump_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Gunakan Sistem Irigasi Berpompa / Sirkulasi',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    calc.irrigationModeNote,
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: _input.usePumpedIrrigation ||
                      widget.waterService.systemTypicallyRequiresPump(
                        _input.cultivationSystemCategory,
                      ),
                  onChanged: widget.waterService.systemTypicallyRequiresPump(
                          _input.cultivationSystemCategory)
                      ? null
                      : (val) {
                          setState(() {
                            _input = _input.copyWith(usePumpedIrrigation: val);
                          });
                          widget.onInputChanged(_input);
                        },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_water_plant_count_field'),
                      controller: _plantCountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Jumlah Tanaman'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('garden_water_per_plant_field'),
                      controller: _waterPerPlantCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _v2InputDecoration('Air/Tanaman (L/hr)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('garden_water_system_daily_field'),
                controller: _systemDailyWaterCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _v2InputDecoration(
                  'Atau Air Total Sistem (L/hari) — Opsional',
                ),
              ),
              if (calc.isPumpRequired) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('garden_water_points_field'),
                        controller: _pointsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _v2InputDecoration('Titik Distribusi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('garden_water_flow_point_field'),
                        controller: _flowPerPointCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _v2InputDecoration('Debit/Titik (L/jam)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('garden_water_pipe_len_field'),
                        controller: _pipeLengthCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _v2InputDecoration('Panjang Pipa (m)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('garden_water_elevation_field'),
                        controller: _elevationCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _v2InputDecoration('Beda Tinggi (m)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('garden_water_pipe_dia_field'),
                  controller: _pipeDiameterCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _v2InputDecoration(
                    'Diameter Dalam Pipa (mm)',
                    hint: 'Mis. 16 atau 20',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pumpFlowCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration:
                            _v2InputDecoration('Pompa Ada: Debit (L/jam)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _pumpHeadCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration:
                            _v2InputDecoration('Pompa Ada: Head Maks (m)'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('garden_water_calculate_button'),
                  onPressed: _applyInputs,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SpaceColors.forestGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.calculate_outlined, size: 18),
                  label: const Text('Hitung Kebutuhan Air & Pompa'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GardenSectionCard(
          key: const Key('garden_water_result_card'),
          title: 'Hasil Perhitungan Air & Pompa',
          icon: Icons.analytics_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (calc.validationErrors.isNotEmpty)
                GardenBulletList(
                  items: calc.validationErrors,
                  bulletColor: SpaceColors.tomatoRed,
                )
              else ...[
                _MetricGrid(
                  entries: [
                    _QuickMetric(
                      'Kebutuhan Air / Hari',
                      calc.dailyWaterLiters != null
                          ? '${SpaceUiFormatters.formatDecimal(calc.dailyWaterLiters!)} L/hari'
                          : 'Belum cukup data',
                    ),
                    _QuickMetric(
                      'Kapasitas Reservoir',
                      calc.recommendedReservoirLiters != null
                          ? 'Min. ${SpaceUiFormatters.formatDecimal(calc.recommendedReservoirLiters!)} L'
                          : 'Belum cukup data',
                    ),
                    if (calc.flowPerPointLph != null)
                      _QuickMetric(
                        'Debit per Titik',
                        '${SpaceUiFormatters.formatDecimal(calc.flowPerPointLph!)} L/jam',
                      ),
                    if (calc.totalSystemFlowLph != null)
                      _QuickMetric(
                        'Debit Total Sistem',
                        '${SpaceUiFormatters.formatDecimal(calc.totalSystemFlowLph!)} L/jam',
                      ),
                    if (calc.estimatedTotalDynamicHeadM != null)
                      _QuickMetric(
                        'Perkiraan Head (TDH)',
                        '${SpaceUiFormatters.formatDecimal(calc.estimatedTotalDynamicHeadM!, decimals: 2)} m',
                      ),
                    if (calc.hasPumpRange)
                      _QuickMetric(
                        'Rentang Pompa Anjuran',
                        '${calc.recommendedPumpFlowMinLph!.toStringAsFixed(0)}–${calc.recommendedPumpFlowMaxLph!.toStringAsFixed(0)} L/jam • ${calc.recommendedPumpHeadMinM!.toStringAsFixed(1)}–${calc.recommendedPumpHeadMaxM!.toStringAsFixed(1)} m',
                      ),
                  ],
                ),
                if (calc.existingPumpCheckNote != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    calc.existingPumpCheckNote!,
                    style: const TextStyle(
                      color: SpaceColors.forestGreen,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
                if (calc.missingInputs.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Data yang Perlu Dilengkapi',
                    style: TextStyle(
                      color: Color(0xFF8A5A00),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GardenBulletList(
                    items: calc.missingInputs,
                    bulletColor: const Color(0xFF8A5A00),
                  ),
                ],
                if (calc.limitations.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Catatan Keterbatasan Perhitungan',
                    style: TextStyle(
                      color: SpaceColors.tomatoRed,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GardenBulletList(
                    items: calc.limitations,
                    bulletColor: SpaceColors.tomatoRed,
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 4: ANALISIS EKONOMI (FITUR 2 — INTEGRASI SpaceEconomicsService)
// ============================================================================

class GardenEconomicsTabView extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenEconomicsAdapter adapter;
  final ValueChanged<GardenEconomicsConfig> onConfigChanged;

  const GardenEconomicsTabView({
    super.key,
    required this.record,
    this.adapter = const GardenEconomicsAdapter(),
    required this.onConfigChanged,
  });

  @override
  State<GardenEconomicsTabView> createState() => _GardenEconomicsTabViewState();
}

class _GardenEconomicsTabViewState extends State<GardenEconomicsTabView> {
  late GardenEconomicsConfig _config;
  late TextEditingController _plantNameCtrl;
  late TextEditingController _plantCountCtrl;
  late TextEditingController _yieldPerPlantCtrl;
  late TextEditingController _marketableCtrl;
  late TextEditingController _lossCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _priceSourceCtrl;
  late TextEditingController _priceLocCtrl;
  late TextEditingController _priceDateCtrl;

  // Biaya operasional terstruktur (Rp per siklus)
  late TextEditingController _seedCostCtrl;
  late TextEditingController _mediaCostCtrl;
  late TextEditingController _fertCostCtrl;
  late TextEditingController _waterElecCostCtrl;
  late TextEditingController _laborCostCtrl;
  late TextEditingController _otherOpCostCtrl;

  // Biaya investasi peralatan (dipisah dari operasional!)
  late TextEditingController _equipInvestCtrl;
  late TextEditingController _equipCyclesCtrl;

  SpacePriceOrigin _priceOrigin = SpacePriceOrigin.userInput;

  @override
  void initState() {
    super.initState();
    final defaultPlant = widget.record.result?.suitablePlants.isNotEmpty == true
        ? widget.record.result!.suitablePlants.first.name
        : (widget.record.input.desiredPlants.isNotEmpty
            ? widget.record.input.desiredPlants.first
            : '');
    _config = widget.record.economicsConfig ??
        GardenEconomicsConfig(plantName: defaultPlant);

    final econ = _config.economicsInput;
    _priceOrigin = econ.sellingPrice?.origin ?? SpacePriceOrigin.userInput;

    String findOp(SpaceOperationalCostCategory cat) {
      for (final item in econ.operationalCosts) {
        if (item.category == cat) {
          return item.unitCostIdr.toStringAsFixed(0);
        }
      }
      return '';
    }

    final firstInv =
        econ.investmentCosts.isNotEmpty ? econ.investmentCosts.first : null;

    _plantNameCtrl = TextEditingController(text: _config.plantName);
    _plantCountCtrl = TextEditingController(
      text: _config.plantCount?.toString() ?? '',
    );
    _yieldPerPlantCtrl = TextEditingController(
      text: econ.marketableConfig.manualYieldPerPlantGram?.toString() ?? '',
    );
    _marketableCtrl = TextEditingController(
      text: econ.marketableConfig.marketablePercent?.toString() ?? '',
    );
    _lossCtrl = TextEditingController(
      text: econ.marketableConfig.postHarvestLossPercent?.toString() ?? '',
    );
    _priceCtrl = TextEditingController(
      text: econ.sellingPrice?.pricePerUnitIdr?.toStringAsFixed(0) ?? '',
    );
    _priceSourceCtrl =
        TextEditingController(text: econ.sellingPrice?.sourceName ?? '');
    _priceLocCtrl =
        TextEditingController(text: econ.sellingPrice?.location ?? '');
    _priceDateCtrl = TextEditingController(
      text: econ.sellingPrice?.referenceDate != null
          ? econ.sellingPrice!.referenceDate!.toIso8601String().split('T').first
          : '',
    );

    _seedCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.seedOrSeedling),
    );
    _mediaCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.growingMedia),
    );
    _fertCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.fertilizer),
    );
    _waterElecCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.waterAndElectricity),
    );
    _laborCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.labor),
    );
    _otherOpCostCtrl = TextEditingController(
      text: findOp(SpaceOperationalCostCategory.otherOperational),
    );
    _equipInvestCtrl = TextEditingController(
      text: firstInv != null ? firstInv.purchaseCostIdr.toStringAsFixed(0) : '',
    );
    _equipCyclesCtrl = TextEditingController(
      text: firstInv?.usableCycles?.toString() ?? '4',
    );
  }

  @override
  void dispose() {
    _plantNameCtrl.dispose();
    _plantCountCtrl.dispose();
    _yieldPerPlantCtrl.dispose();
    _marketableCtrl.dispose();
    _lossCtrl.dispose();
    _priceCtrl.dispose();
    _priceSourceCtrl.dispose();
    _priceLocCtrl.dispose();
    _priceDateCtrl.dispose();
    _seedCostCtrl.dispose();
    _mediaCostCtrl.dispose();
    _fertCostCtrl.dispose();
    _waterElecCostCtrl.dispose();
    _laborCostCtrl.dispose();
    _otherOpCostCtrl.dispose();
    _equipInvestCtrl.dispose();
    _equipCyclesCtrl.dispose();
    super.dispose();
  }

  void _saveAndRecalculate() {
    final opItems = <SpaceOperationalCostItem>[];
    void addOp(
      String id,
      String name,
      SpaceOperationalCostCategory cat,
      TextEditingController ctrl,
    ) {
      final val = _parseOptDouble(ctrl.text);
      if (val == null) return;
      opItems.add(
        SpaceOperationalCostItem(
          id: id,
          name: name,
          category: cat,
          unitCostIdr: val,
          isExplicitZero: val == 0,
        ),
      );
    }

    addOp('op_seed', 'Benih / Bibit', SpaceOperationalCostCategory.seedOrSeedling, _seedCostCtrl);
    addOp('op_media', 'Media Tanam', SpaceOperationalCostCategory.growingMedia, _mediaCostCtrl);
    addOp('op_fert', 'Pupuk / Nutrisi', SpaceOperationalCostCategory.fertilizer, _fertCostCtrl);
    addOp('op_util', 'Air & Listrik', SpaceOperationalCostCategory.waterAndElectricity, _waterElecCostCtrl);
    addOp('op_labor', 'Tenaga Kerja', SpaceOperationalCostCategory.labor, _laborCostCtrl);
    addOp('op_other', 'Biaya Operasional Lain', SpaceOperationalCostCategory.otherOperational, _otherOpCostCtrl);

    final invItems = <SpaceInvestmentCostItem>[];
    final invVal = _parseOptDouble(_equipInvestCtrl.text);
    final invCycles = _parseOptInt(_equipCyclesCtrl.text) ?? 4;
    if (invVal != null) {
      invItems.add(
        SpaceInvestmentCostItem(
          id: 'inv_equip',
          name: 'Peralatan & Struktur Kebun',
          category: SpaceInvestmentCategory.cultivationEquipment,
          purchaseCostIdr: invVal,
          usableCycles: invCycles < 1 ? 1 : invCycles,
          isExplicitZero: invVal == 0,
        ),
      );
    }

    final priceVal = _parseOptDouble(_priceCtrl.text);
    final parsedDate = _priceDateCtrl.text.trim().isNotEmpty
        ? DateTime.tryParse(_priceDateCtrl.text.trim())
        : null;

    final next = GardenEconomicsConfig(
      plantName: _plantNameCtrl.text.trim(),
      plantCount: _parseOptInt(_plantCountCtrl.text),
      economicsInput: SpaceEconomicsInput(
        operationalCosts: opItems,
        investmentCosts: invItems,
        marketableConfig: SpaceMarketableYieldConfig(
          marketablePercent: _parseOptDouble(_marketableCtrl.text),
          postHarvestLossPercent: _parseOptDouble(_lossCtrl.text),
          manualYieldPerPlantGram: _parseOptDouble(_yieldPerPlantCtrl.text),
        ),
        sellingPrice: priceVal != null
            ? SpaceSellingPriceSpec(
                pricePerUnitIdr: priceVal,
                origin: _priceOrigin,
                sourceName: _priceSourceCtrl.text.trim().isEmpty
                    ? null
                    : _priceSourceCtrl.text.trim(),
                location: _priceLocCtrl.text.trim().isEmpty
                    ? null
                    : _priceLocCtrl.text.trim(),
                referenceDate: parsedDate,
              )
            : null,
      ),
    );

    setState(() => _config = next);
    widget.onConfigChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final areaSqm =
        widget.record.effectiveDimensionEstimation?.representativeAreaSqm ??
            widget.record.input.estimatedAreaSqm;
    final eval = widget.adapter.evaluate(
      config: _config,
      aiResult: widget.record.result,
      areaSqm: areaSqm,
    );
    final econResult = eval.economicsResult;
    final scenario = econResult != null && econResult.scenarios.isNotEmpty
        ? econResult.scenarios.first
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        GardenSectionCard(
          key: const Key('garden_econ_input_card'),
          title: 'Input Analisis Ekonomi Kebun',
          subtitle:
              'Terintegrasi dengan mesin ekonomi SOLASPACE (deterministik). Harga tidak dikarang — isi harga aktual atau referensi bersumber.',
          icon: Icons.payments_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_plant_name_field'),
                      controller: _plantNameCtrl,
                      decoration: _v2InputDecoration('Jenis Tanaman'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_plant_count_field'),
                      controller: _plantCountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Jumlah Tanaman'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('garden_econ_yield_gram_field'),
                controller: _yieldPerPlantCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _v2InputDecoration(
                  'Perkiraan Hasil Panen (gram / tanaman)',
                  hint: 'Mis. 500',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_marketable_field'),
                      controller: _marketableCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _v2InputDecoration('Layak Jual (%)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_loss_field'),
                      controller: _lossCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _v2InputDecoration('Susut Panen (%)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_price_field'),
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Harga Jual (Rp/kg)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<SpacePriceOrigin>(
                      initialValue: _priceOrigin,
                      isExpanded: true,
                      decoration: _v2InputDecoration('Asal Harga'),
                      items: SpacePriceOrigin.values
                          .map(
                            (o) => DropdownMenuItem(
                              value: o,
                              child: Text(
                                o.displayName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _priceOrigin = val);
                      },
                    ),
                  ),
                ],
              ),
              if (_priceOrigin == SpacePriceOrigin.referenceData) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _priceSourceCtrl,
                  decoration: _v2InputDecoration('Sumber Harga Eksternal *'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _priceLocCtrl,
                        decoration: _v2InputDecoration('Lokasi Pasar *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _priceDateCtrl,
                        decoration: _v2InputDecoration(
                          'Tanggal (YYYY-MM-DD) *',
                          hint: '2026-12-01',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Biaya Operasional per Siklus (Rp)',
                style: TextStyle(
                  color: SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_seed_cost_field'),
                      controller: _seedCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Benih / Bibit'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_media_cost_field'),
                      controller: _mediaCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Media Tanam'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_fert_cost_field'),
                      controller: _fertCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Pupuk / Nutrisi'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_util_cost_field'),
                      controller: _waterElecCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Air & Listrik'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_labor_cost_field'),
                      controller: _laborCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Tenaga Kerja (0=sendiri)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _otherOpCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Biaya Lain'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Biaya Investasi Peralatan Multi-Siklus (Terpisah dari Operasional)',
                style: TextStyle(
                  color: SpaceColors.eggplantPurple,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('garden_econ_invest_cost_field'),
                      controller: _equipInvestCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Harga Beli Peralatan (Rp)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _equipCyclesCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _v2InputDecoration('Umur Pakai (Siklus)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('garden_econ_calculate_button'),
                  onPressed: _saveAndRecalculate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SpaceColors.forestGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.calculate_outlined, size: 18),
                  label: const Text('Hitung Analisis Ekonomi'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GardenSectionCard(
          key: const Key('garden_econ_result_card'),
          title: 'Hasil Analisis Ekonomi',
          icon: Icons.trending_up_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eval.validationErrors.isNotEmpty)
                GardenBulletList(
                  items: eval.validationErrors,
                  bulletColor: SpaceColors.tomatoRed,
                ),
              if (econResult != null) ...[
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
                ),
                const SizedBox(height: 10),
              ],
              if (scenario != null) ...[
                Text(
                  scenario.displayOutcomeLabel,
                  style: const TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                _MetricGrid(
                  entries: [
                    _QuickMetric(
                      'Hasil Panen Layak Jual',
                      '${SpaceUiFormatters.formatDecimal(scenario.netSellableKg)} kg',
                    ),
                    _QuickMetric(
                      'Pendapatan Kotor',
                      scenario.grossRevenueIdr != null
                          ? SpaceUiFormatters.formatRupiah(
                              scenario.grossRevenueIdr!,
                            )
                          : 'Isi harga jual',
                    ),
                    _QuickMetric(
                      'Total Biaya Produksi',
                      SpaceUiFormatters.formatRupiah(scenario.totalCostIdr),
                    ),
                    _QuickMetric(
                      scenario.isProvisionalBecausePartialCost
                          ? 'Surplus / Defisit Sementara'
                          : 'Keuntungan Bersih',
                      scenario.netProfitIdr != null
                          ? SpaceUiFormatters.formatRupiah(scenario.netProfitIdr!)
                          : 'Data belum lengkap',
                    ),
                    _QuickMetric(
                      'Margin Keuntungan',
                      scenario.profitMarginPercent != null
                          ? '${SpaceUiFormatters.formatDecimal(scenario.profitMarginPercent!)}%'
                          : '-',
                    ),
                    _QuickMetric(
                      'R/C Ratio',
                      scenario.revenueCostRatio != null
                          ? SpaceUiFormatters.formatDecimal(
                              scenario.revenueCostRatio!,
                            )
                          : '-',
                    ),
                    _QuickMetric(
                      'BEP Volume',
                      scenario.breakEvenSellableKg != null
                          ? '${SpaceUiFormatters.formatDecimal(scenario.breakEvenSellableKg!)} kg'
                          : '-',
                    ),
                    _QuickMetric(
                      'BEP Harga',
                      scenario.breakEvenPricePerKgIdr != null
                          ? '${SpaceUiFormatters.formatRupiah(scenario.breakEvenPricePerKgIdr!)}/kg'
                          : '-',
                    ),
                  ],
                ),
              ],
              if (eval.missingInputs.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Input yang Perlu Dilengkapi',
                  style: TextStyle(
                    color: Color(0xFF8A5A00),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                GardenBulletList(
                  items: eval.missingInputs,
                  bulletColor: const Color(0xFF8A5A00),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 5: DAFTAR PERALATAN, BIAYA KESELURUHAN & PERINGATAN (FITUR 5)
// ============================================================================

class GardenEquipmentAndCostTabView extends StatefulWidget {
  final GardenPlanRecord record;
  final GardenEquipmentService equipmentService;
  final GardenElectricalService electricalService;
  final GardenWaterService waterService;
  final GardenEconomicsAdapter economicsAdapter;
  final ValueChanged<Map<String, GardenEquipmentPriceEntry>> onPricesChanged;

  const GardenEquipmentAndCostTabView({
    super.key,
    required this.record,
    this.equipmentService = const GardenEquipmentService(),
    this.electricalService = const GardenElectricalService(),
    this.waterService = const GardenWaterService(),
    this.economicsAdapter = const GardenEconomicsAdapter(),
    required this.onPricesChanged,
  });

  @override
  State<GardenEquipmentAndCostTabView> createState() =>
      _GardenEquipmentAndCostTabViewState();
}

class _GardenEquipmentAndCostTabViewState
    extends State<GardenEquipmentAndCostTabView> {
  late Map<String, GardenEquipmentPriceEntry> _priceOverrides;

  @override
  void initState() {
    super.initState();
    _priceOverrides = Map<String, GardenEquipmentPriceEntry>.from(
      widget.record.equipmentPriceOverrides,
    );
  }

  Future<void> _editEquipmentPrice(GardenEquipmentItem item) async {
    final existing = _priceOverrides[item.id];
    final minCtrl = TextEditingController(
      text: existing?.priceMinIdr?.toStringAsFixed(0) ?? '',
    );
    final maxCtrl = TextEditingController(
      text: existing?.priceMaxIdr?.toStringAsFixed(0) ?? '',
    );
    final srcCtrl = TextEditingController(text: existing?.priceSource ?? '');
    final dateCtrl = TextEditingController(text: existing?.priceDate ?? '');

    final updated = await showDialog<GardenEquipmentPriceEntry>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Catat Harga: ${item.categoryOrItemName}',
          style: const TextStyle(
            color: SpaceColors.forestGreen,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: minCtrl,
                keyboardType: TextInputType.number,
                decoration: _v2InputDecoration('Harga Minimum (Rp)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: maxCtrl,
                keyboardType: TextInputType.number,
                decoration: _v2InputDecoration('Harga Maksimum (Rp) — Opsional'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: srcCtrl,
                decoration: _v2InputDecoration(
                  'Sumber Harga *',
                  hint: 'Mis. Toko tani lokal / survei langsung',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dateCtrl,
                decoration: _v2InputDecoration(
                  'Tanggal Cek Harga *',
                  hint: 'Mis. 2026-12-01',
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
            onPressed: () {
              final minV = _parseOptDouble(minCtrl.text);
              final maxV = _parseOptDouble(maxCtrl.text);
              if (minV == null || minV < 0) return;
              if (maxV != null && maxV < minV) return;
              if (srcCtrl.text.trim().isEmpty || dateCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                ctx,
                GardenEquipmentPriceEntry(
                  priceMinIdr: minV,
                  priceMaxIdr: maxV,
                  priceSource: srcCtrl.text.trim(),
                  priceDate: dateCtrl.text.trim(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SpaceColors.forestGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (updated != null) {
      setState(() => _priceOverrides[item.id] = updated);
      widget.onPricesChanged(Map<String, GardenEquipmentPriceEntry>.from(_priceOverrides));
    }
  }

  @override
  Widget build(BuildContext context) {
    final aiResult = widget.record.result;
    if (aiResult == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('Jalankan analisis AI terlebih dahulu untuk melihat daftar peralatan.'),
        ),
      );
    }

    final elecResult = widget.record.electricalInput != null
        ? widget.electricalService.calculate(widget.record.electricalInput!)
        : null;
    final waterResult = widget.record.waterInput != null
        ? widget.waterService.calculate(widget.record.waterInput!)
        : null;
    final econEval = widget.record.economicsConfig != null
        ? widget.economicsAdapter.evaluate(
            config: widget.record.economicsConfig!,
            aiResult: aiResult,
            areaSqm:
                widget.record.effectiveDimensionEstimation?.representativeAreaSqm ??
                    widget.record.input.estimatedAreaSqm,
          )
        : null;

    final items = widget.equipmentService.buildRecommendations(
      input: widget.record.input,
      aiResult: aiResult,
      electricalResult: elecResult,
      waterResult: waterResult,
      priceOverrides: _priceOverrides,
    );

    final overall = widget.equipmentService.calculateOverallCostSummary(
      equipmentItems: items,
      economicsResult: econEval?.economicsResult,
      electricalResult: elecResult,
    );

    // Kelompokkan per 8 grup.
    final grouped = <GardenEquipmentGroup, List<GardenEquipmentItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.group, () => []).add(item);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        // Bagian 11: Estimasi Biaya Keseluruhan
        GardenSectionCard(
          key: const Key('garden_overall_cost_summary_card'),
          title: 'Estimasi Biaya Keseluruhan',
          subtitle:
              'Rekap deterministik modal peralatan, biaya operasional siklus, dan listrik bulanan (hanya dari data yang dikonfirmasi).',
          icon: Icons.account_balance_wallet_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MetricGrid(
                entries: [
                  _QuickMetric(
                    'Modal Peralatan Terisi (${overall.pricedEquipmentItems}/${overall.totalEquipmentItems})',
                    overall.pricedEquipmentItems > 0
                        ? '${SpaceUiFormatters.formatRupiah(overall.equipmentCapitalMinIdr)} – ${SpaceUiFormatters.formatRupiah(overall.equipmentCapitalMaxIdr)}'
                        : 'Belum ada harga diisi',
                  ),
                  _QuickMetric(
                    'Operasional / Siklus',
                    overall.operationalCostPerCycleIdr != null
                        ? SpaceUiFormatters.formatRupiah(
                            overall.operationalCostPerCycleIdr!,
                          )
                        : 'Isi di tab Ekonomi',
                  ),
                  _QuickMetric(
                    'Penyusutan Investasi / Siklus',
                    overall.investmentDepreciationPerCycleIdr != null
                        ? SpaceUiFormatters.formatRupiah(
                            overall.investmentDepreciationPerCycleIdr!,
                          )
                        : '-',
                  ),
                  _QuickMetric(
                    'Listrik / Bulan',
                    overall.monthlyElectricityCostIdr != null
                        ? SpaceUiFormatters.formatRupiah(
                            overall.monthlyElectricityCostIdr!,
                          )
                        : 'Isi tarif di tab Listrik',
                  ),
                ],
              ),
              if (overall.completenessNotes.isNotEmpty) ...[
                const SizedBox(height: 10),
                GardenBulletList(
                  items: overall.completenessNotes,
                  bulletColor: const Color(0xFF8A5A00),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Bagian 10: Daftar Peralatan per Kategori
        GardenSectionCard(
          key: const Key('garden_equipment_list_card'),
          title: 'Daftar Kebutuhan & Spesifikasi Peralatan',
          subtitle:
              'Menampilkan spesifikasi minimum yang harus dicari (tanpa merek/harga/link toko fiktif). Ketuk item untuk mencatat hasil cek harga nyata.',
          icon: Icons.shopping_cart_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: grouped.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key.displayName,
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...entry.value.map(
                      (item) => Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: SpaceColors.botanicalCream,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.categoryOrItemName,
                                    style: const TextStyle(
                                      color: SpaceColors.forestGreen,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _editEquipmentPrice(item),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    item.hasVerifiedPrice
                                        ? 'Ubah Harga'
                                        : '+ Catat Harga',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Spesifikasi min.: ${item.minimumSpec}',
                              style: const TextStyle(fontSize: 11.5, height: 1.35),
                            ),
                            Text(
                              'Jumlah: ${item.quantityLabel} • Fungsi: ${item.purpose}',
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Alternatif ekonomis: ${item.economicalAlternative}',
                              style: const TextStyle(
                                color: SpaceColors.forestGreen,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (item.hasVerifiedPrice)
                              Text(
                                'Harga dicatat: ${SpaceUiFormatters.formatRupiah(item.priceEntry!.priceMinIdr!)}'
                                '${item.priceEntry!.priceMaxIdr != null ? ' – ${SpaceUiFormatters.formatRupiah(item.priceEntry!.priceMaxIdr!)}' : ''}'
                                ' (${item.priceEntry!.priceSource}, ${item.priceEntry!.priceDate})',
                                style: const TextStyle(
                                  color: SpaceColors.eggplantPurple,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              )
                            else
                              const Text(
                                'Belum ada harga terverifikasi — cari produk nyata sesuai spesifikasi minimum di atas.',
                                style: TextStyle(
                                  color: Color(0xFF7A4F01),
                                  fontStyle: FontStyle.italic,
                                  fontSize: 10.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        // Bagian 12: Peringatan & Asumsi Lengkap
        GardenSafetyWarningCard(notes: aiResult.safetyNotes),
        const SizedBox(height: 14),
        GardenSectionCard(
          title: 'Asumsi & Disclaimer Umum',
          icon: Icons.info_outline_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (aiResult.assumptions.isNotEmpty) ...[
                GardenBulletList(items: aiResult.assumptions),
                const SizedBox(height: 8),
              ],
              Text(
                aiResult.generalDisclaimer,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickMetric {
  final String label;
  final String value;

  const _QuickMetric(this.label, this.value);
}

class _MetricGrid extends StatelessWidget {
  final List<_QuickMetric> entries;

  const _MetricGrid({required this.entries});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 2.1,
      ),
      itemBuilder: (context, index) {
        final item = entries[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: SpaceColors.botanicalCream,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SpaceColors.forestGreen.withValues(alpha: 0.16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black54, fontSize: 10.5),
              ),
              const SizedBox(height: 3),
              Text(
                item.value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SpaceColors.forestGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
