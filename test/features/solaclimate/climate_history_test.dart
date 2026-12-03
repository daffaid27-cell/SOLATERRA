import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/services/climate_controller.dart';
import 'package:solaterra/features/solaclimate/services/climate_history_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_location_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_service.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_history_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'ClimateHistoryService starts empty, handles corrupt JSON safely, and never fabricates history',
    () async {
      const service = ClimateHistoryService();
      expect(await service.loadHistory(), isEmpty);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(ClimateHistoryService.storageKey, '{corrupt_json');
      expect(await service.loadHistory(), isEmpty);
    },
  );

  test(
    'ClimateHistoryService records real observations, deduplicates same day, computes day-to-day deltas, and omits raw GPS coordinates',
    () async {
      const service = ClimateHistoryService();

      final day1 = DateTime(2026, 12, 1, 10, 0);
      final day2 = DateTime(2026, 12, 2, 10, 0);

      await service.recordWeather(
        WeatherData(
          locationLabel: 'Kota Bandung, Jawa Barat',
          cityOrRegency: 'Kota Bandung',
          province: 'Jawa Barat',
          temperatureC: 23.0,
          humidityPercent: 78,
          precipitationMm: 1.5,
          precipitationProbabilityPercent: 40,
          windSpeedKmh: 8.5,
          weatherCode: 2,
          conditionLabel: 'Berawan Sebagian',
          observationTime: day1,
          fetchedAt: day1,
          dailyForecasts: [
            DailyWeatherForecast(
              date: day1,
              weatherCode: 2,
              conditionLabel: 'Berawan Sebagian',
              tempMinC: 18.0,
              tempMaxC: 27.0,
              humidityMeanPercent: 76,
              precipitationSumMm: 4.0,
              precipitationProbabilityMax: 45,
              windSpeedMaxKmh: 12.0,
            ),
          ],
        ),
      );

      // Hari ke-2 mencatat ulang 2 kali pada tanggal yang sama -> tidak boleh duplikat.
      await service.recordWeather(
        WeatherData(
          locationLabel: 'Kota Bandung, Jawa Barat',
          cityOrRegency: 'Kota Bandung',
          province: 'Jawa Barat',
          temperatureC: 25.0,
          humidityPercent: 72,
          precipitationMm: 0.0,
          precipitationProbabilityPercent: 15,
          windSpeedKmh: 11.0,
          weatherCode: 1,
          conditionLabel: 'Cerah Berawan',
          observationTime: day2,
          fetchedAt: day2,
        ),
      );
      final history = await service.recordWeather(
        WeatherData(
          locationLabel: 'Kota Bandung, Jawa Barat',
          cityOrRegency: 'Kota Bandung',
          province: 'Jawa Barat',
          temperatureC: 26.5,
          humidityPercent: 70,
          precipitationMm: 0.0,
          precipitationProbabilityPercent: 10,
          windSpeedKmh: 12.0,
          weatherCode: 0,
          conditionLabel: 'Cerah',
          observationTime: day2.add(const Duration(hours: 2)),
          fetchedAt: day2.add(const Duration(hours: 2)),
          dailyForecasts: [
            DailyWeatherForecast(
              date: day2,
              weatherCode: 0,
              conditionLabel: 'Cerah',
              tempMinC: 19.0,
              tempMaxC: 29.0,
              humidityMeanPercent: 68,
              precipitationSumMm: 0.5,
              precipitationProbabilityMax: 15,
              windSpeedMaxKmh: 14.0,
            ),
          ],
        ),
      );

      expect(history.length, 2);
      expect(history.first.dateKey, '2026-12-02');
      expect(history.first.temperatureC, 26.5);
      expect(history.first.precipitationMm, 0.0);
      expect(history.first.dailyPrecipitationSumMm, 0.5);

      final delta = ClimateHistoryService.computeDeltaFromPrevious(
        history,
        history.first,
      );
      expect(delta, isNotNull);
      expect(delta!.previousDateKey, '2026-12-01');
      expect(delta.temperatureDeltaC, 3.5);
      expect(delta.humidityDeltaPercent, -8);
      expect(delta.precipitationDeltaMm, -1.5);
      expect(delta.windSpeedDeltaKmh, 3.5);

      final prefs = await SharedPreferences.getInstance();
      final rawJson = prefs.getString(ClimateHistoryService.storageKey) ?? '';
      expect(rawJson.contains('latitude'), isFalse);
      expect(rawJson.contains('longitude'), isFalse);
    },
  );

  test(
    'API failure does not insert fake weather history entries',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'solaclimate_location_prefs',
        jsonEncode(
          const ClimateLocationPreferences(
            mode: ClimateLocationMode.manual,
            manualLocation: ManualLocationOption(
              id: 'id_serang',
              cityOrRegency: 'Kota Serang',
              province: 'Banten',
              latitude: -6.1157,
              longitude: 106.1543,
            ),
          ).toJson(),
        ),
      );

      final failingClient = MockClient(
        (_) async => http.Response('Service Unavailable', 503),
      );

      final controller = ClimateController(
        locationService: ClimateLocationService(httpClient: failingClient),
        weatherService: ClimateWeatherService(client: failingClient),
      );

      await controller.initialize();

      expect(controller.weatherData, isNull);
      expect(controller.weatherError, isNotNull);
      expect(controller.historyEntries, isEmpty);
      expect(controller.insights.isAvailable, isFalse);

      controller.dispose();
    },
  );

  test(
    'ClimateHistoryChartScale computes proportional °C bounds instead of 0–100 and legacy JSON history loads cleanly',
    () async {
      final narrowEntries = [
        WeatherHistoryEntry(
          dateKey: '2026-11-30',
          date: DateTime(2026, 11, 30),
          locationLabel: 'Kota Serang, Banten',
          temperatureC: 25.0,
          humidityPercent: 94,
          precipitationProbabilityPercent: 75,
          windSpeedKmh: 9.0,
          weatherCode: 3,
          conditionLabel: 'Berawan Tebal',
          recordedAt: DateTime(2026, 11, 30, 10, 0),
          dataSource: 'Open-Meteo (Data Aktual)',
        ),
        WeatherHistoryEntry(
          dateKey: '2026-12-01',
          date: DateTime(2026, 12, 1),
          locationLabel: 'Kota Serang, Banten',
          temperatureC: 27.5,
          humidityPercent: 86,
          precipitationProbabilityPercent: 40,
          windSpeedKmh: 11.0,
          weatherCode: 2,
          conditionLabel: 'Berawan Sebagian',
          recordedAt: DateTime(2026, 12, 1, 10, 0),
          dataSource: 'Open-Meteo (Data Aktual)',
        ),
      ];

      final narrowScale = ClimateHistoryChartScale.computeTemperatureYAxisRange(
        narrowEntries,
      );
      expect(narrowScale.minY, greaterThanOrEqualTo(20.0));
      expect(narrowScale.maxY, lessThanOrEqualTo(32.0));
      expect(narrowScale.maxY - narrowScale.minY, greaterThanOrEqualTo(8.0));
      expect(narrowScale.minY, lessThan(25.0));
      expect(narrowScale.maxY, greaterThan(27.5));

      final prefs = await SharedPreferences.getInstance();
      // Simulasi JSON lama tersimpan sebelum pembaruan UI.
      await prefs.setString(
        ClimateHistoryService.storageKey,
        jsonEncode([
          {
            'dateKey': '2026-11-29',
            'dateIso': '2026-11-29T00:00:00.000',
            'locationLabel': 'Kota Serang, Banten',
            'temperatureC': 25.4,
            'humidityPercent': 92,
            'precipitationProbabilityPercent': 60,
            'windSpeedKmh': 8.2,
            'weatherCode': 61,
            'conditionLabel': 'Hujan Ringan',
            'recordedAtIso': '2026-11-29T08:30:00.000',
          },
        ]),
      );

      const service = ClimateHistoryService();
      final loaded = await service.loadHistory();
      expect(loaded.length, 1);
      expect(loaded.first.temperatureC, 25.4);
      expect(loaded.first.humidityPercent, 92);
      expect(loaded.first.dataSource, 'Open-Meteo (Data Aktual)');

      // Tambah hari baru harus tetap mempertahankan data lama pengguna.
      final merged = await service.recordWeather(
        WeatherData(
          locationLabel: 'Kota Serang, Banten',
          cityOrRegency: 'Kota Serang',
          province: 'Banten',
          temperatureC: 27.0,
          humidityPercent: 84,
          precipitationMm: 0.0,
          precipitationProbabilityPercent: 20,
          windSpeedKmh: 9.0,
          weatherCode: 2,
          conditionLabel: 'Berawan Sebagian',
          observationTime: DateTime(2026, 11, 30, 9, 0),
          fetchedAt: DateTime(2026, 11, 30, 9, 0),
        ),
      );
      expect(merged.length, 2);
      expect(merged.map((e) => e.dateKey), containsAll(['2026-11-29', '2026-11-30']));
    },
  );

  test(
    'ClimateHistoryChartScale aligns bounds to interval across flat, medium, and wide temperature ranges',
    () {
      WeatherHistoryEntry entry(String key, DateTime date, double temp) =>
          WeatherHistoryEntry(
            dateKey: key,
            date: date,
            locationLabel: 'Kota Bandung, Jawa Barat',
            temperatureC: temp,
            humidityPercent: 75,
            precipitationProbabilityPercent: 20,
            windSpeedKmh: 8.0,
            weatherCode: 1,
            conditionLabel: 'Cerah Berawan',
            recordedAt: date,
            dataSource: 'Open-Meteo (Data Aktual)',
          );

      final flat = ClimateHistoryChartScale.computeTemperatureYAxisRange([
        entry('2026-11-01', DateTime(2026, 11, 1), 25.0),
        entry('2026-11-02', DateTime(2026, 11, 2), 25.0),
      ]);
      expect(flat.maxY - flat.minY, greaterThanOrEqualTo(8.0));
      expect((flat.maxY - flat.minY) % flat.interval, 0.0);

      final medium = ClimateHistoryChartScale.computeTemperatureYAxisRange([
        entry('2026-11-01', DateTime(2026, 11, 1), 19.5),
        entry('2026-11-02', DateTime(2026, 11, 2), 31.5),
      ]);
      expect(medium.minY, lessThan(19.5));
      expect(medium.maxY, greaterThan(31.5));
      expect(medium.minY % medium.interval, 0.0);
      expect(medium.maxY % medium.interval, 0.0);

      final wide = ClimateHistoryChartScale.computeTemperatureYAxisRange([
        entry('2026-11-01', DateTime(2026, 11, 1), 5.0),
        entry('2026-11-02', DateTime(2026, 11, 2), 40.0),
      ]);
      expect(wide.interval, 10.0);
      expect(wide.minY, lessThan(5.0));
      expect(wide.maxY, greaterThan(40.0));
      expect(wide.minY % wide.interval, 0.0);
      expect(wide.maxY % wide.interval, 0.0);
    },
  );

  test(
    'Concurrent ClimateHistoryService.recordWeather calls preserve all entries without data loss',
    () async {
      const service = ClimateHistoryService();
      WeatherData sample(DateTime dt, double temp) => WeatherData(
        locationLabel: 'Kota Bandung, Jawa Barat',
        cityOrRegency: 'Kota Bandung',
        province: 'Jawa Barat',
        temperatureC: temp,
        humidityPercent: 75,
        precipitationMm: 0.0,
        precipitationProbabilityPercent: 15,
        windSpeedKmh: 9.0,
        weatherCode: 1,
        conditionLabel: 'Cerah Berawan',
        observationTime: dt,
        fetchedAt: dt,
      );

      await Future.wait([
        service.recordWeather(sample(DateTime(2026, 11, 28, 10), 24.0)),
        service.recordWeather(sample(DateTime(2026, 11, 29, 10), 25.0)),
        service.recordWeather(sample(DateTime(2026, 11, 30, 10), 26.0)),
      ]);

      final loaded = await service.loadHistory();
      expect(loaded.length, 3);
      expect(
        loaded.map((e) => e.dateKey).toList(),
        ['2026-11-30', '2026-11-29', '2026-11-28'],
      );
    },
  );
}
