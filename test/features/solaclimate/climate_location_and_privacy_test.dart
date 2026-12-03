import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/services/climate_controller.dart';
import 'package:solaterra/features/solaclimate/services/climate_location_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_service.dart';

class _FakeLocationPlatformAdapter implements LocationPlatformAdapter {
  bool serviceEnabled;
  LocationPermission permission;
  LocationPermission nextRequestedPermission;
  ClimateCoordinates? coordinates;
  ClimateCoordinates? locationManagerCoordinates;
  DevicePositionSnapshot? fusedLastKnown;
  DevicePositionSnapshot? locationManagerLastKnown;
  List<Placemark> placemarks;
  bool throwOnGetCoordinates;
  bool timeoutOnGetCoordinates;
  bool timeoutOnLocationManager;
  bool throwOnReverseGeocode;

  int checkPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int getCoordinatesCalls = 0;
  int locationManagerCalls = 0;
  int lastKnownCalls = 0;
  double? lastReverseGeocodeLat;
  double? lastReverseGeocodeLon;

  _FakeLocationPlatformAdapter({
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
    this.nextRequestedPermission = LocationPermission.whileInUse,
    this.coordinates = const ClimateCoordinates(
      latitude: -6.914744,
      longitude: 107.609810,
    ),
    this.locationManagerCoordinates,
    this.fusedLastKnown,
    this.locationManagerLastKnown,
    this.placemarks = const [
      Placemark(
        subAdministrativeArea: 'Kota Bandung',
        locality: 'Sumur Bandung',
        administrativeArea: 'Jawa Barat',
        country: 'Indonesia',
      ),
    ],
    this.throwOnGetCoordinates = false,
    this.timeoutOnGetCoordinates = false,
    this.timeoutOnLocationManager = false,
    this.throwOnReverseGeocode = false,
  });

  @override
  Future<LocationPermission> checkPermission() async {
    checkPermissionCalls++;
    return permission;
  }

  @override
  Future<ClimateCoordinates> getCurrentCoordinates() async {
    getCoordinatesCalls++;
    if (timeoutOnGetCoordinates) {
      throw TimeoutException('Fused GPS timeout');
    }
    if (throwOnGetCoordinates || coordinates == null) {
      throw Exception('GPS unavailable');
    }
    return coordinates!;
  }

  @override
  Future<ClimateCoordinates> getCurrentCoordinatesViaLocationManager() async {
    locationManagerCalls++;
    if (timeoutOnLocationManager) {
      throw TimeoutException('LocationManager timeout');
    }
    if (throwOnGetCoordinates || locationManagerCoordinates == null) {
      throw Exception('LocationManager unavailable');
    }
    return locationManagerCoordinates!;
  }

  @override
  Future<DevicePositionSnapshot?> getLastKnownPosition({
    bool forceAndroidLocationManager = false,
  }) async {
    lastKnownCalls++;
    return forceAndroidLocationManager
        ? locationManagerLastKnown
        : fusedLastKnown;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    permission = nextRequestedPermission;
    return permission;
  }

  @override
  Future<List<Placemark>> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    lastReverseGeocodeLat = latitude;
    lastReverseGeocodeLon = longitude;
    if (throwOnReverseGeocode) {
      throw Exception('Geocoder unavailable');
    }
    return placemarks;
  }
}

