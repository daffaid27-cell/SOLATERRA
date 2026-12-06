import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:geocoding/geocoding.dart' show Geocoding, Placemark;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaclimate/models/climate_location.dart';

/// Hasil resolusi nama wilayah (kota/kabupaten dan provinsi).
class ReverseGeocodeRegion {
  final String cityOrRegency;
  final String province;
  final bool resolved;

  const ReverseGeocodeRegion({
    required this.cityOrRegency,
    required this.province,
    required this.resolved,
  });
}

/// Pengecualian terstruktur untuk kegagalan layanan lokasi & izin.
class ClimateLocationException implements Exception {
  final ClimatePermissionStatus status;
  final String message;

  const ClimateLocationException({
    required this.status,
    required this.message,
  });

  @override
  String toString() => message;
}

/// Abstraksi platform GPS dan geocoding agar service mudah diuji secara unit test.
abstract interface class LocationPlatformAdapter {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Future<ClimateCoordinates> getCurrentCoordinates();
  Future<ClimateCoordinates> getCurrentCoordinatesViaLocationManager();
  Future<DevicePositionSnapshot?> getLastKnownPosition({
    bool forceAndroidLocationManager = false,
  });
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
  Future<List<Placemark>> reverseGeocode(double latitude, double longitude);
}

/// Implementasi default berbasis `geolocator` dan `geocoding` untuk Android.
class GeolocatorPlatformAdapter implements LocationPlatformAdapter {
  final Duration timeout;
  final Duration locationManagerTimeout;
  final Geocoding? geocoding;

  GeolocatorPlatformAdapter({
    this.timeout = const Duration(seconds: 8),
    this.locationManagerTimeout = const Duration(seconds: 5),
    this.geocoding,
  });

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<ClimateCoordinates> getCurrentCoordinates() async {
    final settings = (!kIsWeb && Platform.isAndroid)
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            intervalDuration: const Duration(seconds: 2),
            timeLimit: timeout,
          )
        : LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: timeout,
          );
    final pos = await Geolocator.getCurrentPosition(locationSettings: settings);
    return ClimateCoordinates(
      latitude: pos.latitude,
      longitude: pos.longitude,
    );
  }

  @override
  Future<ClimateCoordinates> getCurrentCoordinatesViaLocationManager() async {
    final settings = (!kIsWeb && Platform.isAndroid)
        ? AndroidSettings(
            accuracy: LocationAccuracy.medium,
            forceLocationManager: true,
            intervalDuration: const Duration(seconds: 2),
            timeLimit: locationManagerTimeout,
          )
        : LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: locationManagerTimeout,
          );
    final pos = await Geolocator.getCurrentPosition(locationSettings: settings);
    return ClimateCoordinates(
      latitude: pos.latitude,
      longitude: pos.longitude,
    );
  }

  @override
  Future<DevicePositionSnapshot?> getLastKnownPosition({
    bool forceAndroidLocationManager = false,
  }) async {
    final pos = await Geolocator.getLastKnownPosition(
      forceAndroidLocationManager: forceAndroidLocationManager,
    ).timeout(const Duration(seconds: 3));
    if (pos == null) return null;
    return DevicePositionSnapshot(
      coordinates: ClimateCoordinates(
        latitude: pos.latitude,
        longitude: pos.longitude,
      ),
      timestamp: pos.timestamp,
      accuracyMeters: pos.accuracy,
      isLastKnown: true,
    );
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<List<Placemark>> reverseGeocode(double latitude, double longitude) async {
    final geocoder = geocoding ?? Geocoding(locale: const Locale('id', 'ID'));
    return geocoder
        .placemarkFromCoordinates(latitude, longitude)
        .timeout(const Duration(seconds: 6));
  }
}

/// Layanan lokasi SOLACLIMATE: izin foreground, GPS, reverse geocoding, dan pencarian manual.
class ClimateLocationService {
  static const String _prefsKey = 'solaclimate_location_prefs';
  static const Duration _networkTimeout = Duration(seconds: 8);

