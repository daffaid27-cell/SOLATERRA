import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/services/climate_controller.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_alert_section.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_history_section.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_insight_section.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_location_card.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_weather_card.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Halaman utama fitur SOLACLIMATE: Cuaca, Weather Alert, Crop Impact Analysis,
/// Smart Farming Recommendation, dan Weather History.
class SolaclimatePage extends StatefulWidget {
  final ClimateController? controller;
  final DateTime Function()? clock;

  const SolaclimatePage({super.key, this.controller, this.clock});

  @override
  State<SolaclimatePage> createState() => _SolaclimatePageState();
}

class _SolaclimatePageState extends State<SolaclimatePage>
    with WidgetsBindingObserver {
  late final ClimateController _controller;
  late final bool _ownsController;
  bool _pendingSettingsCheck = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ClimateController(clock: widget.clock);
    _controller.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingSettingsCheck) {
      _pendingSettingsCheck = false;
      _controller.recheckLocationAfterSettings();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _openLocationSettings() async {
    _pendingSettingsCheck = true;
    await _controller.openLocationSettings();
  }

  Future<void> _openAppSettings() async {
    _pendingSettingsCheck = true;
    await _controller.openAppSettings();
  }

  Future<void> _showManualLocationPicker() async {
    final selected = await showModalBottomSheet<ManualLocationOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ManualLocationPickerSheet(
        onSearch: _controller.searchManualLocations,
        activeManualId: _controller.preferences.manualLocation?.id,
      ),
    );
    if (selected != null && mounted) {
      await _controller.selectManualLocation(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solaclimate);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SOLACLIMATE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const Text(
                      'Asisten Informasi Iklim Budidaya',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottom: TabBar(
            labelColor: palette.primary,
            unselectedLabelColor: Colors.black54,
            indicatorColor: palette.primary,
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            tabs: const [
              Tab(text: 'Cuaca & Alert'),
              Tab(text: 'Analisis & Saran'),
              Tab(text: 'Riwayat'),
            ],
          ),
        ),
        body: SolaterraGlassBackground(
          palette: palette,
          child: SafeArea(
            child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final currentInsights = _controller.insights;
            return TabBarView(
              children: [
                // Tab 1: Lokasi, Cuaca Aktual, Weather Alert, dan Prakiraan
                RefreshIndicator(
                  color: ClimateUiTokens.forestGreen,
                  onRefresh: _controller.refreshWeather,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      ClimateLocationCard(
                        activeMode: _controller.activeMode,
                        permissionStatus: _controller.permissionStatus,
                        activeLocation: _controller.activeLocation,
                        isLoadingLocation:
                            _controller.isInitializing ||
                            _controller.isLoadingLocation,
                        shouldShowPermissionRationale:
                            _controller.shouldShowPermissionRationale,
                        locationError: _controller.locationError,
                        onAllowPermission:
                            _controller.confirmAndRequestAutoLocation,
                        onDismissRationale:
                            _controller.dismissPermissionRationale,
                        onOpenManualPicker: _showManualLocationPicker,
                        onSwitchToDeviceLocation:
                            _controller.switchToDeviceLocation,
                        onOpenLocationSettings: _openLocationSettings,
                        onOpenAppSettings: _openAppSettings,
                      ),
                      const SizedBox(height: 12),
                      _buildManualObservationCard(),
                      const SizedBox(height: 16),
                      ClimateAlertSection(
                        insights: currentInsights,
                        onRefreshWeather: _controller.refreshWeather,
                      ),
                      const SizedBox(height: 16),
                      ClimateWeatherSection(
                        weather: _controller.weatherData,
                        isLoading: _controller.isLoadingWeather,
                        isExpired: _controller.isWeatherExpired,
                        errorMessage: _controller.weatherError,
                        onRefresh: _controller.refreshWeather,
                        clock: widget.clock,
                      ),
                    ],
                  ),
                ),

                // Tab 2: Pemilihan Komoditas, Crop Impact Analysis, dan Smart Farming Recommendation
                RefreshIndicator(
                  color: ClimateUiTokens.forestGreen,
                  onRefresh: _controller.refreshWeather,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      ClimateInsightSection(
                        selectedCrop: _controller.selectedCrop,
                        onSelectCrop: _controller.selectCrop,
                        insights: currentInsights,
                        onRefreshWeather: _controller.refreshWeather,
                      ),
                    ],
                  ),
                ),

                // Tab 3: Weather History
                RefreshIndicator(
                  color: ClimateUiTokens.forestGreen,
                  onRefresh: _controller.refreshWeather,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      ClimateHistorySection(
                        entries: _controller.historyEntries,
                        selectedEntry: _controller.selectedHistoryEntry,
                        delta: _controller.selectedHistoryDelta,
                        onSelectDateKey: _controller.selectHistoryDateKey,
                        weatherError: _controller.weatherError,
                        onRefreshWeather: _controller.refreshWeather,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        ),
        ),
      ),
    );
  }

  Widget _buildManualObservationCard() {
    final weather = _controller.weatherData;
    final isManualData = weather?.dataSource == 'Input Manual Pengguna';
    final sourceLabel = weather == null
        ? 'Belum ada data cuaca'
        : isManualData
        ? 'Sumber: Input Manual Pengguna • Rekomendasi Berbasis Aturan'
        : 'Sumber: ${weather.dataSource} • Rekomendasi Berbasis Aturan';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ClimateUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.tune_rounded,
                size: 18,
                color: ClimateUiTokens.forestGreen,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pengamatan Lingkungan Manual',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: ClimateUiTokens.forestGreen,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('solaclimate_open_manual_observation_btn'),
                onPressed: _showManualObservationSheet,
                icon: const Icon(Icons.edit_note_rounded, size: 17),
                label: const Text('Input Manual'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ClimateUiTokens.forestGreen,
                  side: const BorderSide(color: ClimateUiTokens.forestGreen),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            sourceLabel,
            key: const Key('solaclimate_data_source_label'),
            style: const TextStyle(fontSize: 11.5, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Future<void> _showManualObservationSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ClimateUiTokens.botanicalCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ManualWeatherObservationSheet(
        initialLocation: _controller.activeLocation?.displayName ?? '',
        initialCrop: _controller.selectedCrop,
        onSave: ({
          required String locationLabel,
          required SpaceCropId cropId,
          required double temperatureC,
          required int humidityPercent,
          required double rainfallMm,
          required double windSpeedKmh,
        }) async {
          await _controller.saveManualObservation(
            locationLabel: locationLabel,
            cropId: cropId,
            temperatureC: temperatureC,
            humidityPercent: humidityPercent,
            rainfallMm: rainfallMm,
            windSpeedKmh: windSpeedKmh,
          );
        },
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pengamatan manual disimpan & dianalisis berbasis aturan.',
          ),
          backgroundColor: ClimateUiTokens.forestGreen,
        ),
      );
    }
  }
}