http.Client _mockWeatherAndGeoClient({
  bool nominatimSuccess = true,
}) {
  return MockClient((request) async {
    if (request.url.host == 'api.open-meteo.com') {
      return http.Response(
        jsonEncode({
          'current': {
            'time': '2026-12-01T10:00',
            'temperature_2m': 24.6,
            'relative_humidity_2m': 72,
            'precipitation_probability': 25,
            'wind_speed_10m': 9.4,
            'weather_code': 1,
          },
          'daily': {
            'time': ['2026-12-01', '2026-12-02', '2026-12-03'],
            'weather_code': [1, 61, 3],
            'temperature_2m_max': [28.0, 26.5, 29.0],
            'temperature_2m_min': [19.5, 19.0, 20.0],
            'precipitation_probability_max': [30, 80, 20],
            'wind_speed_10m_max': [12.0, 18.0, 10.0],
          },
        }),
        200,
      );
    }
    if (request.url.host == 'nominatim.openstreetmap.org' && nominatimSuccess) {
      return http.Response(
        jsonEncode({
          'address': {
            'county': 'Kabupaten Garut',
            'state': 'Jawa Barat',
          },
        }),
        200,
      );
    }
    if (request.url.host == 'geocoding-api.open-meteo.com') {
      return http.Response(
        jsonEncode({
          'results': [
            {
              'id': 1638016,
              'name': 'Lembang',
              'admin2': 'Kabupaten Bandung Barat',
              'admin1': 'Jawa Barat',
              'country': 'Indonesia',
              'country_code': 'ID',
              'latitude': -6.8117,
              'longitude': 107.6175,
            },
          ],
        }),
        200,
      );
    }
    return http.Response('{}', 404);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Auto GPS resolves Kota/Kabupaten & Provinsi, fetches weather, and does not persist precise GPS coordinates',
    () async {
      final adapter = _FakeLocationPlatformAdapter(
        coordinates: const ClimateCoordinates(
          latitude: -6.9123456,
          longitude: 107.6187654,
        ),
      );
      final client = _mockWeatherAndGeoClient();
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: adapter,
          httpClient: client,
        ),
        weatherService: ClimateWeatherService(client: client),
      );

      await controller.initialize();

      expect(controller.activeMode, ClimateLocationMode.autoDevice);
      expect(controller.permissionStatus, ClimatePermissionStatus.granted);
      expect(controller.activeLocation?.cityOrRegency, 'Kota Bandung');
      expect(controller.activeLocation?.province, 'Jawa Barat');
      expect(controller.activeLocation?.displayName, 'Kota Bandung, Jawa Barat');
      expect(controller.weatherData?.temperatureC, 24.6);

      // Pastikan koordinat presisi GPS tidak pernah disimpan ke SharedPreferences.
      final prefs = await SharedPreferences.getInstance();
      final rawSaved = prefs.getString('solaclimate_location_prefs') ?? '';
      expect(rawSaved.contains('-6.9123456'), isFalse);
      expect(rawSaved.contains('107.6187654'), isFalse);

      controller.dispose();
    },
  );

  test(
    'Reverse geocode uses Nominatim fallback when native Geocoder fails, and degrades safely if both fail',
    () async {
      final adapter = _FakeLocationPlatformAdapter(
        throwOnReverseGeocode: true,
        coordinates: const ClimateCoordinates(
          latitude: -7.2279,
          longitude: 107.9087,
        ),
      );

      final serviceWithFallback = ClimateLocationService(
        platformAdapter: adapter,
        httpClient: _mockWeatherAndGeoClient(nominatimSuccess: true),
      );
      final resolvedFallback = await serviceWithFallback.detectDeviceLocation();
      expect(resolvedFallback.cityOrRegency, 'Kabupaten Garut');
      expect(resolvedFallback.province, 'Jawa Barat');
      expect(resolvedFallback.regionResolved, isTrue);

      final serviceNoNetwork = ClimateLocationService(
        platformAdapter: adapter,
        httpClient: _mockWeatherAndGeoClient(nominatimSuccess: false),
      );
      final unresolved = await serviceNoNetwork.detectDeviceLocation();
      expect(unresolved.regionResolved, isFalse);
      expect(unresolved.displayName, 'Lokasi Perangkat Saat Ini');

      serviceWithFallback.dispose();
      serviceNoNetwork.dispose();
    },
  );

  test(
    'Denied permission shows rationale once and never loops requestPermission on subsequent opens',
    () async {
      final adapter = _FakeLocationPlatformAdapter(
        permission: LocationPermission.denied,
        nextRequestedPermission: LocationPermission.denied,
      );
      final client = _mockWeatherAndGeoClient();

      final controller1 = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: adapter,
          httpClient: client,
        ),
        weatherService: ClimateWeatherService(client: client),
      );

      await controller1.initialize();
      expect(controller1.shouldShowPermissionRationale, isTrue);
      expect(adapter.requestPermissionCalls, 0);

      // Pengguna menyetujui dialog penjelasan lalu menolak izin di dialog OS.
      await controller1.confirmAndRequestAutoLocation();
      expect(adapter.requestPermissionCalls, 1);
      expect(controller1.permissionStatus, ClimatePermissionStatus.denied);
      expect(controller1.locationError, isNotNull);
      controller1.dispose();

      // Buka halaman lagi: tidak boleh otomatis memunculkan prompt izin terus-menerus.
      final adapterReopen = _FakeLocationPlatformAdapter(
        permission: LocationPermission.denied,
      );
      final controller2 = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: adapterReopen,
          httpClient: client,
        ),
        weatherService: ClimateWeatherService(client: client),
      );

      await controller2.initialize();
      expect(controller2.shouldShowPermissionRationale, isFalse);
      expect(adapterReopen.requestPermissionCalls, 0);
      expect(adapterReopen.getCoordinatesCalls, 0);
      controller2.dispose();
    },
  );

  test(
    'GPS disabled and deniedForever report accurate status without calling requestPermission',
    () async {
      final gpsOffAdapter = _FakeLocationPlatformAdapter(serviceEnabled: false);
      final gpsOffController = ClimateController(
        locationService: ClimateLocationService(platformAdapter: gpsOffAdapter),
      );
      await gpsOffController.initialize();
      expect(
        gpsOffController.permissionStatus,
        ClimatePermissionStatus.serviceDisabled,
      );
      expect(gpsOffAdapter.requestPermissionCalls, 0);
      expect(gpsOffAdapter.getCoordinatesCalls, 0);
      gpsOffController.dispose();

      final deniedForeverAdapter = _FakeLocationPlatformAdapter(
        permission: LocationPermission.deniedForever,
      );
      final deniedForeverController = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: deniedForeverAdapter,
        ),
      );
      await deniedForeverController.initialize();
      expect(
        deniedForeverController.permissionStatus,
        ClimatePermissionStatus.deniedForever,
      );
      expect(deniedForeverAdapter.requestPermissionCalls, 0);
      expect(deniedForeverAdapter.getCoordinatesCalls, 0);
      deniedForeverController.dispose();
    },
  );

  test(
    'Manual location persists across reopens, is never overwritten by GPS, and supports switching back to GPS',
    () async {
      final adapter = _FakeLocationPlatformAdapter(
        permission: LocationPermission.whileInUse,
      );
      final client = _mockWeatherAndGeoClient();

      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: adapter,
          httpClient: client,
        ),
        weatherService: ClimateWeatherService(client: client),
      );

      const malang = ManualLocationOption(
        id: 'id_malang',
        cityOrRegency: 'Kota Malang',
        province: 'Jawa Timur',
        latitude: -7.9666,
        longitude: 112.6326,
      );
      await controller.selectManualLocation(malang);
      expect(controller.activeMode, ClimateLocationMode.manual);
      expect(controller.activeLocation?.displayName, 'Kota Malang, Jawa Timur');
      controller.dispose();

      // Simulasikan halaman dibuka kembali: GPS tidak boleh menimpa Malang!
      final reopenAdapter = _FakeLocationPlatformAdapter(
        permission: LocationPermission.whileInUse,
        coordinates: const ClimateCoordinates(
          latitude: -6.1754,
          longitude: 106.8272,
        ),
        placemarks: const [
          Placemark(
            subAdministrativeArea: 'Jakarta Pusat',
            administrativeArea: 'DKI Jakarta',
          ),
        ],
      );
      final reopened = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: reopenAdapter,
          httpClient: client,
        ),
        weatherService: ClimateWeatherService(client: client),
      );

      await reopened.initialize();
      expect(reopened.activeMode, ClimateLocationMode.manual);
      expect(reopened.activeLocation?.cityOrRegency, 'Kota Malang');
      expect(reopenAdapter.getCoordinatesCalls, 0);

      // Pengguna menekan tombol kembali ke lokasi perangkat.
      await reopened.switchToDeviceLocation();
      expect(reopened.activeMode, ClimateLocationMode.autoDevice);
      expect(reopenAdapter.getCoordinatesCalls, 1);
      expect(reopened.activeLocation?.cityOrRegency, 'Jakarta Pusat');
      reopened.dispose();
    },
  );

  test('Manual search combines curated cities and Open-Meteo geocoding', () async {
    final service = ClimateLocationService(
      platformAdapter: _FakeLocationPlatformAdapter(),
      httpClient: _mockWeatherAndGeoClient(),
    );

    final results = await service.searchManualLocations('Lembang');
    expect(
      results.any((e) => e.cityOrRegency.toLowerCase().contains('lembang')),
      isTrue,
    );
    service.dispose();
  });

  test(
    'GPS read failure without valid lastKnownPosition throws ClimateLocationException cleanly',
    () async {
      final service = ClimateLocationService(
        platformAdapter: _FakeLocationPlatformAdapter(
          throwOnGetCoordinates: true,
        ),
        httpClient: _mockWeatherAndGeoClient(),
      );

      await expectLater(
        service.detectDeviceLocation(),
        throwsA(isA<ClimateLocationException>()),
      );
      service.dispose();
    },
  );

  test(
    'Primary timeout falls back to Android LocationManager before checking lastKnownPosition',
    () async {
      final adapter = _FakeLocationPlatformAdapter(
        timeoutOnGetCoordinates: true,
        locationManagerCoordinates: const ClimateCoordinates(
          latitude: -6.1157,
          longitude: 106.1543,
        ),
        placemarks: const [
          Placemark(
            subAdministrativeArea: 'Kota Serang',
            administrativeArea: 'Banten',
            country: 'Indonesia',
          ),
        ],
      );
      final service = ClimateLocationService(
        platformAdapter: adapter,
        httpClient: _mockWeatherAndGeoClient(),
      );

      final resolved = await service.detectDeviceLocation();
      expect(adapter.locationManagerCalls, 1);
      expect(adapter.lastKnownCalls, 0);
      expect(resolved.isLastKnownFallback, isFalse);
      expect(resolved.displayName, 'Kota Serang, Banten');
      expect(adapter.lastReverseGeocodeLat, -6.1157);
      expect(adapter.lastReverseGeocodeLon, 106.1543);
      service.dispose();
    },
  );

  test(
    'When both current position methods timeout, falls back to valid lastKnownPosition and uses exact coordinates for geocode and weather without persisting GPS coords or logging coordinates',
    () async {
      final now = DateTime(2026, 12, 1, 22, 30);
      final logs = <String>[];
      Uri? capturedWeatherUri;

      final client = MockClient((request) async {
        if (request.url.host == 'api.open-meteo.com') {
          capturedWeatherUri = request.url;
          return http.Response(
            jsonEncode({
              'current': {
                'time': '2026-12-01T22:30',
                'temperature_2m': 27.1,
                'relative_humidity_2m': 81,
                'precipitation_probability': 40,
                'wind_speed_10m': 7.5,
                'weather_code': 2,
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final adapter = _FakeLocationPlatformAdapter(
        timeoutOnGetCoordinates: true,
        timeoutOnLocationManager: true,
        locationManagerLastKnown: DevicePositionSnapshot(
          coordinates: const ClimateCoordinates(
            latitude: -6.1157,
            longitude: 106.1543,
          ),
          timestamp: now.subtract(const Duration(minutes: 5)),
          accuracyMeters: 12.0,
          isLastKnown: true,
        ),
        placemarks: const [
          Placemark(
            subAdministrativeArea: 'Kota Serang',
            administrativeArea: 'Banten',
            country: 'Indonesia',
          ),
        ],
      );

      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: adapter,
          httpClient: client,
          clock: () => now,
          diagnosticLogger: logs.add,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        clock: () => now,
      );

      await controller.initialize();

      expect(controller.locationError, isNull);
      expect(controller.activeLocation?.isLastKnownFallback, isTrue);
      expect(controller.activeLocation?.displayName, 'Kota Serang, Banten');
      expect(adapter.lastReverseGeocodeLat, -6.1157);
      expect(adapter.lastReverseGeocodeLon, 106.1543);
      expect(capturedWeatherUri?.queryParameters['latitude'], '-6.1157');
      expect(capturedWeatherUri?.queryParameters['longitude'], '106.1543');
      expect(controller.weatherData?.temperatureC, 27.1);

      // Pastikan log diagnostik tidak pernah mencetak koordinat presisi ataupun nama jalan.
      final joinedLogs = logs.join('\n');
      expect(joinedLogs, contains('Stage 1 timed out'));
      expect(joinedLogs, contains('Stage 2 timed out'));
      expect(joinedLogs, contains('accepted lastKnownPosition'));
      expect(joinedLogs.contains('106.1543'), isFalse);
      expect(joinedLogs.contains('-6.1157'), isFalse);

      // Pastikan koordinat GPS dari lastKnown tidak disimpan permanen ke SharedPreferences.
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('solaclimate_location_prefs') ?? '';
      expect(saved.contains('106.1543'), isFalse);
      expect(saved.contains('-6.1157'), isFalse);

      controller.dispose();
    },
  );

  test(
    'Expired or zero-origin lastKnownPosition is rejected and never replaced by fake/default coordinates',
    () async {
      final now = DateTime(2026, 12, 1, 22, 30);

      final expiredAdapter = _FakeLocationPlatformAdapter(
        timeoutOnGetCoordinates: true,
        timeoutOnLocationManager: true,
        fusedLastKnown: DevicePositionSnapshot(
          coordinates: const ClimateCoordinates(
            latitude: -6.1157,
            longitude: 106.1543,
          ),
          timestamp: now.subtract(const Duration(hours: 20)),
          accuracyMeters: 15.0,
          isLastKnown: true,
        ),
        locationManagerLastKnown: const DevicePositionSnapshot(
          coordinates: ClimateCoordinates(latitude: 0.0, longitude: 0.0),
          isLastKnown: true,
        ),
      );

      final service = ClimateLocationService(
        platformAdapter: expiredAdapter,
        clock: () => now,
      );

      await expectLater(
        service.detectDeviceLocation(),
        throwsA(
          isA<ClimateLocationException>().having(
            (e) => e.message,
            'message',
            contains('kedaluwarsa'),
          ),
        ),
      );
      service.dispose();
    },
  );
}
