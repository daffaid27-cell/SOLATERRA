import 'dart:async';
import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/pages/solaclimate_page.dart';
import 'package:solaterra/features/solaclimate/services/climate_controller.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_location_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_service.dart';
import 'package:solaterra/main.dart';

class _TestLocationAdapter implements LocationPlatformAdapter {
  LocationPermission permission;
  bool timeoutAll;
  DevicePositionSnapshot? lastKnown;

  _TestLocationAdapter({
    this.permission = LocationPermission.whileInUse,
    this.timeoutAll = false,
  });

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<ClimateCoordinates> getCurrentCoordinates() async {
    if (timeoutAll) {
      throw TimeoutException('GPS timeout');
    }
    return const ClimateCoordinates(latitude: -6.9175, longitude: 107.6191);
  }

  @override
  Future<ClimateCoordinates> getCurrentCoordinatesViaLocationManager() async {
    if (timeoutAll) {
      throw TimeoutException('LocationManager timeout');
    }
    return const ClimateCoordinates(latitude: -6.9175, longitude: 107.6191);
  }

  @override
  Future<DevicePositionSnapshot?> getLastKnownPosition({
    bool forceAndroidLocationManager = false,
  }) async => lastKnown;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<List<Placemark>> reverseGeocode(
    double latitude,
    double longitude,
  ) async => const [
    Placemark(
      subAdministrativeArea: 'Kota Bandung',
      administrativeArea: 'Jawa Barat',
      country: 'Indonesia',
    ),
  ];
}