class _ManualLocationPickerSheet extends StatefulWidget {
  final Future<List<ManualLocationOption>> Function(String query) onSearch;
  final String? activeManualId;

  const _ManualLocationPickerSheet({
    required this.onSearch,
    this.activeManualId,
  });

  @override
  State<_ManualLocationPickerSheet> createState() =>
      _ManualLocationPickerSheetState();
}

class _ManualLocationPickerSheetState
    extends State<_ManualLocationPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<ManualLocationOption> _results = const [];
  bool _isSearching = true;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (mounted) {
      setState(() {});
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(value);
    });
  }

  Future<void> _runSearch(String query) async {
    final token = ++_searchToken;
    if (!mounted) return;
    setState(() => _isSearching = true);
    try {
      final items = await widget.onSearch(query);
      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = items;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = const [];
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: ClimateUiTokens.botanicalCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Pilih Lokasi Manual',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Cari nama kota atau kabupaten di Indonesia.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('solaclimate_manual_location_search_field'),
            controller: _searchController,
            onChanged: _onQueryChanged,
            onSubmitted: (value) {
              _debounce?.cancel();
              _runSearch(value);
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Contoh: Bandung, Lembang, Malang, Dieng...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _debounce?.cancel();
                        _searchController.clear();
                        _runSearch('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isSearching
                ? const Center(
                    child: CircularProgressIndicator(
                      color: ClimateUiTokens.forestGreen,
                    ),
                  )
                : _results.isEmpty
                ? const Center(
                    child: Text(
                      'Lokasi tidak ditemukan. Coba kata kunci kota atau kabupaten lain.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  )
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final option = _results[index];
                      final isSelected = option.id == widget.activeManualId;
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: isSelected
                                ? const BorderSide(
                                    color: ClimateUiTokens.forestGreen,
                                    width: 1.5,
                                  )
                                : BorderSide.none,
                          ),
                          leading: Icon(
                            Icons.location_on_outlined,
                            color: isSelected
                                ? ClimateUiTokens.forestGreen
                                : Colors.black54,
                          ),
                          title: Text(
                            option.cityOrRegency,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: ClimateUiTokens.forestGreen,
                            ),
                          ),
                          subtitle: Text(
                            option.province.isNotEmpty
                                ? '${option.province}, ${option.country}'
                                : option.country,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle,
                                  color: ClimateUiTokens.forestGreen,
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).pop(option),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Lembar input pengamatan lingkungan manual SOLACLIMATE dengan validasi ketat.
class _ManualWeatherObservationSheet extends StatefulWidget {
  final String initialLocation;
  final SpaceCropId initialCrop;
  final Future<void> Function({
    required String locationLabel,
    required SpaceCropId cropId,
    required double temperatureC,
    required int humidityPercent,
    required double rainfallMm,
    required double windSpeedKmh,
  })
  onSave;

  const _ManualWeatherObservationSheet({
    required this.initialLocation,
    required this.initialCrop,
    required this.onSave,
  });

  @override
  State<_ManualWeatherObservationSheet> createState() =>
      _ManualWeatherObservationSheetState();
}

class _ManualWeatherObservationSheetState
    extends State<_ManualWeatherObservationSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _locationCtrl;
  final _tempCtrl = TextEditingController();
  final _humidityCtrl = TextEditingController();
  final _rainCtrl = TextEditingController();
  final _windCtrl = TextEditingController();
  late SpaceCropId _selectedCrop;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _locationCtrl = TextEditingController(text: widget.initialLocation);
    _selectedCrop = widget.initialCrop;
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _tempCtrl.dispose();
    _humidityCtrl.dispose();
    _rainCtrl.dispose();
    _windCtrl.dispose();
    super.dispose();
  }

  double? _parseDouble(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));

  Future<void> _submit() async {
    if (_isSaving) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await widget.onSave(
        locationLabel: _locationCtrl.text.trim(),
        cropId: _selectedCrop,
        temperatureC: _parseDouble(_tempCtrl.text)!,
        humidityPercent: int.parse(_humidityCtrl.text.trim()),
        rainfallMm: _parseDouble(_rainCtrl.text)!,
        windSpeedKmh: _parseDouble(_windCtrl.text)!,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = e is FormatException
            ? e.message
            : 'Gagal menyimpan pengamatan manual.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Input Pengamatan Lingkungan Manual',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: ClimateUiTokens.forestGreen,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Isi hasil ukur lapangan Anda. Data ini ditandai sebagai Input Manual Pengguna dan dianalisis menggunakan aturan agronomi SOLACLIMATE.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('solaclimate_manual_location_field'),
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: 'Lokasi Pengamatan *',
                  hintText: 'Contoh: Lembang, Bandung Barat',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Lokasi pengamatan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<SpaceCropId>(
                key: const Key('solaclimate_manual_crop_dropdown'),
                initialValue: _selectedCrop,
                decoration: InputDecoration(
                  labelText: 'Komoditas Utama *',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                items: SpaceCropId.values
                    .map(
                      (c) => DropdownMenuItem<SpaceCropId>(
                        value: c,
                        child: Text(c.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedCrop = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('solaclimate_manual_temp_field'),
                      controller: _tempCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Suhu (°C) *',
                        hintText: '28',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final val = _parseDouble(v ?? '');
                        if (val == null) return 'Wajib angka';
                        if (val < 0 || val > 55) return '0–55 °C';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const Key('solaclimate_manual_humidity_field'),
                      controller: _humidityCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Kelembapan (%) *',
                        hintText: '78',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final val = int.tryParse((v ?? '').trim());
                        if (val == null) return 'Wajib bulat';
                        if (val < 10 || val > 100) return '10–100%';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('solaclimate_manual_rain_field'),
                      controller: _rainCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Hujan (mm/jam) *',
                        hintText: '2.5',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final val = _parseDouble(v ?? '');
                        if (val == null) return 'Wajib angka';
                        if (val < 0 || val > 300) return '0–300 mm';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const Key('solaclimate_manual_wind_field'),
                      controller: _windCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Angin (km/jam) *',
                        hintText: '12',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final val = _parseDouble(v ?? '');
                        if (val == null) return 'Wajib angka';
                        if (val < 0 || val > 150) return '0–150 km/j';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB71C1C),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('solaclimate_manual_cancel_btn'),
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const Key('solaclimate_manual_save_btn'),
                      onPressed: _isSaving ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: ClimateUiTokens.forestGreen,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan & Analisis'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
