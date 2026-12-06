import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_insight_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_location_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Mengelola state lokasi, izin GPS, cuaca aktual, pemilihan komoditas,
/// Agriculture Insight, dan Weather History SOLACLIMATE.
class ClimateController extends ChangeNotifier {
  static const String _selectedCropPrefsKey = 'solaclimate_selected_crop';

  final ClimateLocationService _locationService;
  final ClimateWeatherService _weatherService;
  final ClimateInsightService _insightService;
  final ClimateHistoryService _historyService;
  final Future<SharedPreferences> Function() _prefsProvider;
  final DateTime Function() _clock;

  ClimateLocationPreferences _preferences = const ClimateLocationPreferences();
  ClimatePermissionStatus _permissionStatus = ClimatePermissionStatus.unknown;
  ResolvedClimateLocation? _activeLocation;
  WeatherData? _weatherData;
  SpaceCropId _selectedCrop = SpaceCropId.cabaiMerahBesar;
  List<WeatherHistoryEntry> _historyEntries = const [];
  String? _selectedHistoryDateKey;

  bool _isInitializing = true;
  bool _isLoadingLocation = false;
  bool _isLoadingWeather = false;
  bool _shouldShowPermissionRationale = false;
  bool _isDisposed = false;
  int _requestToken = 0;
  String? _locationError;
  String? _weatherError;

  ClimateController({
    ClimateLocationService? locationService,
    ClimateWeatherService? weatherService,
    ClimateInsightService? insightService,
    ClimateHistoryService? historyService,
    Future<SharedPreferences> Function()? prefsProvider,
    DateTime Function()? clock,
  }) : _locationService = locationService ?? ClimateLocationService(),
       _weatherService = weatherService ?? ClimateWeatherService(),
       _insightService = insightService ?? const ClimateInsightService(),
       _historyService =
           historyService ??
           ClimateHistoryService(prefsProvider: prefsProvider),
       _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  ClimateLocationMode get activeMode => _preferences.mode;
  ClimateLocationPreferences get preferences => _preferences;
  ClimatePermissionStatus get permissionStatus => _permissionStatus;
  ResolvedClimateLocation? get activeLocation => _activeLocation;
  WeatherData? get weatherData => _weatherData;
  SpaceCropId get selectedCrop => _selectedCrop;
  List<WeatherHistoryEntry> get historyEntries => _historyEntries;

  WeatherHistoryEntry? get selectedHistoryEntry {
    if (_historyEntries.isEmpty) return null;
    if (_selectedHistoryDateKey != null) {
      for (final entry in _historyEntries) {
        if (entry.uniqueKey == _selectedHistoryDateKey ||
            entry.dateKey == _selectedHistoryDateKey) {
          return entry;
        }
      }
    }
    return _historyEntries.first;
  }

  WeatherHistoryDelta? get selectedHistoryDelta {
    final current = selectedHistoryEntry;
    if (current == null) return null;
    return ClimateHistoryService.computeDeltaFromPrevious(
      _historyEntries,
      current,
    );
  }

  bool get isInitializing => _isInitializing;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get isLoadingWeather => _isLoadingWeather;
  bool get isBusy => _isInitializing || _isLoadingLocation || _isLoadingWeather;
  bool get shouldShowPermissionRationale => _shouldShowPermissionRationale;
  String? get locationError => _locationError;
  String? get weatherError => _weatherError;

  bool get isWeatherExpired => _weatherData?.isExpired(_clock()) ?? false;