http.Client _mockWeatherHttpClient({
  double temp = 27.5,
  int humidity = 86,
  double precipMm = 10.5,
  int precip = 80,
  double wind = 14.2,
  int weatherCode = 65,
  double forecastPrecipSum = 8.0,
  int forecastWeatherCode = 1,
}) {
  return MockClient((request) async {
    if (request.url.host == 'api.open-meteo.com') {
      return http.Response(
        jsonEncode({
          'current': {
            'time': '2026-12-01T10:00',
            'temperature_2m': temp,
            'relative_humidity_2m': humidity,
            'precipitation': precipMm,
            'precipitation_probability': precip,
            'wind_speed_10m': wind,
            'weather_code': weatherCode,
          },
          'daily': {
            'time': ['2026-12-01', '2026-12-02'],
            'weather_code': [weatherCode, forecastWeatherCode],
            'temperature_2m_max': [29.0, 30.0],
            'temperature_2m_min': [20.0, 20.5],
            'relative_humidity_2m_mean': [humidity, 72],
            'precipitation_sum': [forecastPrecipSum, forecastPrecipSum],
            'precipitation_probability_max': [precip, 20],
            'wind_speed_10m_max': [16.0, 10.0],
          },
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

  testWidgets(
    'SolaclimatePage renders Cuaca & Alert, Analisis & Saran (7 commodities), and Riwayat tabs cleanly',
    (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      const historyService = ClimateHistoryService();
      await historyService.recordWeather(
        WeatherData(
          locationLabel: 'Kota Bandung, Jawa Barat',
          cityOrRegency: 'Kota Bandung',
          province: 'Jawa Barat',
          temperatureC: 24.0,
          humidityPercent: 78,
          precipitationMm: 1.0,
          precipitationProbabilityPercent: 30,
          windSpeedKmh: 9.0,
          weatherCode: 2,
          conditionLabel: 'Berawan Sebagian',
          observationTime: DateTime(2026, 11, 30, 10, 0),
          fetchedAt: DateTime(2026, 11, 30, 10, 0),
        ),
      );

      final client = _mockWeatherHttpClient();
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        historyService: historyService,
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      // Tab 1: Cuaca & Alert
      expect(find.text('Kota Bandung, Jawa Barat'), findsAtLeastNWidgets(1));
      expect(find.text('Weather Alert'), findsOneWidget);
      expect(find.text('Peringatan Hujan Lebat (Aktual)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Prakiraan Beberapa Hari'),
        200,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(find.text('27.5°C'), findsAtLeastNWidgets(1));
      expect(find.text('86%'), findsOneWidget);
      expect(find.text('14.2 km/j'), findsOneWidget);
      expect(find.text('Prakiraan Beberapa Hari'), findsOneWidget);

      // Tab 2: Analisis & Saran (7 komoditas Solanaceae + Crop Impact + Smart Recommendations)
      await tester.tap(find.text('Analisis & Saran'));
      await tester.pumpAndSettle();

      expect(find.text('Cabai Merah Besar'), findsAtLeastNWidgets(1));
      expect(find.text('Cabai Rawit'), findsOneWidget);
      expect(find.text('Tomat Determinate'), findsOneWidget);
      expect(find.text('Tomat Indeterminate'), findsOneWidget);
      expect(find.text('Terong Ungu'), findsOneWidget);
      expect(find.text('Kentang Konsumsi'), findsOneWidget);
      expect(find.text('Paprika'), findsOneWidget);

      expect(find.text('Crop Impact Analysis'), findsOneWidget);
      expect(find.textContaining('Aktual:'), findsOneWidget);
      expect(find.textContaining('Prakiraan:'), findsOneWidget);

      await tester.tap(find.text('Kentang Konsumsi'));
      await tester.pumpAndSettle();
      expect(find.text('Solanum tuberosum L.'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Dasar Ambang & Referensi Agronomi'),
        200,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      await tester.ensureVisible(
        find.text('Dasar Ambang & Referensi Agronomi'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dasar Ambang & Referensi Agronomi'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Ambang Berbasis Literatur'),
        150,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(find.text('Ambang Berbasis Literatur'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Standar Meteorologi BMKG & WMO'),
        150,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(find.text('Standar Meteorologi BMKG & WMO'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ambang Heuristik Agronomi'),
        150,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(find.text('Ambang Heuristik Agronomi'), findsOneWidget);
      expect(find.textContaining('Penulis/Lembaga:'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.text('Smart Farming Recommendation'),
        250,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(find.text('Smart Farming Recommendation'), findsOneWidget);
      expect(find.text('Pengaturan Penyiraman'), findsOneWidget);

      // Tab 3: Riwayat
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Tanggal Riwayat'), findsOneWidget);
      expect(find.text('Grafik Perubahan Suhu & Kelembapan'), findsOneWidget);
      expect(find.text('Tren Suhu Udara (°C)'), findsOneWidget);
      expect(find.text('24.0–27.5°C'), findsOneWidget);
      expect(find.text('Tren Kelembapan Relatif (%)'), findsOneWidget);
      expect(find.text('78–86%'), findsOneWidget);
      expect(find.byType(LineChart), findsNWidgets(2));
      expect(find.text('30/11/2026'), findsOneWidget);
      expect(find.text('Perubahan dibandingkan catatan tanggal 30/11/2026.'), findsOneWidget);
    },
  );

  testWidgets(
    'SolaclimatePage shows permission rationale when denied, allows manual search, and switches back to GPS button',
    (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final client = _mockWeatherHttpClient(humidity: 70, precip: 15, precipMm: 0);
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(
            permission: LocationPermission.denied,
          ),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Izin Lokasi untuk Cuaca Lokal'), findsOneWidget);
      await tester.tap(find.text('Pilih Lokasi Manual'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Yogyakarta');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kota Yogyakarta'));
      await tester.pumpAndSettle();

      expect(find.text('Mode: Lokasi Manual'), findsOneWidget);
      expect(
        find.text('Kota Yogyakarta, DI Yogyakarta'),
        findsAtLeastNWidgets(1),
      );
      expect(find.text('Gunakan Lokasi Perangkat'), findsOneWidget);
    },
  );

  testWidgets(
    'Expired weather blocks alerts, crop impact, and smart recommendations cleanly',
    (tester) async {
      var currentTime = DateTime(2026, 12, 1, 10, 0);
      final client = _mockWeatherHttpClient();
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: client,
          clock: () => currentTime,
        ),
        weatherService: ClimateWeatherService(
          client: client,
          clock: () => currentTime,
        ),
        clock: () => currentTime,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(
            controller: controller,
            clock: () => currentTime,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Peringatan Hujan Lebat (Aktual)'), findsOneWidget);

      currentTime = currentTime.add(const Duration(hours: 3));
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      controller.notifyListeners();
      await tester.pump();

      expect(find.text('Peringatan Hujan Lebat (Aktual)'), findsNothing);
      expect(find.textContaining('kedaluwarsa'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Analisis & Saran'));
      await tester.pumpAndSettle();

      expect(find.text('Crop Impact Analysis'), findsNothing);
      expect(find.text('Smart Farming Recommendation'), findsNothing);
      expect(find.textContaining('kedaluwarsa'), findsOneWidget);
    },
  );

  testWidgets(
    'When GPS and lastKnownPosition both fail, UI shows error banner with manual location option and empty history without fake records',
    (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final client = _mockWeatherHttpClient();
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(timeoutAll: true),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Waktu deteksi sinyal GPS habis'),
        findsOneWidget,
      );
      expect(find.text('Pilih Kota Manual'), findsOneWidget);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Cuaca Belum Tersedia'), findsOneWidget);
    },
  );

  testWidgets(
    'HomePage CLIMATE quick menu and CultivationPage SOLACLIMATE card navigate to SolaclimatePage',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MainNavigation()));
      await tester.pumpAndSettle();

      final climateQuickMenu = find.byKey(
        const Key('home_shortcut_solaclimate'),
      );
      await tester.scrollUntilVisible(
        climateQuickMenu,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('home_scroll_view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(climateQuickMenu);
      await tester.pump();
      await tester.tap(climateQuickMenu);
      await tester.pumpAndSettle();

      expect(find.byType(SolaclimatePage), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Budidaya'));
      await tester.pumpAndSettle();

      final solaclimateCard = find.byKey(
        const Key('cultivation_stage_solaclimate'),
      );
      await tester.scrollUntilVisible(
        solaclimateCard,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('cultivation_flow_list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(solaclimateCard);
      await tester.pump();
      await tester.tap(solaclimateCard);
      await tester.pumpAndSettle();

      expect(find.byType(SolaclimatePage), findsOneWidget);
    },
  );

  testWidgets(
    'When Weather History has fewer than 2 days recorded, shows clear message without fake chart points and matches actual weather values',
    (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final client = _mockWeatherHttpClient(
        temp: 27.5,
        humidity: 72,
        precipMm: 0.0,
        precip: 10,
        wind: 9.0,
        weatherCode: 1,
      );
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('0.0 mm/jam (10%)'),
        200,
        scrollable: find
            .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
            .first,
      );
      expect(find.text('0.0 mm/jam (10%)'), findsOneWidget);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      expect(find.text('01/12/2026'), findsOneWidget);
      expect(find.text('0.0 mm/jam (10%)'), findsOneWidget);
      expect(
        find.textContaining('Grafik membutuhkan minimal 2 hari data nyata'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'WMO 95 forecast with 7.2 mm/hari shows Badai Petir alert cleanly without labeling 7.2 mm/hari as Hujan Lebat',
    (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final client = _mockWeatherHttpClient(
        temp: 26.0,
        humidity: 75,
        precipMm: 0.0,
        precip: 15,
        wind: 9.0,
        weatherCode: 2,
        forecastPrecipSum: 7.2,
        forecastWeatherCode: 95,
      );
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Prakiraan Potensi Badai Petir'), findsOneWidget);
      expect(find.textContaining('Hujan Lebat'), findsNothing);
    },
  );

  testWidgets(
    'All three tabs render cleanly without overflow on narrow 360x640 phone screen with long weather labels and 8-day history charts',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime(2026, 12, 8, 10, 0);
      const historyService = ClimateHistoryService();
      for (var day = 1; day <= 7; day++) {
        final dt = DateTime(2026, 12, day, 10, 0);
        await historyService.recordWeather(
          WeatherData(
            locationLabel: 'Kabupaten Bandung (Lembang/Pangalengan), Jawa Barat',
            cityOrRegency: 'Kabupaten Bandung (Lembang/Pangalengan)',
            province: 'Jawa Barat',
            temperatureC: 21.0 + day * 0.8,
            humidityPercent: 72 + day * 2,
            precipitationMm: day.isEven ? 2.4 : 0.0,
            precipitationProbabilityPercent: 30 + day * 5,
            windSpeedKmh: 9.0 + day,
            weatherCode: 99,
            conditionLabel: 'Badai Petir dengan Hujan Es Lebat',
            observationTime: dt,
            fetchedAt: dt,
          ),
        );
      }

      final client = _mockWeatherHttpClient(
        temp: 28.4,
        humidity: 88,
        precipMm: 11.2,
        precip: 90,
        wind: 26.5,
        weatherCode: 99,
      );
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: client,
          clock: () => now,
        ),
        weatherService: ClimateWeatherService(client: client, clock: () => now),
        historyService: historyService,
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolaclimatePage(controller: controller, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Analisis & Saran'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      controller.dispose();
    },
  );

  testWidgets(
    'Disposing SolaclimatePage while async weather fetch is in flight does not throw use-after-dispose',
    (tester) async {
      final completer = Completer<http.Response>();
      final slowClient = MockClient((_) => completer.future);
      final controller = ClimateController(
        locationService: ClimateLocationService(
          platformAdapter: _TestLocationAdapter(),
          httpClient: slowClient,
        ),
        weatherService: ClimateWeatherService(client: slowClient),
      );

      await tester.pumpWidget(
        MaterialApp(home: SolaclimatePage(controller: controller)),
      );
      await tester.pump();

      // Simulasikan pengguna menutup halaman SOLACLIMATE saat permintaan jaringan masih berjalan.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      controller.dispose();
      completer.complete(
        http.Response(
          jsonEncode({
            'current': {
              'time': '2026-12-01T10:00',
              'temperature_2m': 25.0,
              'relative_humidity_2m': 70,
              'precipitation': 0.0,
              'precipitation_probability': 10,
              'wind_speed_10m': 8.0,
              'weather_code': 1,
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
