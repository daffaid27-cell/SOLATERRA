// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solaspace/data/space_agronomy_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/models/space_site_condition.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_result_page.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/services/space_storage_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

/// Halaman formulir perencanaan kapasitas lahan SOLASPACE.
///
/// Seluruh evaluasi kebijakan agronomi berasal dari [SpaceAgronomyCatalog],
/// perhitungan kapasitas dan estimasi panen dijalankan oleh
/// [SpacePlannerService], dan hasil disimpan melalui [SpaceStorageService].
class SolaspacePlanFormPage extends StatefulWidget {
  final SpacePlannerService plannerService;
  final SpaceStorageService storageService;

  const SolaspacePlanFormPage({
    super.key,
    this.plannerService = const SpacePlannerService(),
    this.storageService = const SpaceStorageService(),
  });

  @override
  State<SolaspacePlanFormPage> createState() => _SolaspacePlanFormPageState();
}

class _SolaspacePlanFormPageState extends State<SolaspacePlanFormPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _lengthMetersController = TextEditingController();
  final TextEditingController _widthMetersController = TextEditingController();
  final TextEditingController _edgeMarginController =
      TextEditingController(text: '0');
  final TextEditingController _accessPathController =
      TextEditingController(text: '0');
  final TextEditingController _noteController = TextEditingController();

  // Parameter geometris kontekstual (kosong = gunakan studi katalog jika ada;
  // tidak pernah diisi default agronomi tanpa dasar).
  final TextEditingController _rowSpacingController = TextEditingController();
  final TextEditingController _plantSpacingController = TextEditingController();
  final TextEditingController _bedWidthController = TextEditingController();
  final TextEditingController _furrowWidthController = TextEditingController();
  final TextEditingController _rowsPerBedController = TextEditingController();
  final TextEditingController _bedEdgeMarginController = TextEditingController();
  final TextEditingController _containerLengthController =
      TextEditingController();
  final TextEditingController _containerWidthController =
      TextEditingController();
  final TextEditingController _columnGapController = TextEditingController();
  final TextEditingController _rowGapController = TextEditingController();
  final TextEditingController _gapBetweenContainersController =
      TextEditingController();
  final TextEditingController _plantsPerContainerController =
      TextEditingController();

  SpaceCropId _selectedCrop = SpaceCropId.cabaiMerahBesar;
  SpaceCultivationMethod _selectedMethod = SpaceCultivationMethod.bedengan;
  SpaceGrowingEnvironment _selectedEnvironment =
      SpaceGrowingEnvironment.openField;
  SpaceBedOrientation _bedOrientation = SpaceBedOrientation.alongLength;
  bool _includeOuterFurrows = false;
  SpaceLocationType? _selectedLocationType;
  SpaceLightCondition? _selectedLightCondition;
  SpacePowerAvailability? _selectedPowerAvailability;
  SpaceWaterAvailability? _selectedWaterAvailability;

  bool _useManualMode = false;
  String? _selectedSpecId;
  bool _isSubmitting = false;
  List<String> _formErrors = const [];

  @override
  void initState() {
    super.initState();
    _syncSpecSelection();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _lengthMetersController.dispose();
    _widthMetersController.dispose();
    _edgeMarginController.dispose();
    _accessPathController.dispose();
    _noteController.dispose();
    _rowSpacingController.dispose();
    _plantSpacingController.dispose();
    _bedWidthController.dispose();
    _furrowWidthController.dispose();
    _rowsPerBedController.dispose();
    _bedEdgeMarginController.dispose();
    _containerLengthController.dispose();
    _containerWidthController.dispose();
    _columnGapController.dispose();
    _rowGapController.dispose();
    _gapBetweenContainersController.dispose();
    _plantsPerContainerController.dispose();
    super.dispose();
  }

  SpaceGrowingEnvironment? get _effectiveEnvironment =>
      _selectedEnvironment == SpaceGrowingEnvironment.unspecified
          ? null
          : _selectedEnvironment;

  SpaceMethodPolicyResult get _currentPolicy =>
      SpaceAgronomyCatalog.evaluateMethodPolicy(
        _selectedCrop,
        _selectedMethod,
        environment: _effectiveEnvironment,
      );

  List<SpaceCropSpec> get _matchingSpecs =>
      SpaceAgronomyCatalog.findRecommendedSpecs(
        _selectedCrop,
        _selectedMethod,
        environment: _effectiveEnvironment,
      );

  List<SpaceCultivationMethod> get _recommendedMethods =>
      SpaceAgronomyCatalog.recommendedMethodsForCrop(
        _selectedCrop,
        environment: _effectiveEnvironment,
      );

  List<SpaceGrowingEnvironment> get _availableCatalogEnvironments =>
      SpaceAgronomyCatalog.availableEnvironments(
        _selectedCrop,
        _selectedMethod,
      );

  SpaceCropSpec? get _activeSpec {
    if (_useManualMode || _selectedSpecId == null) return null;
    for (final spec in _matchingSpecs) {
      if (spec.id == _selectedSpecId) return spec;
    }
    return null;
  }

  bool get _requiresPaprikaOrStudyManualGaps {
    final spec = _activeSpec;
    if (spec == null) return false;
    return spec.containerLengthCm != null &&
        spec.containerWidthCm != null &&
        spec.columnGapCm == null &&
        spec.rowGapCm == null &&
        (spec.rowSpacingCm != null || spec.plantSpacingCm != null);
  }

  void _syncSpecSelection() {
    final specs = _matchingSpecs;
    if (specs.isEmpty) {
      _selectedSpecId = null;
      _useManualMode = true;
      return;
    }
    if (!_useManualMode) {
      final stillExists = specs.any((spec) => spec.id == _selectedSpecId);
      if (!stillExists) {
        _selectedSpecId = specs.first.id;
      }
    }
  }

  void _clearGeometricInputs() {
    _rowSpacingController.clear();
    _plantSpacingController.clear();
    _bedWidthController.clear();
    _furrowWidthController.clear();
    _rowsPerBedController.clear();
    _bedEdgeMarginController.clear();
    _containerLengthController.clear();
    _containerWidthController.clear();
    _columnGapController.clear();
    _rowGapController.clear();
    _gapBetweenContainersController.clear();
    _plantsPerContainerController.clear();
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

  int? _parseOptionalInt(
    TextEditingController controller,
    String label,
    List<String> errors,
  ) {
    final raw = controller.text.trim();
    if (raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    if (parsed == null) {
      errors.add('$label harus berupa bilangan bulat yang valid.');
      return null;
    }
    return parsed;
  }

  Future<void> _submitPlan() async {
    if (_isSubmitting) return;

    final errors = <String>[];
    final policy = _currentPolicy;

    // 1. Evaluasi kebijakan agronomi sebelum lanjut ke perhitungan.
    if (policy.isNotRecommended) {
      setState(() {
        _formErrors = [policy.reason];
      });
      return;
    }

    if (policy.requiresSpecificEnvironment) {
      final envNames =
          policy.requiredEnvironments.map((e) => e.displayName).join(' / ');
      setState(() {
        _formErrors = [
          '${policy.reason} Pilih lingkungan tumbuh yang sesuai terlebih dahulu '
              '($envNames) sebelum melanjutkan.',
        ];
      });
      return;
    }

    // 2. Validasi dimensi lahan (meter -> cm).
    final lengthM =
        _parseOptionalDouble(_lengthMetersController, 'Panjang lahan (m)', errors);
    final widthM =
        _parseOptionalDouble(_widthMetersController, 'Lebar lahan (m)', errors);
    if (lengthM == null || lengthM <= 0) {
      errors.add('Panjang lahan (meter) wajib diisi dengan angka lebih dari 0.');
    }
    if (widthM == null || widthM <= 0) {
      errors.add('Lebar lahan (meter) wajib diisi dengan angka lebih dari 0.');
    }

    final edgeMarginCm =
        _parseOptionalDouble(_edgeMarginController, 'Margin tepi (cm)', errors) ??
            0.0;
    final accessPathCm =
        _parseOptionalDouble(_accessPathController, 'Jalur akses (cm)', errors) ??
            0.0;

    // 3. Parse parameter geometris kontekstual.
    final rowSpacingCm =
        _parseOptionalDouble(_rowSpacingController, 'Jarak antarbaris (cm)', errors);
    final plantSpacingCm = _parseOptionalDouble(
      _plantSpacingController,
      'Jarak tanam dalam baris (cm)',
      errors,
    );
    final bedWidthCm =
        _parseOptionalDouble(_bedWidthController, 'Lebar bedengan (cm)', errors);
    final furrowWidthCm = _parseOptionalDouble(
      _furrowWidthController,
      'Lebar parit antarbedengan (cm)',
      errors,
    );
    final rowsPerBed =
        _parseOptionalInt(_rowsPerBedController, 'Jumlah baris per bedengan', errors);
    final bedEdgeMarginCm = _parseOptionalDouble(
      _bedEdgeMarginController,
      'Margin tepi dalam bedengan (cm)',
      errors,
    );
    final containerLengthCm = _parseOptionalDouble(
      _containerLengthController,
      'Panjang/diameter alas wadah (cm)',
      errors,
    );
    final containerWidthCm = _parseOptionalDouble(
      _containerWidthController,
      'Lebar/diameter alas wadah (cm)',
      errors,
    );
    final columnGapCm = _parseOptionalDouble(
      _columnGapController,
      'Celah antarwadah dalam baris (cm)',
      errors,
    );
    final rowGapCm = _parseOptionalDouble(
      _rowGapController,
      'Celah antarwadah antarbaris (cm)',
      errors,
    );
    final gapBetweenContainersCm = _parseOptionalDouble(
      _gapBetweenContainersController,
      'Celah antarwadah seragam (cm)',
      errors,
    );
    final plantsPerContainer = _parseOptionalInt(
      _plantsPerContainerController,
      'Jumlah tanaman per wadah',
      errors,
    );

    if (errors.isNotEmpty) {
      setState(() {
        _formErrors = errors;
      });
      return;
    }

    final resolvedTitle = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : '${_selectedCrop.displayName} — ${_selectedMethod.displayName}';

    final siteCondition = SpaceSiteCondition(
      locationType: _selectedLocationType,
      lightCondition: _selectedLightCondition,
      powerAvailability: _selectedPowerAvailability,
      waterAvailability: _selectedWaterAvailability,
    );

    final request = SpacePlanRequest(
      title: resolvedTitle,
      cropId: _selectedCrop,
      method: _selectedMethod,
      dimensions: SpaceDimensions(
        lengthCm: lengthM! * 100.0,
        widthCm: widthM! * 100.0,
      ),
      note: _noteController.text.trim(),
      specId: _useManualMode ? null : _selectedSpecId,
      environment: _effectiveEnvironment,
      edgeMarginCm: edgeMarginCm,
      accessPathWidthCm: accessPathCm,
      rowSpacingCm: rowSpacingCm,
      plantSpacingCm: plantSpacingCm,
      containerLengthCm: containerLengthCm,
      containerWidthCm: containerWidthCm,
      gapBetweenContainersCm: gapBetweenContainersCm,
      columnGapCm: columnGapCm,
      rowGapCm: rowGapCm,
      plantsPerContainer: plantsPerContainer,
      bedWidthCm: bedWidthCm,
      furrowWidthCm: furrowWidthCm,
      rowsPerBed: rowsPerBed,
      bedEdgeMarginCm: bedEdgeMarginCm,
      bedOrientation: _bedOrientation,
      includeOuterFurrows: _includeOuterFurrows,
      siteCondition: siteCondition.isNotEmpty ? siteCondition : null,
    );

    setState(() {
      _isSubmitting = true;
      _formErrors = const [];
    });

    try {
      final record = widget.plannerService.createPlanRecord(request);
      await widget.storageService.upsertRecord(record);
      await const CultivationContextService().setActivePlan(
        cropId: record.cropId,
        planId: record.id,
        planTitle: record.title,
      );

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SolaspaceResultPage(record: record),
        ),
      );
    } on SpaceValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formErrors = e.errors;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formErrors = ['Gagal memproses rencana budidaya: $e'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = _currentPolicy;
    final matchingSpecs = _matchingSpecs;
    final activeSpec = _activeSpec;

    return Scaffold(
      backgroundColor: SpaceColors.botanicalCream,
      appBar: AppBar(
        backgroundColor: SpaceColors.botanicalCream,
        foregroundColor: SpaceColors.forestGreen,
        title: const Text(
          'Buat Rencana SOLASPACE',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _buildCard(
            title: '1. Identitas & Dimensi Lahan',
            subtitle:
                'Masukkan ukuran bidang lahan dalam meter. Margin tepi dan jalur '
                'akses diisi dalam sentimeter (opsional).',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('space_form_title_field'),
                  controller: _titleController,
                  decoration: _inputDecoration(
                    label: 'Judul Rencana (opsional)',
                    hint: 'Mis. Lahan Kentang Blok Utara',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('space_form_length_m_field'),
                        controller: _lengthMetersController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          label: 'Panjang Lahan (m) *',
                          hint: 'Mis. 4',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('space_form_width_m_field'),
                        controller: _widthMetersController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          label: 'Lebar Lahan (m) *',
                          hint: 'Mis. 2.8',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('space_form_edge_margin_field'),
                        controller: _edgeMarginController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          label: 'Margin Tepi (cm)',
                          hint: '0',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('space_form_access_path_field'),
                        controller: _accessPathController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          label: 'Jalur Akses (cm)',
                          hint: '0',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildCard(
            title: '2. Komoditas, Metode & Lingkungan',
            subtitle:
                'Sistem mengevaluasi kebijakan agronomi secara terpusat tanpa '
                'menyamakan rekomendasi dengan validasi.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Komoditas Solanaceae',
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<SpaceCropId>(
                  key: const Key('space_form_crop_dropdown'),
                  initialValue: _selectedCrop,
                  isExpanded: true,
                  decoration: _inputDecoration(label: 'Pilih Komoditas'),
                  items: SpaceAgronomyCatalog.availableCrops
                      .map(
                        (crop) => DropdownMenuItem<SpaceCropId>(
                          value: crop,
                          child: Text(crop.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null || value == _selectedCrop) return;
                    setState(() {
                      _selectedCrop = value;
                      _useManualMode = false;
                      _selectedSpecId = null;
                      _formErrors = const [];
                      _clearGeometricInputs();
                      _syncSpecSelection();
                    });
                  },
                ),
                const SizedBox(height: 14),
                const Text(
                  'Metode Budidaya',
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SpaceAgronomyCatalog.availableMethods.map((method) {
                    final isSelected = method == _selectedMethod;
                    final isRecommended = _recommendedMethods.contains(method);
                    return ChoiceChip(
                      key: Key('space_form_method_${method.name}'),
                      label: Text(
                        isRecommended
                            ? '${method.displayName} • Rekomendasi'
                            : method.displayName,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? Colors.white
                              : SpaceColors.forestGreen,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: SpaceColors.forestGreen,
                      backgroundColor: SpaceColors.botanicalCream,
                      onSelected: (_) {
                        if (method == _selectedMethod) return;
                        setState(() {
                          _selectedMethod = method;
                          _useManualMode = false;
                          _selectedSpecId = null;
                          _formErrors = const [];
                          _clearGeometricInputs();
                          _syncSpecSelection();
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Lingkungan Tumbuh',
                  style: TextStyle(
                    color: SpaceColors.forestGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<SpaceGrowingEnvironment>(
                  key: const Key('space_form_env_dropdown'),
                  initialValue: _selectedEnvironment,
                  isExpanded: true,
                  decoration: _inputDecoration(label: 'Pilih Lingkungan'),
                  items: SpaceGrowingEnvironment.values
                      .map(
                        (env) => DropdownMenuItem<SpaceGrowingEnvironment>(
                          value: env,
                          child: Text(env.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null || value == _selectedEnvironment) return;
                    setState(() {
                      _selectedEnvironment = value;
                      _useManualMode = false;
                      _selectedSpecId = null;
                      _formErrors = const [];
                      _syncSpecSelection();
                    });
                  },
                ),
                if (_availableCatalogEnvironments.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Lingkungan dengan data studi di katalog: '
                    '${_availableCatalogEnvironments.map((e) => e.displayName).join(', ')}.',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _buildPolicyFeedbackBanner(policy),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!policy.isNotRecommended)
            _buildCard(
              title: '3. Spesifikasi Agronomi & Parameter Tanam',
              subtitle: _useManualMode
                  ? 'Mode Input Manual Pengguna: parameter diisi langsung oleh '
                      'pengguna tanpa mencampur data studi katalog.'
                  : 'Pilih tepat satu studi katalog sebagai referensi. Kosongkan '
                      'kolom parameter yang sudah tersedia pada studi agar '
                      'menggunakan nilai studi.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        key: const Key('space_form_mode_catalog'),
                        label: Text(
                          'Studi Katalog (${matchingSpecs.length})',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: !_useManualMode
                                ? Colors.white
                                : SpaceColors.forestGreen,
                          ),
                        ),
                        selected: !_useManualMode,
                        selectedColor: SpaceColors.forestGreen,
                        backgroundColor: SpaceColors.botanicalCream,
                        onSelected: matchingSpecs.isEmpty
                            ? null
                            : (_) {
                                setState(() {
                                  _useManualMode = false;
                                  _selectedSpecId = matchingSpecs.first.id;
                                  _formErrors = const [];
                                });
                              },
                      ),
                      ChoiceChip(
                        key: const Key('space_form_mode_manual'),
                        label: Text(
                          'Mode Input Manual',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _useManualMode
                                ? Colors.white
                                : SpaceColors.eggplantPurple,
                          ),
                        ),
                        selected: _useManualMode,
                        selectedColor: SpaceColors.eggplantPurple,
                        backgroundColor: SpaceColors.botanicalCream,
                        onSelected: (_) {
                          setState(() {
                            _useManualMode = true;
                            _selectedSpecId = null;
                            _formErrors = const [];
                          });
                        },
                      ),
                    ],
                  ),
                  if (!_useManualMode && matchingSpecs.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ...matchingSpecs.map((spec) {
                      final isChosen = spec.id == _selectedSpecId;
                      final ctx = spec.studyContext;
                      final source =
                          spec.sources.isNotEmpty ? spec.sources.first : null;
                      final subtitleParts = <String>[
                        if (ctx?.variety != null) 'Var. ${ctx!.variety}',
                        if (ctx?.location != null) ctx!.location!,
                        if (source != null) '${source.authors} (${source.year})',
                      ];

                      return InkWell(
                        key: Key('space_form_spec_${spec.id}'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() {
                            _selectedSpecId = spec.id;
                            _formErrors = const [];
                          });
                        },
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isChosen
                                ? SpaceColors.infoBackground
                                : SpaceColors.botanicalCream,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isChosen
                                  ? SpaceColors.forestGreen
                                  : SpaceColors.forestGreen
                                      .withValues(alpha: 0.2),
                              width: isChosen ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isChosen
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    size: 18,
                                    color: SpaceColors.forestGreen,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      subtitleParts.isNotEmpty
                                          ? subtitleParts.join(' • ')
                                          : (spec.id ?? 'Spesifikasi Katalog'),
                                      style: const TextStyle(
                                        color: SpaceColors.forestGreen,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              SpaceValidationStatusBadge(
                                status: spec.overallStatus,
                                compact: true,
                              ),
                              if (spec.agronomicNote != null &&
                                  spec.agronomicNote!.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  spec.agronomicNote!,
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontSize: 11,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ] else ...[
                    const SizedBox(height: 10),
                    SpaceWarningBanner.yieldAssumptions(
                      title: 'Mode Input Manual Pengguna',
                      messages: const [
                        'Seluruh parameter geometris diisi langsung oleh pengguna '
                            'dan akan ditandai sebagai input manual (tanpa estimasi '
                            'hasil panen dari studi katalog).',
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buildMethodParameterFields(activeSpec),
                ],
              ),
            ),
          const SizedBox(height: 16),
          _buildSiteConditionCard(),
          const SizedBox(height: 16),
          _buildCard(
            title: '5. Catatan Tambahan',
            subtitle: 'Opsional — mis. musim tanam, target jadwal, atau catatan lapangan.',
            child: TextField(
              key: const Key('space_form_note_field'),
              controller: _noteController,
              maxLines: 2,
              decoration: _inputDecoration(
                label: 'Catatan Rencana',
                hint: 'Mis. Siklus awal musim kemarau',
              ),
            ),
          ),
          if (_formErrors.isNotEmpty) ...[
            const SizedBox(height: 16),
            SpaceWarningBanner.sharedAssetConflict(
              key: const Key('space_form_error_banner'),
              title: 'Periksa Input & Kebijakan Agronomi',
              messages: _formErrors,
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('space_form_submit_button'),
              onPressed: _isSubmitting ? null : _submitPlan,
              style: ElevatedButton.styleFrom(
                backgroundColor: SpaceColors.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.calculate_outlined),
              label: Text(
                _isSubmitting
                    ? 'Menghitung Kapasitas...'
                    : 'Hitung & Simpan Rencana',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyFeedbackBanner(SpaceMethodPolicyResult policy) {
    switch (policy.status) {
      case SpaceMethodPolicyStatus.recommended:
        return Container(
          key: const Key('space_form_policy_banner'),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SpaceColors.leafGreen.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SpaceColors.leafGreen),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: SpaceColors.forestGreen,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kebijakan Metode: ${policy.status.label}',
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      policy.reason,
                      style: const TextStyle(
                        color: SpaceColors.forestGreen,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case SpaceMethodPolicyStatus.requiresSpecificEnvironment:
        return SpaceWarningBanner.agronomic(
          key: const Key('space_form_policy_banner'),
          title: 'Kebijakan Metode: ${policy.status.label}',
          messages: [policy.reason],
        );
      case SpaceMethodPolicyStatus.insufficientData:
        return SpaceWarningBanner.yieldAssumptions(
          key: const Key('space_form_policy_banner'),
          title: 'Kebijakan Metode: ${policy.status.label}',
          messages: [policy.reason],
        );
      case SpaceMethodPolicyStatus.notRecommended:
        return SpaceWarningBanner.sharedAssetConflict(
          key: const Key('space_form_policy_banner'),
          title: 'Kebijakan Metode: ${policy.status.label}',
          messages: [policy.reason],
        );
    }
  }

  Widget _buildMethodParameterFields(SpaceCropSpec? spec) {
    if (_selectedMethod == SpaceCultivationMethod.rakVertical) {
      return SpaceWarningBanner.agronomic(
        title: 'Metode Rak / Vertical Garden',
        messages: const [
          'Metode Rak / Vertical Garden belum memiliki parameter agronomi '
              'tervalidasi sehingga perhitungan otomatis belum diaktifkan.',
        ],
      );
    }

    if (_selectedMethod == SpaceCultivationMethod.bedengan) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_form_bed_width_field'),
                  controller: _bedWidthController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: spec?.bedWidthCm == null
                        ? 'Lebar Bedengan (cm) *'
                        : 'Lebar Bedengan (cm)',
                    hint: spec?.bedWidthCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.bedWidthCm)} cm'
                        : 'Wajib diisi manual',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_form_furrow_width_field'),
                  controller: _furrowWidthController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: spec?.furrowWidthCm == null
                        ? 'Lebar Parit (cm) *'
                        : 'Lebar Parit (cm)',
                    hint: spec?.furrowWidthCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.furrowWidthCm)} cm'
                        : 'Wajib diisi manual',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_form_row_spacing_field'),
                  controller: _rowSpacingController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: spec?.rowSpacingCm == null
                        ? 'Jarak Antarbaris (cm) *'
                        : 'Jarak Antarbaris (cm)',
                    hint: spec?.rowSpacingCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.rowSpacingCm)} cm'
                        : 'Wajib diisi manual',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_form_plant_spacing_field'),
                  controller: _plantSpacingController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: spec?.plantSpacingCm == null
                        ? 'Jarak Dalam Baris (cm) *'
                        : 'Jarak Dalam Baris (cm)',
                    hint: spec?.plantSpacingCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.plantSpacingCm)} cm'
                        : 'Wajib diisi manual',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_form_rows_per_bed_field'),
                  controller: _rowsPerBedController,
                  keyboardType: TextInputType.number,
                  decoration: _inputDecoration(
                    label: 'Baris/Bedengan (opsional)',
                    hint: spec?.rowsPerBed != null
                        ? 'Studi: ${spec!.rowsPerBed} baris'
                        : 'Otomatis dari lebar',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_form_bed_edge_margin_field'),
                  controller: _bedEdgeMarginController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Tepi Bedengan (cm)',
                    hint: spec?.bedEdgeMarginCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.bedEdgeMarginCm)} cm'
                        : '0',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<SpaceBedOrientation>(
            key: const Key('space_form_bed_orientation_dropdown'),
            initialValue: _bedOrientation,
            isExpanded: true,
            decoration: _inputDecoration(label: 'Orientasi Bedengan'),
            items: SpaceBedOrientation.values
                .map(
                  (o) => DropdownMenuItem<SpaceBedOrientation>(
                    value: o,
                    child: Text(o.displayName),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _bedOrientation = value;
              });
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Sertakan parit drainase di tepi luar blok bedengan',
                  style: TextStyle(
                    fontSize: 12,
                    color: SpaceColors.forestGreen,
                  ),
                ),
              ),
              Switch(
                key: const Key('space_form_outer_furrows_switch'),
                activeThumbColor: SpaceColors.forestGreen,
                value: _includeOuterFurrows,
                onChanged: (val) {
                  setState(() {
                    _includeOuterFurrows = val;
                  });
                },
              ),
            ],
          ),
        ],
      );
    }

    // Polybag atau Greenhouse / Naungan (Substrat)
    final needsGaps = _requiresPaprikaOrStudyManualGaps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (needsGaps) ...[
          SpaceWarningBanner.agronomic(
            title: 'Parameter Celah Khusus Studi',
            messages: [
              'Studi "${spec!.id}" melaporkan referensi jarak antarwadah '
                  '${spec.plantSpacingCm != null ? '${SpaceUiFormatters.formatDecimal(spec.plantSpacingCm)} cm' : '?'} × '
                  '${spec.rowSpacingCm != null ? '${SpaceUiFormatters.formatDecimal(spec.rowSpacingCm)} cm' : '?'} '
                  'tanpa celah bersih. Isi manual Celah Dalam Baris (columnGapCm) '
                  'dan Celah Antarbaris (rowGapCm).',
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('space_form_container_length_field'),
                controller: _containerLengthController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  label: 'Panjang/Ø Wadah (cm)',
                  hint: spec?.containerLengthCm != null
                      ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.containerLengthCm)} cm'
                      : 'Alas wadah terisi',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('space_form_container_width_field'),
                controller: _containerWidthController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  label: 'Lebar/Ø Wadah (cm)',
                  hint: spec?.containerWidthCm != null
                      ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.containerWidthCm)} cm'
                      : 'Alas wadah terisi',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('space_form_column_gap_field'),
                controller: _columnGapController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  label: needsGaps
                      ? 'Celah Dalam Baris (cm) *'
                      : 'Celah Dalam Baris (cm)',
                  hint: spec?.columnGapCm != null
                      ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.columnGapCm)} cm'
                      : (needsGaps ? 'Wajib diisi manual' : 'Opsional'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('space_form_row_gap_field'),
                controller: _rowGapController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  label: needsGaps
                      ? 'Celah Antarbaris (cm) *'
                      : 'Celah Antarbaris (cm)',
                  hint: spec?.rowGapCm != null
                      ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.rowGapCm)} cm'
                      : (needsGaps ? 'Wajib diisi manual' : 'Opsional'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('space_form_gap_between_field'),
                controller: _gapBetweenContainersController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  label: 'Celah Seragam (cm)',
                  hint: 'Fallback jika celah 2 sumbu kosong',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('space_form_plants_per_container_field'),
                controller: _plantsPerContainerController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration(
                  label: 'Tanaman / Wadah',
                  hint: spec?.plantsPerContainer != null
                      ? 'Studi: ${spec!.plantsPerContainer} tanaman'
                      : 'Default 1',
                ),
              ),
            ),
          ],
        ),
        if (spec?.containerLengthCm == null || _useManualMode) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('space_form_row_spacing_field'),
                  controller: _rowSpacingController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Jarak Antarbaris (cm)',
                    hint: spec?.rowSpacingCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.rowSpacingCm)} cm'
                        : 'Alternatif non-wadah',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('space_form_plant_spacing_field'),
                  controller: _plantSpacingController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Jarak Dalam Baris (cm)',
                    hint: spec?.plantSpacingCm != null
                        ? 'Studi: ${SpaceUiFormatters.formatDecimal(spec!.plantSpacingCm)} cm'
                        : 'Alternatif non-wadah',
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSiteConditionCard() {
    return _buildCard(
      title: '4. Kondisi Lokasi & Utilitas (Opsional)',
      subtitle:
          'Catat jenis lokasi, pencahayaan, listrik, dan sumber air secara manual '
          'sebagai referensi teknis rencana. Tidak mengubah perhitungan kapasitas '
          'maupun estimasi panen deterministik.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Jenis Lokasi',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpaceLocationType.values.map((loc) {
              final selected = loc == _selectedLocationType;
              return ChoiceChip(
                key: Key('space_form_location_${loc.name}'),
                label: Text(
                  loc.displayName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? Colors.white : SpaceColors.forestGreen,
                  ),
                ),
                selected: selected,
                selectedColor: SpaceColors.forestGreen,
                backgroundColor: SpaceColors.botanicalCream,
                onSelected: (checked) => setState(
                  () => _selectedLocationType = checked ? loc : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Kondisi Pencahayaan',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpaceLightCondition.values.map((item) {
              final selected = item == _selectedLightCondition;
              return ChoiceChip(
                key: Key('space_form_light_${item.name}'),
                label: Text(
                  item.displayName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? Colors.white : SpaceColors.forestGreen,
                  ),
                ),
                selected: selected,
                selectedColor: SpaceColors.forestGreen,
                backgroundColor: SpaceColors.botanicalCream,
                onSelected: (checked) => setState(
                  () => _selectedLightCondition = checked ? item : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Ketersediaan Listrik',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpacePowerAvailability.values.map((item) {
              final selected = item == _selectedPowerAvailability;
              return ChoiceChip(
                key: Key('space_form_power_${item.name}'),
                label: Text(
                  item.displayName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? Colors.white : SpaceColors.forestGreen,
                  ),
                ),
                selected: selected,
                selectedColor: SpaceColors.forestGreen,
                backgroundColor: SpaceColors.botanicalCream,
                onSelected: (checked) => setState(
                  () => _selectedPowerAvailability = checked ? item : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Sumber Air',
            style: TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpaceWaterAvailability.values.map((item) {
              final selected = item == _selectedWaterAvailability;
              return ChoiceChip(
                key: Key('space_form_water_${item.name}'),
                label: Text(
                  item.displayName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? Colors.white : SpaceColors.forestGreen,
                  ),
                ),
                selected: selected,
                selectedColor: SpaceColors.forestGreen,
                backgroundColor: SpaceColors.botanicalCream,
                onSelected: (checked) => setState(
                  () => _selectedWaterAvailability = checked ? item : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required String subtitle,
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
          Text(
            title,
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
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
      labelStyle: const TextStyle(fontSize: 12),
      hintStyle: const TextStyle(fontSize: 11.5, color: Colors.black38),
      filled: true,
      fillColor: SpaceColors.botanicalCream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SpaceColors.forestGreen.withValues(alpha: 0.25),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SpaceColors.forestGreen.withValues(alpha: 0.22),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: SpaceColors.forestGreen,
          width: 1.4,
        ),
      ),
    );
  }
}