  ClimateInsightBundle get insights => _insightService.generateInsights(
    _weatherData,
    selectedCrop: _selectedCrop,
    now: _clock(),
  );

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _requestToken++;
    _locationService.dispose();
    _weatherService.dispose();
    super.dispose();
  }

  bool _isStale(int token) => _isDisposed || token != _requestToken;

  /// Memuat preferensi awal, komoditas terpilih, dan riwayat cuaca saat
  /// halaman SOLACLIMATE dibuka.
  Future<void> initialize() async {
    final token = ++_requestToken;
    _isInitializing = true;
    _locationError = null;
    _weatherError = null;
    notifyListeners();

    try {
      await _loadSelectedCrop();
      if (_isStale(token)) return;
      _historyEntries = await _historyService.loadHistory();
      if (_isStale(token)) return;
      if (_historyEntries.isNotEmpty) {
        _selectedHistoryDateKey = _historyEntries.first.dateKey;
      }

      _preferences = await _locationService.loadPreferences();
      if (_isStale(token)) return;
      _permissionStatus = await _locationService.checkPermissionStatus();
      if (_isStale(token)) return;

      if (_preferences.mode == ClimateLocationMode.manual &&
          _preferences.manualLocation != null) {
        final manual = _preferences.manualLocation!;
        _shouldShowPermissionRationale = false;
        _isInitializing = false;
        await _loadForManualOption(manual, token: token);
        return;
      }

      if (_permissionStatus == ClimatePermissionStatus.granted) {
        _isInitializing = false;
        await _detectGpsAndFetchWeather(token: token);
        return;
      }

      if (_permissionStatus == ClimatePermissionStatus.denied &&
          !_preferences.autoPromptDismissed) {
        _shouldShowPermissionRationale = true;
      }
    } catch (_) {
      if (_isStale(token)) return;
      _locationError =
          'Gagal memeriksa layanan lokasi perangkat. Anda tetap dapat memilih lokasi secara manual.';
    } finally {
      if (!_isStale(token)) {
        _isInitializing = false;
        notifyListeners();
      }
    }
  }

  /// Mengubah komoditas Solanaceae yang sedang dianalisis dan menyimpannya.
  Future<void> selectCrop(SpaceCropId cropId) async {
    if (_selectedCrop == cropId) return;
    _selectedCrop = cropId;
    notifyListeners();
    try {
      final prefs = await _prefsProvider();
      await prefs.setString(_selectedCropPrefsKey, cropId.name);
      await CloudSyncService.instance.notifyLocalChange(
        localKey: _selectedCropPrefsKey,
      );
    } catch (_) {
      // Abaikan kegagalan persistensi ringan; state sesi tetap berjalan.
    }
  }

  /// Memilih tanggal riwayat cuaca untuk dilihat detailnya.
  void selectHistoryDateKey(String dateKey) {
    _selectedHistoryDateKey = dateKey;
    notifyListeners();
  }

  /// Dipanggil setelah pengguna menekan "Izinkan Lokasi" pada penjelasan izin.
  Future<void> confirmAndRequestAutoLocation() async {
    final token = ++_requestToken;
    _shouldShowPermissionRationale = false;
    _locationError = null;
    _isLoadingLocation = true;
    notifyListeners();

    try {
      _permissionStatus = await _locationService.requestPermission();
      if (_isStale(token)) return;
      if (_permissionStatus == ClimatePermissionStatus.granted) {
        _preferences = _preferences.copyWith(
          mode: ClimateLocationMode.autoDevice,
          autoPromptDismissed: false,
        );
        await _locationService.savePreferences(_preferences);
        if (_isStale(token)) return;
        await _detectGpsAndFetchWeather(token: token);
      } else {
        _preferences = _preferences.copyWith(autoPromptDismissed: true);
        await _locationService.savePreferences(_preferences);
        if (_isStale(token)) return;
        _locationError = _permissionDeniedMessage(_permissionStatus);
      }
    } finally {
      if (!_isStale(token)) {
        _isLoadingLocation = false;
        notifyListeners();
      }
    }
  }

  /// Menolak permintaan izin awal tanpa mengganggu pengguna lagi saat dibuka kembali.
  Future<void> dismissPermissionRationale() async {
    _shouldShowPermissionRationale = false;
    _preferences = _preferences.copyWith(autoPromptDismissed: true);
    await _locationService.savePreferences(_preferences);
    notifyListeners();
  }

  /// Memilih kota/kabupaten secara manual dan menyimpannya sebagai pilihan persisten.
  Future<void> selectManualLocation(ManualLocationOption option) async {
    final token = ++_requestToken;
    _shouldShowPermissionRationale = false;
    _isInitializing = false;
    _isLoadingLocation = false;
    _locationError = null;
    _weatherError = null;
    _preferences = _preferences.copyWith(
      mode: ClimateLocationMode.manual,
      manualLocation: option,
    );
    await _locationService.savePreferences(_preferences);
    if (_isStale(token)) return;
    await _loadForManualOption(option, token: token);
  }

  /// Mengembalikan mode ke lokasi perangkat (GPS) atas perintah eksplisit pengguna.
  Future<void> switchToDeviceLocation() async {
    final token = ++_requestToken;
    _isInitializing = false;
    _isLoadingWeather = false;
    _locationError = null;
    _weatherError = null;
    _activeLocation = null;
    _weatherData = null;
    _isLoadingLocation = true;
    notifyListeners();

    try {
      _preferences = _preferences.copyWith(
        mode: ClimateLocationMode.autoDevice,
      );
      await _locationService.savePreferences(_preferences);
      if (_isStale(token)) return;

      _permissionStatus = await _locationService.checkPermissionStatus();
      if (_isStale(token)) return;
      if (_permissionStatus == ClimatePermissionStatus.serviceDisabled) {
        _locationError =
            'GPS perangkat sedang nonaktif. Aktifkan GPS untuk mendeteksi lokasi Anda.';
        return;
      }
      if (_permissionStatus == ClimatePermissionStatus.deniedForever) {
        _locationError =
            'Izin lokasi ditolak permanen. Buka Pengaturan Aplikasi untuk mengizinkan akses lokasi.';
        return;
      }
      if (_permissionStatus == ClimatePermissionStatus.denied) {
        _shouldShowPermissionRationale = true;
        return;
      }

      await _detectGpsAndFetchWeather(token: token);
    } finally {
      if (!_isStale(token)) {
        _isLoadingLocation = false;
        notifyListeners();
      }
    }
  }

  /// Memuat ulang status izin setelah pengguna kembali dari Pengaturan Android.
  Future<void> recheckLocationAfterSettings() async {
    if (_isDisposed || _preferences.mode != ClimateLocationMode.autoDevice) {
      return;
    }
    final token = ++_requestToken;
    _permissionStatus = await _locationService.checkPermissionStatus();
    if (_isStale(token)) return;
    if (_permissionStatus == ClimatePermissionStatus.granted) {
      _locationError = null;
      await _detectGpsAndFetchWeather(token: token);
    } else {
      _locationError = _permissionDeniedMessage(_permissionStatus);
      notifyListeners();
    }
  }

  /// Memperbarui data cuaca untuk lokasi yang sedang aktif.
  Future<void> refreshWeather() async {
    if (_isDisposed || _isLoadingLocation || _isLoadingWeather) return;
    final token = ++_requestToken;

    if (_preferences.mode == ClimateLocationMode.manual &&
        _preferences.manualLocation != null) {
      await _loadForManualOption(_preferences.manualLocation!, token: token);
      return;
    }

    _permissionStatus = await _locationService.checkPermissionStatus();
    if (_isStale(token)) return;
    if (_permissionStatus == ClimatePermissionStatus.granted) {
      await _detectGpsAndFetchWeather(token: token);
    } else if (_activeLocation != null) {
      await _fetchWeatherForLocation(_activeLocation!, token: token);
    } else {
      _locationError = _permissionDeniedMessage(_permissionStatus);
      notifyListeners();
    }
  }

  /// Menyimpan pengamatan cuaca/lingkungan manual pengguna secara valid dan
  /// langsung menjalankan analisis & rekomendasi berbasis aturan.
  /// Sumber data ditandai jelas sebagai `Input Manual Pengguna` agar terpisah
  /// dari data API Open-Meteo.
  Future<void> saveManualObservation({
    required String locationLabel,
    required double temperatureC,
    required int humidityPercent,
    required double rainfallMm,
    required double windSpeedKmh,
    int? rainProbabilityPercent,
    SpaceCropId? cropId,
  }) async {
    if (_isDisposed) return;
    final cleanLocation = locationLabel.trim();
    if (cleanLocation.isEmpty) {
      throw const FormatException('Lokasi pengamatan wajib diisi.');
    }
    if (temperatureC < 0 || temperatureC > 55) {
      throw const FormatException('Suhu harus berada di antara 0–55 °C.');
    }
    if (humidityPercent < 10 || humidityPercent > 100) {
      throw const FormatException('Kelembapan harus berada di antara 10–100%.');
    }
    if (rainfallMm < 0 || rainfallMm > 300) {
      throw const FormatException('Curah hujan harus berada di antara 0–300 mm.');
    }
    if (windSpeedKmh < 0 || windSpeedKmh > 150) {
      throw const FormatException(
        'Kecepatan angin harus berada di antara 0–150 km/jam.',
      );
    }

    if (cropId != null && cropId != _selectedCrop) {
      await selectCrop(cropId);
    }

    final now = _clock();
    final inferredRainProb =
        rainProbabilityPercent ??
        (rainfallMm >= 10
            ? 90
            : rainfallMm > 0
            ? 65
            : humidityPercent >= 85
            ? 40
            : 15);
    final weatherCode = rainfallMm >= 10
        ? 65
        : rainfallMm > 0
        ? 61
        : humidityPercent >= 85
        ? 3
        : 1;
    final conditionLabel = rainfallMm >= 10
        ? 'Hujan Lebat (Input Manual)'
        : rainfallMm > 0
        ? 'Hujan Ringan/Sedang (Input Manual)'
        : humidityPercent >= 85
        ? 'Berawan / Lembap (Input Manual)'
        : 'Cerah Berawan (Input Manual)';

    final manualWeather = WeatherData(
      locationLabel: cleanLocation,
      cityOrRegency: cleanLocation,
      province: '',
      temperatureC: temperatureC,
      humidityPercent: humidityPercent,
      precipitationMm: rainfallMm,
      precipitationProbabilityPercent: inferredRainProb.clamp(0, 100),
      windSpeedKmh: windSpeedKmh,
      weatherCode: weatherCode,
      conditionLabel: conditionLabel,
      observationTime: now,
      fetchedAt: now,
      dataSource: 'Input Manual Pengguna',
      dailyForecasts: [
        DailyWeatherForecast(
          date: DateTime(now.year, now.month, now.day),
          weatherCode: weatherCode,
          conditionLabel: conditionLabel,
          tempMinC: (temperatureC - 2.5).clamp(0.0, 55.0),
          tempMaxC: (temperatureC + 2.5).clamp(0.0, 55.0),
          humidityMeanPercent: humidityPercent,
          precipitationSumMm: rainfallMm,
          precipitationProbabilityMax: inferredRainProb.clamp(0, 100),
          windSpeedMaxKmh: windSpeedKmh,
        ),
      ],
    );

    _weatherData = manualWeather;
    _weatherError = null;
    _locationError = null;
    _historyEntries = await _historyService.recordWeather(manualWeather);
    if (_historyEntries.isNotEmpty) {
      _selectedHistoryDateKey = _historyEntries.first.uniqueKey;
    }
    notifyListeners();
  }

  Future<List<ManualLocationOption>> searchManualLocations(String query) {
    return _locationService.searchManualLocations(query);
  }

  Future<bool> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<bool> openAppSettings() => _locationService.openAppSettings();

  Future<void> _loadSelectedCrop() async {
    try {
      final prefs = await _prefsProvider();
      final savedKey = prefs.getString(_selectedCropPrefsKey);
      if (savedKey != null && savedKey.isNotEmpty) {
        _selectedCrop = SpaceCropId.fromKey(savedKey);
        return;
      }
      final activeCtx = await const CultivationContextService().loadContext();
      if (activeCtx.updatedAt != null) {
        _selectedCrop = activeCtx.activeCropId;
      }
    } catch (_) {
      // Gunakan default cabaiMerahBesar bila baca prefs gagal.
    }
  }

  Future<void> _loadForManualOption(
    ManualLocationOption option, {
    required int token,
  }) async {
    if (_isStale(token)) return;
    _activeLocation = ResolvedClimateLocation(
      mode: ClimateLocationMode.manual,
      cityOrRegency: option.cityOrRegency,
      province: option.province,
      regionResolved: true,
      coordinates: option.coordinates,
      resolvedAt: _clock(),
    );
    await _fetchWeatherForLocation(_activeLocation!, token: token);
  }

  Future<void> _detectGpsAndFetchWeather({required int token}) async {
    if (_isStale(token)) return;
    _isLoadingLocation = true;
    _locationError = null;
    notifyListeners();

    try {
      final resolved = await _locationService.detectDeviceLocation();
      if (_isStale(token)) return;
      _permissionStatus = ClimatePermissionStatus.granted;
      _activeLocation = resolved;
    } on ClimateLocationException catch (e) {
      if (_isStale(token)) return;
      _permissionStatus = e.status;
      _locationError = e.message;
      _isLoadingLocation = false;
      notifyListeners();
      return;
    } catch (_) {
      if (_isStale(token)) return;
      _locationError =
          'Gagal membaca lokasi perangkat. Anda tetap dapat memilih kota secara manual.';
      _isLoadingLocation = false;
      notifyListeners();
      return;
    } finally {
      if (!_isStale(token)) {
        _isLoadingLocation = false;
      }
    }

    if (_isStale(token)) return;
    if (_activeLocation != null) {
      await _fetchWeatherForLocation(_activeLocation!, token: token);
    } else {
      notifyListeners();
    }
  }

  Future<void> _fetchWeatherForLocation(
    ResolvedClimateLocation location, {
    required int token,
  }) async {
    if (_isStale(token)) return;
    _isLoadingWeather = true;
    _weatherError = null;
    notifyListeners();

    try {
      final fetched = await _weatherService.fetchWeather(location);
      if (_isStale(token)) return;
      _weatherData = fetched;
      if (!fetched.isExpired(_clock())) {
        try {
          final updatedHistory = await _historyService.recordWeather(fetched);
          if (_isStale(token)) return;
          _historyEntries = updatedHistory;
          if (_historyEntries.isNotEmpty) {
            _selectedHistoryDateKey = _historyEntries.first.dateKey;
          }
        } catch (_) {
          // Pertahankan riwayat di memori apabila penyimpanan lokal gagal sementara.
        }
      }
    } on ClimateWeatherException catch (e) {
      if (_isStale(token)) return;
      _weatherError = e.message;
    } catch (_) {
      if (_isStale(token)) return;
      _weatherError = 'Terjadi kesalahan saat memuat data cuaca aktual.';
    } finally {
      if (!_isStale(token)) {
        _isLoadingWeather = false;
        notifyListeners();
      }
    }
  }

  static String _permissionDeniedMessage(ClimatePermissionStatus status) {
    switch (status) {
      case ClimatePermissionStatus.serviceDisabled:
        return 'GPS / layanan lokasi perangkat nonaktif. Aktifkan GPS atau pilih kota secara manual.';
      case ClimatePermissionStatus.deniedForever:
        return 'Izin lokasi ditolak permanen. Aktifkan melalui Pengaturan Aplikasi atau pilih lokasi manual.';
      case ClimatePermissionStatus.denied:
        return 'Izin lokasi belum diberikan. Izinkan akses lokasi atau pilih kota secara manual.';
      case ClimatePermissionStatus.unknown:
        return 'Status izin lokasi belum diketahui.';
      case ClimatePermissionStatus.granted:
        return '';
    }
  }
}