  /// Daftar lokasi kurasi di Indonesia (tersedia instan & saat offline untuk pemilihan).
  static const List<ManualLocationOption> curatedIndonesianCities = [
    ManualLocationOption(
      id: 'id_bandung',
      cityOrRegency: 'Kota Bandung',
      province: 'Jawa Barat',
      latitude: -6.9175,
      longitude: 107.6191,
    ),
    ManualLocationOption(
      id: 'id_kab_bandung',
      cityOrRegency: 'Kabupaten Bandung (Lembang/Pangalengan)',
      province: 'Jawa Barat',
      latitude: -6.8117,
      longitude: 107.6175,
    ),
    ManualLocationOption(
      id: 'id_bogor',
      cityOrRegency: 'Kota Bogor',
      province: 'Jawa Barat',
      latitude: -6.5971,
      longitude: 106.8060,
    ),
    ManualLocationOption(
      id: 'id_garut',
      cityOrRegency: 'Kabupaten Garut',
      province: 'Jawa Barat',
      latitude: -7.2279,
      longitude: 107.9087,
    ),
    ManualLocationOption(
      id: 'id_jakarta',
      cityOrRegency: 'Jakarta Pusat',
      province: 'DKI Jakarta',
      latitude: -6.1754,
      longitude: 106.8272,
    ),
    ManualLocationOption(
      id: 'id_semarang',
      cityOrRegency: 'Kota Semarang',
      province: 'Jawa Tengah',
      latitude: -6.9667,
      longitude: 110.4167,
    ),
    ManualLocationOption(
      id: 'id_wonosobo',
      cityOrRegency: 'Kabupaten Wonosobo (Dieng)',
      province: 'Jawa Tengah',
      latitude: -7.3612,
      longitude: 109.9001,
    ),
    ManualLocationOption(
      id: 'id_brebes',
      cityOrRegency: 'Kabupaten Brebes',
      province: 'Jawa Tengah',
      latitude: -6.8731,
      longitude: 109.0422,
    ),
    ManualLocationOption(
      id: 'id_magelang',
      cityOrRegency: 'Kabupaten Magelang',
      province: 'Jawa Tengah',
      latitude: -7.4797,
      longitude: 110.2177,
    ),
    ManualLocationOption(
      id: 'id_yogyakarta',
      cityOrRegency: 'Kota Yogyakarta',
      province: 'DI Yogyakarta',
      latitude: -7.7956,
      longitude: 110.3695,
    ),
    ManualLocationOption(
      id: 'id_malang',
      cityOrRegency: 'Kota Malang',
      province: 'Jawa Timur',
      latitude: -7.9666,
      longitude: 112.6326,
    ),
    ManualLocationOption(
      id: 'id_batu',
      cityOrRegency: 'Kota Batu',
      province: 'Jawa Timur',
      latitude: -7.8711,
      longitude: 112.5269,
    ),
    ManualLocationOption(
      id: 'id_surabaya',
      cityOrRegency: 'Kota Surabaya',
      province: 'Jawa Timur',
      latitude: -7.2575,
      longitude: 112.7521,
    ),
    ManualLocationOption(
      id: 'id_kediri',
      cityOrRegency: 'Kabupaten Kediri',
      province: 'Jawa Timur',
      latitude: -7.8166,
      longitude: 112.0114,
    ),
    ManualLocationOption(
      id: 'id_denpasar',
      cityOrRegency: 'Kota Denpasar',
      province: 'Bali',
      latitude: -8.6705,
      longitude: 115.2126,
    ),
    ManualLocationOption(
      id: 'id_medan',
      cityOrRegency: 'Kota Medan',
      province: 'Sumatera Utara',
      latitude: 3.5952,
      longitude: 98.6722,
    ),
    ManualLocationOption(
      id: 'id_karo',
      cityOrRegency: 'Kabupaten Karo (Berastagi)',
      province: 'Sumatera Utara',
      latitude: 3.1856,
      longitude: 98.5042,
    ),
    ManualLocationOption(
      id: 'id_makassar',
      cityOrRegency: 'Kota Makassar',
      province: 'Sulawesi Selatan',
      latitude: -5.1477,
      longitude: 119.4327,
    ),
    ManualLocationOption(
      id: 'id_mataram',
      cityOrRegency: 'Kota Mataram',
      province: 'Nusa Tenggara Barat',
      latitude: -8.5833,
      longitude: 116.1167,
    ),
    ManualLocationOption(
      id: 'id_pontianak',
      cityOrRegency: 'Kota Pontianak',
      province: 'Kalimantan Barat',
      latitude: -0.0263,
      longitude: 109.3425,
    ),
  ];

  final LocationPlatformAdapter _platform;
  final http.Client _httpClient;
  final bool _ownsClient;
  final Future<SharedPreferences> Function() _prefsProvider;
  final DateTime Function() _clock;
  final Duration maxLastKnownAge;
  final void Function(String message)? diagnosticLogger;

  static const Duration defaultMaxLastKnownAge = Duration(hours: 12);

  ClimateLocationService({
    LocationPlatformAdapter? platformAdapter,
    http.Client? httpClient,
    Future<SharedPreferences> Function()? prefsProvider,
    DateTime Function()? clock,
    this.maxLastKnownAge = defaultMaxLastKnownAge,
    this.diagnosticLogger,
  }) : _platform = platformAdapter ?? GeolocatorPlatformAdapter(),
       _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null,
       _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  void dispose() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }

  /// Memuat preferensi mode lokasi (otomatis vs manual).
  Future<ClimateLocationPreferences> loadPreferences() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return const ClimateLocationPreferences();
      }
      return ClimateLocationPreferences.fromJson(jsonDecode(raw));
    } catch (_) {
      return const ClimateLocationPreferences();
    }
  }

  /// Menyimpan preferensi mode lokasi ke penyimpanan lokal tanpa koordinat GPS.
  Future<void> savePreferences(ClimateLocationPreferences preferences) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_prefsKey, jsonEncode(preferences.toJson()));
    await CloudSyncService.instance.notifyLocalChange(localKey: _prefsKey);
  }

  /// Memeriksa status layanan GPS dan izin lokasi saat ini tanpa memicu dialog OS.
  Future<ClimatePermissionStatus> checkPermissionStatus() async {
    try {
      final serviceEnabled = await _platform.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return ClimatePermissionStatus.serviceDisabled;
      }
      final permission = await _platform.checkPermission();
      return _mapPermission(permission);
    } catch (_) {
      return ClimatePermissionStatus.serviceDisabled;
    }
  }

  /// Meminta izin lokasi foreground ke pengguna saat pengguna menyetujui penjelasan.
  Future<ClimatePermissionStatus> requestPermission() async {
    final serviceEnabled = await _platform.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return ClimatePermissionStatus.serviceDisabled;
    }

    var permission = await _platform.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      return ClimatePermissionStatus.deniedForever;
    }
    if (permission == LocationPermission.denied) {
      permission = await _platform.requestPermission();
    }
    return _mapPermission(permission);
  }

  Future<bool> openLocationSettings() => _platform.openLocationSettings();

  Future<bool> openAppSettings() => _platform.openAppSettings();

  /// Mengambil koordinat GPS foreground secara tangguh (lokasi terkini -> fallback
  /// Android LocationManager -> fallback lastKnownPosition tervalidasi) lalu
  /// mengonversinya menjadi nama kota/kabupaten dan provinsi.
  Future<ResolvedClimateLocation> detectDeviceLocation() async {
    _log('Checking location service and foreground permission...');
    final status = await checkPermissionStatus();
    _log('Permission check result: status=${status.name}');

    if (status == ClimatePermissionStatus.serviceDisabled) {
      throw const ClimateLocationException(
        status: ClimatePermissionStatus.serviceDisabled,
        message:
            'GPS atau layanan lokasi perangkat sedang nonaktif. Aktifkan GPS atau pilih lokasi manual.',
      );
    }
    if (status == ClimatePermissionStatus.deniedForever) {
      throw const ClimateLocationException(
        status: ClimatePermissionStatus.deniedForever,
        message:
            'Izin lokasi ditolak permanen. Buka Pengaturan Aplikasi untuk mengaktifkan izin lokasi.',
      );
    }
    if (status != ClimatePermissionStatus.granted) {
      throw const ClimateLocationException(
        status: ClimatePermissionStatus.denied,
        message: 'Izin lokasi belum diberikan oleh pengguna.',
      );
    }

    final acquired = await _acquireCoordinatesResiliently();
    final coordinates = acquired.coordinates;
    final isLastKnown = acquired.isLastKnown;

    final region = await resolveRegionName(
      coordinates.latitude,
      coordinates.longitude,
    );
    _log(
      'Reverse geocoding finished: resolved=${region.resolved}, isLastKnownFallback=$isLastKnown',
    );

    return ResolvedClimateLocation(
      mode: ClimateLocationMode.autoDevice,
      cityOrRegency: region.cityOrRegency,
      province: region.province,
      regionResolved: region.resolved,
      isLastKnownFallback: isLastKnown,
      coordinates: coordinates,
      resolvedAt: _clock(),
    );
  }

  Future<({ClimateCoordinates coordinates, bool isLastKnown})>
  _acquireCoordinatesResiliently() async {
    // Tahap 1: Coba posisi terkini via Fused / High Accuracy.
    _log('Stage 1: requesting current position (high accuracy)...');
    var hadTimeout = false;
    try {
      final primary = await _platform.getCurrentCoordinates();
      if (primary.isValid && !primary.isZeroOrigin) {
        _log('Stage 1 succeeded.');
        return (coordinates: primary, isLastKnown: false);
      }
      _log('Stage 1 returned unusable coordinates; trying Stage 2.');
    } on TimeoutException {
      hadTimeout = true;
      _log('Stage 1 timed out; trying Stage 2 (Android LocationManager).');
    } catch (e) {
      _log('Stage 1 failed (${e.runtimeType}); trying Stage 2.');
    }

    // Tahap 2: Coba posisi terkini via Android LocationManager (bypass Play Services Fused hang).
    try {
      final secondary = await _platform.getCurrentCoordinatesViaLocationManager();
      if (secondary.isValid && !secondary.isZeroOrigin) {
        _log('Stage 2 (LocationManager) succeeded.');
        return (coordinates: secondary, isLastKnown: false);
      }
      _log('Stage 2 returned unusable coordinates; trying Stage 3.');
    } on TimeoutException {
      hadTimeout = true;
      _log('Stage 2 timed out; trying Stage 3 (lastKnownPosition).');
    } catch (e) {
      _log('Stage 2 failed (${e.runtimeType}); trying Stage 3.');
    }

    // Tahap 3: Fallback ke lastKnownPosition (Fused lalu LocationManager) jika masih valid.
    for (final forceLm in const [false, true]) {
      final source = forceLm ? 'locationManager' : 'fused';
      try {
        final snapshot = await _platform.getLastKnownPosition(
          forceAndroidLocationManager: forceLm,
        );
        if (_validateLastKnownSnapshot(snapshot, source: source)) {
          return (coordinates: snapshot!.coordinates, isLastKnown: true);
        }
      } catch (e) {
        _log('Stage 3 ($source) error (${e.runtimeType}).');
      }
    }

    _log('All GPS stages failed (hadTimeout=$hadTimeout). Manual selection needed.');
    throw ClimateLocationException(
      status: ClimatePermissionStatus.granted,
      message: hadTimeout
          ? 'Waktu deteksi sinyal GPS habis dan lokasi terakhir perangkat belum tersedia atau sudah kedaluwarsa. Pilih lokasi manual atau coba lagi.'
          : 'Gagal membaca koordinat GPS dan lokasi terakhir perangkat tidak tersedia. Pilih lokasi manual atau coba lagi.',
    );
  }

  bool _validateLastKnownSnapshot(
    DevicePositionSnapshot? snapshot, {
    required String source,
  }) {
    if (snapshot == null) {
      _log('Stage 3 ($source): no lastKnownPosition stored.');
      return false;
    }

    final coords = snapshot.coordinates;
    if (!coords.isValid || coords.isZeroOrigin) {
      _log('Stage 3 ($source): rejected (invalid or zero coordinates).');
      return false;
    }

    final now = _clock();
    final ts = snapshot.timestamp;
    if (ts != null) {
      final age = now.difference(ts);
      if (age > maxLastKnownAge) {
        _log(
          'Stage 3 ($source): rejected (expired, ageSeconds=${age.inSeconds}).',
        );
        return false;
      }
      if (age < const Duration(minutes: -15)) {
        _log(
          'Stage 3 ($source): rejected (invalid future timestamp, ageSeconds=${age.inSeconds}).',
        );
        return false;
      }
      _log(
        'Stage 3 ($source): accepted lastKnownPosition (ageSeconds=${age.inSeconds}, accuracyMeters=${snapshot.accuracyMeters?.round()}).',
      );
      return true;
    }

    _log(
      'Stage 3 ($source): accepted lastKnownPosition (timestamp unavailable, accuracyMeters=${snapshot.accuracyMeters?.round()}).',
    );
    return true;
  }

  void _log(String message) {
    if (diagnosticLogger != null) {
      diagnosticLogger!('[SOLACLIMATE][GPS] $message');
      return;
    }
    if (kDebugMode) {
      debugPrint('[SOLACLIMATE][GPS] $message');
    }
  }

  /// Mengonversi koordinat menjadi nama kota/kabupaten dan provinsi.
  Future<ReverseGeocodeRegion> resolveRegionName(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await _platform.reverseGeocode(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final region = extractRegionFromPlacemark(placemarks.first);
        if (region.resolved) {
          return region;
        }
      }
    } catch (_) {
      // Lanjut ke fallback HTTP reverse geocoding bila geocoder perangkat gagal.
    }

    return _reverseGeocodeFallbackHttp(latitude, longitude);
  }

  /// Mengekstrak kota/kabupaten dan provinsi dari [Placemark] Android.
  static ReverseGeocodeRegion extractRegionFromPlacemark(Placemark placemark) {
    final subAdmin = (placemark.subAdministrativeArea ?? '').trim();
    final locality = (placemark.locality ?? '').trim();
    final subLocality = (placemark.subLocality ?? '').trim();
    final admin = (placemark.administrativeArea ?? '').trim();

    // Di Indonesia, Kota/Kabupaten umumnya ada di `subAdministrativeArea`.
    final city = subAdmin.isNotEmpty
        ? subAdmin
        : (locality.isNotEmpty ? locality : subLocality);

    final resolved = city.isNotEmpty || admin.isNotEmpty;
    return ReverseGeocodeRegion(
      cityOrRegency: city,
      province: admin,
      resolved: resolved,
    );
  }

  Future<ReverseGeocodeRegion> _reverseGeocodeFallbackHttp(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(5),
        'lon': longitude.toStringAsFixed(5),
        'accept-language': 'id',
      });
      final response = await _httpClient
          .get(
            uri,
            headers: const {
              'User-Agent': 'SOLATERRA-Flutter-App/1.0',
              'Accept': 'application/json',
            },
          )
          .timeout(_networkTimeout);

      if (response.statusCode != 200) {
        return const ReverseGeocodeRegion(
          cityOrRegency: '',
          province: '',
          resolved: false,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const ReverseGeocodeRegion(
          cityOrRegency: '',
          province: '',
          resolved: false,
        );
      }
      final address = decoded['address'];
      if (address is! Map) {
        return const ReverseGeocodeRegion(
          cityOrRegency: '',
          province: '',
          resolved: false,
        );
      }

      final city = _firstNonEmpty([
        address['city'],
        address['regency'],
        address['county'],
        address['municipality'],
        address['town'],
        address['village'],
      ]);
      final province = _firstNonEmpty([
        address['state'],
        address['region'],
        address['province'],
      ]);

      return ReverseGeocodeRegion(
        cityOrRegency: city,
        province: province,
        resolved: city.isNotEmpty || province.isNotEmpty,
      );
    } catch (_) {
      return const ReverseGeocodeRegion(
        cityOrRegency: '',
        province: '',
        resolved: false,
      );
    }
  }

  /// Mencari kota/kabupaten secara manual (daftar kurasi lokal + pencarian Open-Meteo).
  Future<List<ManualLocationOption>> searchManualLocations(String query) async {
    final trimmed = query.trim();
    final lower = trimmed.toLowerCase();

    final localMatches = curatedIndonesianCities.where((city) {
      if (lower.isEmpty) return true;
      return city.cityOrRegency.toLowerCase().contains(lower) ||
          city.province.toLowerCase().contains(lower);
    }).toList();

    if (trimmed.length < 2) {
      return localMatches;
    }

    final remoteMatches = await _searchOpenMeteoGeocoding(trimmed);
    if (remoteMatches.isEmpty) {
      return localMatches;
    }

    final seenKeys = <String>{};
    final merged = <ManualLocationOption>[];
    for (final item in [...remoteMatches, ...localMatches]) {
      final key =
          '${item.cityOrRegency.toLowerCase()}|${item.province.toLowerCase()}';
      if (seenKeys.add(key)) {
        merged.add(item);
      }
    }
    return merged;
  }

  Future<List<ManualLocationOption>> _searchOpenMeteoGeocoding(
    String query,
  ) async {
    try {
      final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query,
        'count': '12',
        'language': 'id',
        'format': 'json',
      });
      final response = await _httpClient.get(uri).timeout(_networkTimeout);
      if (response.statusCode != 200) return const [];

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const [];
      final results = decoded['results'];
      if (results is! List) return const [];

      final parsed = <ManualLocationOption>[];
      for (final raw in results) {
        if (raw is! Map) continue;
        final name = (raw['name'] as String?)?.trim() ?? '';
        final admin2 = (raw['admin2'] as String?)?.trim() ?? '';
        final admin1 = (raw['admin1'] as String?)?.trim() ?? '';
        final country = (raw['country'] as String?)?.trim() ?? '';
        final countryCode = (raw['country_code'] as String?)?.trim() ?? '';
        final lat = (raw['latitude'] as num?)?.toDouble();
        final lon = (raw['longitude'] as num?)?.toDouble();

        if (name.isEmpty || lat == null || lon == null) continue;
        if (!ClimateCoordinates(latitude: lat, longitude: lon).isValid) {
          continue;
        }

        final cityLabel = admin2.isNotEmpty &&
                !admin2.toLowerCase().contains(name.toLowerCase())
            ? '$name ($admin2)'
            : name;

        parsed.add(
          ManualLocationOption(
            id: 'om_${raw['id'] ?? '${lat}_$lon'}',
            cityOrRegency: cityLabel,
            province: admin1.isNotEmpty ? admin1 : country,
            country: country.isNotEmpty ? country : countryCode,
            latitude: lat,
            longitude: lon,
          ),
        );
      }

      // Prioritaskan lokasi di Indonesia di bagian teratas hasil pencarian.
      parsed.sort((a, b) {
        final aIsId = a.country.toLowerCase() == 'indonesia' ? 0 : 1;
        final bIsId = b.country.toLowerCase() == 'indonesia' ? 0 : 1;
        return aIsId.compareTo(bIsId);
      });
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  static String _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }

  static ClimatePermissionStatus _mapPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return ClimatePermissionStatus.granted;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return ClimatePermissionStatus.denied;
      case LocationPermission.deniedForever:
        return ClimatePermissionStatus.deniedForever;
    }
  }
}
