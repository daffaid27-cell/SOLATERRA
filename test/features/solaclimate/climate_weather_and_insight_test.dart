import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/services/climate_insight_service.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_analyzer.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_service.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

ResolvedClimateLocation _sampleLocation([String name = 'Kota Serang']) {
  return ResolvedClimateLocation(
    mode: ClimateLocationMode.manual,
    cityOrRegency: name,
    province: 'Banten',
    regionResolved: true,
    coordinates: const ClimateCoordinates(
      latitude: -6.1157,
      longitude: 106.1543,
    ),
    resolvedAt: DateTime(2026, 12, 1, 10, 0),
  );
}

WeatherData _makeWeather({
  required DateTime fetchedAt,
  String locationLabel = 'Kota Serang, Banten',
  double temp = 26.0,
  int humidity = 72,
  double? precipitationMm = 0.0,
  int rainProb = 20,
  double wind = 10.0,
  int weatherCode = 1,
  String conditionLabel = 'Cerah Berawan',
  List<DailyWeatherForecast> daily = const [],
}) {
  return WeatherData(
    locationLabel: locationLabel,
    cityOrRegency: 'Kota Serang',
    province: 'Banten',
    temperatureC: temp,
    humidityPercent: humidity,
    precipitationMm: precipitationMm,
    precipitationProbabilityPercent: rainProb,
    windSpeedKmh: wind,
    weatherCode: weatherCode,
    conditionLabel: conditionLabel,
    observationTime: fetchedAt,
    fetchedAt: fetchedAt,
    dailyForecasts: daily,
  );
}

void main() {
  test(
    'ClimateWeatherService parses current rainfall, humidity mean, and daily rain sum accurately',
    () async {
      final now = DateTime(2026, 12, 1, 10, 5);
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'current': {
              'time': '2026-12-01T10:00',
              'temperature_2m': 23.4,
              'relative_humidity_2m': 82,
              'precipitation': 3.2,
              'precipitation_probability': 65,
              'wind_speed_10m': 14.2,
              'weather_code': 61,
            },
            'daily': {
              'time': ['2026-12-01', '2026-12-02', '2026-12-03'],
              'weather_code': [61, 95, 1],
              'temperature_2m_max': [27.0, 26.2, 29.8],
              'temperature_2m_min': [18.5, 19.1, 19.4],
              'relative_humidity_2m_mean': [80, 88, 70],
              'precipitation_sum': [12.5, 42.0, 1.2],
              'precipitation_probability_max': [70, 90, 15],
              'wind_speed_10m_max': [18.5, 38.0, 11.0],
            },
          }),
          200,
        );
      });

      final service = ClimateWeatherService(client: client, clock: () => now);
      final weather = await service.fetchWeather(_sampleLocation());

      expect(weather.temperatureC, 23.4);
      expect(weather.humidityPercent, 82);
      expect(weather.precipitationMm, 3.2);
      expect(weather.precipitationProbabilityPercent, 65);
      expect(weather.windSpeedKmh, 14.2);
      expect(weather.conditionLabel, 'Hujan Ringan');
      expect(weather.dailyForecasts.length, 3);
      expect(weather.dailyForecasts[1].conditionLabel, 'Badai Petir');
      expect(weather.dailyForecasts[1].precipitationSumMm, 42.0);
      expect(weather.dailyForecasts[1].humidityMeanPercent, 88);

      service.dispose();
    },
  );

  test(
    'ClimateWeatherService throws without fabricating data on network, HTTP, timeout, or invalid JSON failures',
    () async {
      final location = _sampleLocation();

      final httpErrorService = ClimateWeatherService(
        client: MockClient((_) async => http.Response('error', 503)),
      );
      await expectLater(
        httpErrorService.fetchWeather(location),
        throwsA(isA<ClimateWeatherException>()),
      );
      httpErrorService.dispose();

      final offlineService = ClimateWeatherService(
        client: MockClient((_) async => throw const SocketException('offline')),
      );
      await expectLater(
        offlineService.fetchWeather(location),
        throwsA(isA<ClimateWeatherException>()),
      );
      offlineService.dispose();

      final timeoutService = ClimateWeatherService(
        client: MockClient((_) async => throw TimeoutException('timeout')),
      );
      await expectLater(
        timeoutService.fetchWeather(location),
        throwsA(isA<ClimateWeatherException>()),
      );
      timeoutService.dispose();

      final invalidPayloadService = ClimateWeatherService(
        client: MockClient((_) async => http.Response('{"current":{}}', 200)),
      );
      await expectLater(
        invalidPayloadService.fetchWeather(location),
        throwsA(isA<ClimateWeatherException>()),
      );
      invalidPayloadService.dispose();
    },
  );

  test(
    'ClimateInsightService refuses to generate alerts, crop impact, or recommendations when weather is null or expired',
    () {
      const insightService = ClimateInsightService();
      final fetchedAt = DateTime(2026, 12, 1, 8, 0);

      final missingResult = insightService.generateInsights(null);
      expect(missingResult.isAvailable, isFalse);
      expect(missingResult.alerts, isEmpty);
      expect(missingResult.cropImpact, isNull);
      expect(missingResult.recommendations, isEmpty);

      final expiredWeather = _makeWeather(fetchedAt: fetchedAt);
      final staleResult = insightService.generateInsights(
        expiredWeather,
        selectedCrop: SpaceCropId.cabaiMerahBesar,
        now: fetchedAt.add(const Duration(hours: 3)),
      );
      expect(staleResult.isAvailable, isFalse);
      expect(staleResult.unavailableReason, contains('kedaluwarsa'));
      expect(staleResult.alerts, isEmpty);
      expect(staleResult.cropImpact, isNull);
      expect(staleResult.recommendations, isEmpty);
    },
  );

  test(
    'Weather Alert detects heavy rain, extreme temperature, high humidity, and strong wind with Rendah/Sedang/Tinggi risk levels',
    () {
      const analyzer = ClimateWeatherAnalyzer();
      final now = DateTime(2026, 12, 1, 12, 0);

      final normalWeather = _makeWeather(
        fetchedAt: now,
        temp: 25.0,
        humidity: 70,
        precipitationMm: 0.0,
        rainProb: 15,
        wind: 10.0,
        weatherCode: 1,
      );
      expect(analyzer.analyzeAlerts(normalWeather, now: now), isEmpty);

      final extremeWeather = _makeWeather(
        fetchedAt: now,
        temp: 36.2,
        humidity: 91,
        precipitationMm: 12.0,
        rainProb: 90,
        wind: 42.0,
        weatherCode: 95,
        conditionLabel: 'Hujan Petir',
      );
      final alerts = analyzer.analyzeAlerts(extremeWeather, now: now);

      expect(
        alerts.any(
          (a) =>
              a.category == WeatherAlertCategory.hujanLebat &&
              a.riskLevel == AlertRiskLevel.tinggi &&
              a.reason.isNotEmpty,
        ),
        isTrue,
      );
      expect(
        alerts.any(
          (a) =>
              a.category == WeatherAlertCategory.suhuEkstrem &&
              a.riskLevel == AlertRiskLevel.tinggi,
        ),
        isTrue,
      );
      expect(
        alerts.any(
          (a) =>
              a.category == WeatherAlertCategory.kelembapanTinggi &&
              a.riskLevel == AlertRiskLevel.tinggi,
        ),
        isTrue,
      );
      expect(
        alerts.any(
          (a) =>
              a.category == WeatherAlertCategory.anginKencang &&
              a.riskLevel == AlertRiskLevel.tinggi,
        ),
        isTrue,
      );
    },
  );

  test(
    'Low rain probability with zero rainfall (even with upcoming light drizzle) does NOT produce Heavy Rain alert',
    () {
      const analyzer = ClimateWeatherAnalyzer();
      final now = DateTime(2026, 12, 1, 23, 15);

      // Meniru respons Open-Meteo Serang: saat ini 0.0 mm & peluang 6%,
      // sementara prakiraan besok hanya gerimis ringan 2.2 mm/hari meski peluang 94%.
      final lightWeather = _makeWeather(
        fetchedAt: now,
        temp: 26.2,
        humidity: 78,
        precipitationMm: 0.0,
        rainProb: 6,
        wind: 8.1,
        weatherCode: 3,
        conditionLabel: 'Berawan Tebal',
        daily: [
          DailyWeatherForecast(
            date: now,
            weatherCode: 53,
            conditionLabel: 'Gerimis',
            tempMinC: 24.4,
            tempMaxC: 31.0,
            humidityMeanPercent: 78,
            precipitationSumMm: 3.8,
            precipitationProbabilityMax: 96,
            windSpeedMaxKmh: 15.8,
          ),
          DailyWeatherForecast(
            date: now.add(const Duration(days: 1)),
            weatherCode: 53,
            conditionLabel: 'Gerimis',
            tempMinC: 24.7,
            tempMaxC: 31.0,
            humidityMeanPercent: 78,
            precipitationSumMm: 2.1,
            precipitationProbabilityMax: 94,
            windSpeedMaxKmh: 10.6,
          ),
        ],
      );

      final alerts = analyzer.analyzeAlerts(lightWeather, now: now);
      expect(
        alerts.any((a) => a.category == WeatherAlertCategory.hujanLebat),
        isFalse,
      );

      final impact = analyzer.analyzeCropImpact(
        lightWeather,
        SpaceCropId.cabaiMerahBesar,
        now: now,
      );
      expect(impact, isNotNull);
      expect(impact!.actualStatus, CropImpactStatus.kondusif);
    },
  );

  test(
    'Normal actual temperature with hot forecast creates Prakiraan-only alert and keeps actualStatus Kondusif vs forecastStatus Berisiko',
    () {
      const analyzer = ClimateWeatherAnalyzer();
      final now = DateTime(2026, 12, 1, 10, 0);

      final weather = _makeWeather(
        fetchedAt: now,
        temp: 26.0,
        humidity: 70,
        precipitationMm: 0.0,
        rainProb: 10,
        wind: 8.0,
        weatherCode: 1,
        daily: [
          DailyWeatherForecast(
            date: now,
            weatherCode: 1,
            conditionLabel: 'Cerah Berawan',
            tempMinC: 22.0,
            tempMaxC: 29.0,
            humidityMeanPercent: 70,
            precipitationSumMm: 0.0,
            precipitationProbabilityMax: 10,
            windSpeedMaxKmh: 10.0,
          ),
          DailyWeatherForecast(
            date: now.add(const Duration(days: 1)),
            weatherCode: 0,
            conditionLabel: 'Cerah',
            tempMinC: 24.0,
            tempMaxC: 35.5,
            humidityMeanPercent: 68,
            precipitationSumMm: 0.0,
            precipitationProbabilityMax: 5,
            windSpeedMaxKmh: 12.0,
          ),
        ],
      );

      final alerts = analyzer.analyzeAlerts(weather, now: now);
      final tempAlert = alerts.firstWhere(
        (a) => a.category == WeatherAlertCategory.suhuEkstrem,
      );
      expect(tempAlert.dataBasis, WeatherDataBasis.prakiraan);
      expect(tempAlert.riskLevel, AlertRiskLevel.tinggi);
      expect(tempAlert.title, 'Prakiraan Suhu Panas Ekstrem');
      expect(tempAlert.reason, contains('masih normal (26.0°C)'));
      expect(tempAlert.reason, contains('35.5°C'));

      final impact = analyzer.analyzeCropImpact(
        weather,
        SpaceCropId.cabaiMerahBesar,
        now: now,
      );
      expect(impact, isNotNull);
      expect(impact!.actualStatus, CropImpactStatus.kondusif);
      expect(impact.forecastStatus, CropImpactStatus.berisiko);
      expect(impact.overallStatus, CropImpactStatus.berisiko);
      expect(impact.forecastSummary, contains('35.5°C'));
    },
  );

  group('Crop Impact Analysis for all 7 Solanaceae commodities', () {
    const analyzer = ClimateWeatherAnalyzer();
    final now = DateTime(2026, 12, 1, 10, 0);

    for (final crop in SpaceCropId.values) {
      test(
        '${crop.displayName} evaluates optimal as Kondusif, extreme heat/storm as Berisiko, and stores agronomy references',
        () {
          final rule = ClimateAgronomyRules.ruleFor(crop);
          expect(rule.references, isNotEmpty);
          expect(rule.thresholdBasis, isNotEmpty);

          final midTemp = (rule.optimalTempMinC + rule.optimalTempMaxC) / 2.0;
          final midRh =
              ((rule.optimalHumidityMin + rule.optimalHumidityMax) / 2).round();

          final optimalWeather = _makeWeather(
            fetchedAt: now,
            temp: midTemp,
            humidity: midRh,
            precipitationMm: 0.0,
            rainProb: 10,
            wind: 8.0,
            weatherCode: 1,
            daily: [
              DailyWeatherForecast(
                date: now,
                weatherCode: 1,
                conditionLabel: 'Cerah Berawan',
                tempMinC: rule.optimalTempMinC,
                tempMaxC: rule.optimalTempMaxC,
                humidityMeanPercent: midRh,
                precipitationSumMm: 0.0,
                precipitationProbabilityMax: 15,
                windSpeedMaxKmh: 10.0,
              ),
              DailyWeatherForecast(
                date: now.add(const Duration(days: 1)),
                weatherCode: 1,
                conditionLabel: 'Cerah Berawan',
                tempMinC: rule.optimalTempMinC,
                tempMaxC: rule.optimalTempMaxC,
                humidityMeanPercent: midRh,
                precipitationSumMm: 0.0,
                precipitationProbabilityMax: 15,
                windSpeedMaxKmh: 10.0,
              ),
            ],
          );

          final kondusifResult = analyzer.analyzeCropImpact(
            optimalWeather,
            crop,
            now: now,
          );
          expect(kondusifResult, isNotNull);
          expect(kondusifResult!.overallStatus, CropImpactStatus.kondusif);
          expect(kondusifResult.actualStatus, CropImpactStatus.kondusif);
          expect(kondusifResult.forecastStatus, CropImpactStatus.kondusif);
          expect(
            kondusifResult.precautionNote.toLowerCase(),
            contains('bukan diagnosis bahwa tanaman sedang sakit'),
          );

          final riskyWeather = _makeWeather(
            fetchedAt: now,
            temp: rule.dangerTempHighC + 1.5,
            humidity: rule.highHumidityDanger + 2,
            precipitationMm: rule.currentRainDangerMm + 2.0,
            rainProb: 90,
            wind: rule.windDangerKmh + 5.0,
            weatherCode: 95,
            conditionLabel: 'Hujan Petir',
          );

          final riskyResult = analyzer.analyzeCropImpact(
            riskyWeather,
            crop,
            now: now,
          );
          expect(riskyResult, isNotNull);
          expect(riskyResult!.overallStatus, CropImpactStatus.berisiko);
          expect(riskyResult.actualStatus, CropImpactStatus.berisiko);
          expect(riskyResult.causingFactors.length, greaterThanOrEqualTo(4));
        },
      );
    }

    test(
      'Distinguishes Kondusif actual weather from Berisiko forecast weather',
      () {
        final weather = _makeWeather(
          fetchedAt: now,
          temp: 25.0,
          humidity: 70,
          precipitationMm: 0.0,
          rainProb: 15,
          wind: 10.0,
          daily: [
            DailyWeatherForecast(
              date: now,
              weatherCode: 1,
              conditionLabel: 'Cerah Berawan',
              tempMinC: 21,
              tempMaxC: 28,
              humidityMeanPercent: 72,
              precipitationSumMm: 1.0,
              precipitationProbabilityMax: 20,
              windSpeedMaxKmh: 12,
            ),
            DailyWeatherForecast(
              date: now.add(const Duration(days: 1)),
              weatherCode: 95,
              conditionLabel: 'Hujan Petir',
              tempMinC: 22,
              tempMaxC: 27,
              humidityMeanPercent: 92,
              precipitationSumMm: 48.0,
              precipitationProbabilityMax: 95,
              windSpeedMaxKmh: 38.0,
            ),
          ],
        );

        final impact = analyzer.analyzeCropImpact(
          weather,
          SpaceCropId.tomatIndeterminate,
          now: now,
        );

        expect(impact, isNotNull);
        expect(impact!.actualStatus, CropImpactStatus.kondusif);
        expect(impact.forecastStatus, CropImpactStatus.berisiko);
        expect(impact.overallStatus, CropImpactStatus.berisiko);
      },
    );
  });

  test(
    'Smart Farming Recommendation covers all 6 categories with action, reason, timing, priority, and location context',
    () {
      const service = ClimateInsightService();
      final now = DateTime(2026, 12, 1, 9, 0);
      final weather = _makeWeather(
        fetchedAt: now,
        locationLabel: 'Kabupaten Garut, Jawa Barat',
        temp: 33.5,
        humidity: 86,
        precipitationMm: 4.0,
        rainProb: 75,
        wind: 26.0,
        weatherCode: 63,
        conditionLabel: 'Hujan Sedang',
      );

      final bundle = service.generateInsights(
        weather,
        selectedCrop: SpaceCropId.paprika,
        now: now,
      );

      expect(bundle.isAvailable, isTrue);
      expect(bundle.recommendations.length, 6);
      final categories = bundle.recommendations.map((r) => r.category).toSet();
      expect(categories, containsAll(RecommendationCategory.values));

      for (final rec in bundle.recommendations) {
        expect(rec.action.trim(), isNotEmpty);
        expect(rec.reason.trim(), isNotEmpty);
        expect(rec.suggestedTiming.trim(), isNotEmpty);
      }

      expect(
        bundle.recommendations.any(
          (r) => r.reason.contains('Kabupaten Garut, Jawa Barat'),
        ),
        isTrue,
      );
    },
  );

  group('BMKG rainfall classification & Open-Meteo WMO code corrections', () {
    const analyzer = ClimateWeatherAnalyzer();
    final now = DateTime(2026, 12, 1, 10, 0);

    test(
      'Open-Meteo WMO codes 95, 96, 97, 99 and rain codes map accurately',
      () {
        expect(WeatherData.mapWmoCodeToIndonesian(95), 'Badai Petir');
        expect(
          WeatherData.mapWmoCodeToIndonesian(96),
          'Badai Petir dengan Hujan Es Ringan',
        );
        expect(WeatherData.mapWmoCodeToIndonesian(97), 'Badai Petir Kuat');
        expect(
          WeatherData.mapWmoCodeToIndonesian(99),
          'Badai Petir dengan Hujan Es Lebat',
        );
        expect(WeatherData.mapWmoCodeToIndonesian(61), 'Hujan Ringan');
        expect(WeatherData.mapWmoCodeToIndonesian(63), 'Hujan Sedang');
        expect(WeatherData.mapWmoCodeToIndonesian(65), 'Hujan Lebat');
        expect(WeatherData.mapWmoCodeToIndonesian(80), 'Hujan Lokal Ringan');
        expect(
          WeatherData.mapWmoCodeToIndonesian(81),
          'Hujan Lokal Sedang–Lebat',
        );
        expect(
          WeatherData.mapWmoCodeToIndonesian(82),
          'Hujan Lokal Deras',
        );
      },
    );

    test(
      'BMKG daily and hourly rainfall intervals are strictly non-overlapping',
      () {
        // Daily (mm/hari): <0.5, [0.5, 20.0), [20.0, 50.0), [50.0, 100.0], >100.0
        expect(
          WeatherData.classifyDailyRainfallBmkg(0.0),
          BmkgRainIntensity.tidakHujan,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(0.49),
          BmkgRainIntensity.tidakHujan,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(0.5),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(7.2),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(19.99),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(20.0),
          BmkgRainIntensity.sedang,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(49.99),
          BmkgRainIntensity.sedang,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(50.0),
          BmkgRainIntensity.lebat,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(100.0),
          BmkgRainIntensity.lebat,
        );
        expect(
          WeatherData.classifyDailyRainfallBmkg(100.1),
          BmkgRainIntensity.sangatLebat,
        );

        // Hourly (mm/jam): <1.0, [1.0, 5.0), [5.0, 10.0), [10.0, 20.0], >20.0
        expect(
          WeatherData.classifyHourlyRainfallBmkg(0.0),
          BmkgRainIntensity.tidakHujan,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(0.99),
          BmkgRainIntensity.tidakHujan,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(1.0),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(3.5),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(4.99),
          BmkgRainIntensity.ringan,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(5.0),
          BmkgRainIntensity.sedang,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(9.99),
          BmkgRainIntensity.sedang,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(10.0),
          BmkgRainIntensity.lebat,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(20.0),
          BmkgRainIntensity.lebat,
        );
        expect(
          WeatherData.classifyHourlyRainfallBmkg(20.1),
          BmkgRainIntensity.sangatLebat,
        );
      },
    );

    test(
      'WMO 95 with 7.2 mm/day triggers Badai Petir alert (Sedang) without labeling 7.2 mm/day as Hujan Lebat',
      () {
        final weather = _makeWeather(
          fetchedAt: now,
          temp: 27.0,
          humidity: 76,
          precipitationMm: 0.0,
          rainProb: 15,
          wind: 10.0,
          weatherCode: 2,
          daily: [
            DailyWeatherForecast(
              date: now,
              weatherCode: 2,
              conditionLabel: 'Berawan Sebagian',
              tempMinC: 23.0,
              tempMaxC: 30.0,
              humidityMeanPercent: 75,
              precipitationSumMm: 1.0,
              precipitationProbabilityMax: 20,
              windSpeedMaxKmh: 12.0,
            ),
            DailyWeatherForecast(
              date: now.add(const Duration(days: 1)),
              weatherCode: 95,
              conditionLabel: 'Badai Petir',
              tempMinC: 23.0,
              tempMaxC: 29.0,
              humidityMeanPercent: 78,
              precipitationSumMm: 7.2,
              precipitationProbabilityMax: 85,
              windSpeedMaxKmh: 18.0,
            ),
          ],
        );

        final alerts = analyzer.analyzeAlerts(weather, now: now);
        expect(
          alerts.any((a) => a.category == WeatherAlertCategory.hujanLebat),
          isFalse,
        );
        expect(
          alerts.any((a) => a.category == WeatherAlertCategory.hujanSedang),
          isFalse,
        );

        final stormAlert = alerts.firstWhere(
          (a) => a.category == WeatherAlertCategory.badaiPetir,
        );
        expect(stormAlert.riskLevel, AlertRiskLevel.sedang);
        expect(stormAlert.dataBasis, WeatherDataBasis.prakiraan);
        expect(stormAlert.title, 'Prakiraan Potensi Badai Petir');
        expect(stormAlert.reason, contains('7.2 mm/hari'));
        expect(stormAlert.reason, contains('BMKG: Hujan Ringan'));
      },
    );

    test(
      'WMO 96, 97, and 99 trigger Tinggi Badai Petir alert separately from rainfall volume, while 55 mm/day triggers Hujan Lebat',
      () {
        for (final code in [96, 97, 99]) {
          final stormWeather = _makeWeather(
            fetchedAt: now,
            temp: 26.0,
            humidity: 75,
            precipitationMm: 0.0,
            rainProb: 20,
            wind: 10.0,
            weatherCode: code,
            conditionLabel: WeatherData.mapWmoCodeToIndonesian(code),
          );
          final alerts = analyzer.analyzeAlerts(stormWeather, now: now);
          final storm = alerts.firstWhere(
            (a) => a.category == WeatherAlertCategory.badaiPetir,
          );
          expect(storm.riskLevel, AlertRiskLevel.tinggi);
          expect(
            alerts.any((a) => a.category == WeatherAlertCategory.hujanLebat),
            isFalse,
          );
        }

        final heavyRainForecast = _makeWeather(
          fetchedAt: now,
          temp: 26.0,
          humidity: 75,
          precipitationMm: 0.0,
          rainProb: 15,
          wind: 10.0,
          weatherCode: 1,
          daily: [
            DailyWeatherForecast(
              date: now,
              weatherCode: 1,
              conditionLabel: 'Cerah Berawan',
              tempMinC: 22.0,
              tempMaxC: 29.0,
              humidityMeanPercent: 72,
              precipitationSumMm: 0.0,
              precipitationProbabilityMax: 15,
              windSpeedMaxKmh: 10.0,
            ),
            DailyWeatherForecast(
              date: now.add(const Duration(days: 1)),
              weatherCode: 65,
              conditionLabel: 'Hujan Lebat',
              tempMinC: 22.0,
              tempMaxC: 28.0,
              humidityMeanPercent: 78,
              precipitationSumMm: 55.0,
              precipitationProbabilityMax: 90,
              windSpeedMaxKmh: 16.0,
            ),
          ],
        );
        final heavyAlerts = analyzer.analyzeAlerts(heavyRainForecast, now: now);
        expect(
          heavyAlerts.any(
            (a) =>
                a.category == WeatherAlertCategory.hujanLebat &&
                a.riskLevel == AlertRiskLevel.tinggi &&
                a.dataBasis == WeatherDataBasis.prakiraan,
          ),
          isTrue,
        );
      },
    );

    test(
      'Actual and forecast temperature/humidity evaluations are symmetric (including dry air & borderline heat)',
      () {
        for (final crop in SpaceCropId.values) {
          final rule = ClimateAgronomyRules.ruleFor(crop);
          final warmAttentionTemp = (rule.optimalTempMaxC + rule.dangerTempHighC) / 2.0;
          final midTemp = (rule.optimalTempMinC + rule.optimalTempMaxC) / 2.0;
          final midRh =
              ((rule.optimalHumidityMin + rule.optimalHumidityMax) / 2).round();
          final dryRh = rule.optimalHumidityMin - 8;

          // Actual warm attention vs Forecast warm attention
          final todaySafeDay = DailyWeatherForecast(
            date: now,
            weatherCode: 1,
            conditionLabel: 'Cerah',
            tempMinC: rule.optimalTempMinC,
            tempMaxC: rule.optimalTempMaxC,
            humidityMeanPercent: midRh,
            precipitationSumMm: 0.0,
            precipitationProbabilityMax: 10,
            windSpeedMaxKmh: 8.0,
          );
          final actualWarmWeather = _makeWeather(
            fetchedAt: now,
            temp: warmAttentionTemp,
            humidity: midRh,
            precipitationMm: 0.0,
            rainProb: 10,
            wind: 8.0,
            daily: [
              todaySafeDay,
              DailyWeatherForecast(
                date: now.add(const Duration(days: 1)),
                weatherCode: 1,
                conditionLabel: 'Cerah',
                tempMinC: rule.optimalTempMinC,
                tempMaxC: rule.optimalTempMaxC,
                humidityMeanPercent: midRh,
                precipitationSumMm: 0.0,
                precipitationProbabilityMax: 10,
                windSpeedMaxKmh: 8.0,
              ),
            ],
          );
          final forecastWarmWeather = _makeWeather(
            fetchedAt: now,
            temp: midTemp,
            humidity: midRh,
            precipitationMm: 0.0,
            rainProb: 10,
            wind: 8.0,
            daily: [
              todaySafeDay,
              DailyWeatherForecast(
                date: now.add(const Duration(days: 1)),
                weatherCode: 1,
                conditionLabel: 'Cerah',
                tempMinC: rule.optimalTempMinC,
                tempMaxC: warmAttentionTemp,
                humidityMeanPercent: midRh,
                precipitationSumMm: 0.0,
                precipitationProbabilityMax: 10,
                windSpeedMaxKmh: 8.0,
              ),
            ],
          );

          final actWarmImpact = analyzer.analyzeCropImpact(
            actualWarmWeather,
            crop,
            now: now,
          )!;
          final fcWarmImpact = analyzer.analyzeCropImpact(
            forecastWarmWeather,
            crop,
            now: now,
          )!;
          expect(actWarmImpact.actualStatus, CropImpactStatus.perluPerhatian);
          expect(fcWarmImpact.forecastStatus, CropImpactStatus.perluPerhatian);

          // Forecast dry humidity (< optimalHumidityMin) is detected just like actual dry humidity
          final dryForecastWeather = _makeWeather(
            fetchedAt: now,
            temp: midTemp,
            humidity: midRh,
            precipitationMm: 0.0,
            rainProb: 10,
            wind: 8.0,
            daily: [
              todaySafeDay,
              DailyWeatherForecast(
                date: now.add(const Duration(days: 1)),
                weatherCode: 1,
                conditionLabel: 'Cerah',
                tempMinC: rule.optimalTempMinC,
                tempMaxC: rule.optimalTempMaxC,
                humidityMeanPercent: dryRh,
                precipitationSumMm: 0.0,
                precipitationProbabilityMax: 10,
                windSpeedMaxKmh: 8.0,
              ),
            ],
          );
          final dryImpact = analyzer.analyzeCropImpact(
            dryForecastWeather,
            crop,
            now: now,
          )!;
          expect(dryImpact.actualStatus, CropImpactStatus.kondusif);
          expect(dryImpact.forecastStatus, CropImpactStatus.perluPerhatian);
        }
      },
    );

    test(
      'Forecast with >= 4 simultaneous hazard triggers lists all triggers without truncation and separates literature vs heuristic notes',
      () {
        final multiHazardWeather = _makeWeather(
          fetchedAt: now,
          temp: 25.0,
          humidity: 70,
          precipitationMm: 0.0,
          rainProb: 10,
          wind: 8.0,
          daily: [
            DailyWeatherForecast(
              date: now,
              weatherCode: 1,
              conditionLabel: 'Cerah Berawan',
              tempMinC: 21.0,
              tempMaxC: 28.0,
              humidityMeanPercent: 72,
              precipitationSumMm: 0.0,
              precipitationProbabilityMax: 10,
              windSpeedMaxKmh: 10.0,
            ),
            DailyWeatherForecast(
              date: now.add(const Duration(days: 1)),
              weatherCode: 65,
              conditionLabel: 'Hujan Lebat',
              tempMinC: 24.0,
              tempMaxC: 36.0,
              humidityMeanPercent: 93,
              precipitationSumMm: 55.0,
              precipitationProbabilityMax: 95,
              windSpeedMaxKmh: 38.0,
            ),
            DailyWeatherForecast(
              date: now.add(const Duration(days: 2)),
              weatherCode: 95,
              conditionLabel: 'Badai Petir',
              tempMinC: 23.0,
              tempMaxC: 29.0,
              humidityMeanPercent: 78,
              precipitationSumMm: 7.2,
              precipitationProbabilityMax: 85,
              windSpeedMaxKmh: 16.0,
            ),
          ],
        );

        final impact = analyzer.analyzeCropImpact(
          multiHazardWeather,
          SpaceCropId.cabaiMerahBesar,
          now: now,
        )!;

        expect(impact.actualStatus, CropImpactStatus.kondusif);
        expect(impact.forecastStatus, CropImpactStatus.berisiko);
        final forecastFactor = impact.causingFactors.firstWhere(
          (f) => f.dataBasis == WeatherDataBasis.prakiraan,
        );
        expect(
          forecastFactor.observedValue.split(', ').length,
          greaterThanOrEqualTo(5),
        );
        expect(forecastFactor.observedValue, contains('36.0°C'));
        expect(forecastFactor.observedValue, contains('55.0 mm/hari'));
        expect(forecastFactor.observedValue, contains('93%'));
        expect(forecastFactor.observedValue, contains('38 km/j'));
        expect(forecastFactor.observedValue, contains('badai petir'));
        expect(impact.forecastSummary, contains('36.0°C'));
        expect(impact.forecastSummary, contains('55.0 mm/hari'));
        expect(impact.forecastSummary, contains('93%'));
        expect(impact.forecastSummary, contains('38 km/j'));
        expect(impact.forecastSummary, contains('badai petir'));
        expect(impact.literatureThresholdNote, isNotEmpty);
        expect(impact.heuristicThresholdNote, isNotEmpty);
        expect(
          impact.heuristicThresholdNote.toLowerCase(),
          contains('heuristik'),
        );
        expect(impact.meteorologyStandardNote, contains('BMKG'));
      },
    );

    test(
      'All 7 commodities retain complete traceable references separating literature, BMKG/WMO, and unverified/heuristic thresholds',
      () {
        for (final crop in SpaceCropId.values) {
          final rule = ClimateAgronomyRules.ruleFor(crop);
          expect(rule.literatureThresholdNote, isNotEmpty);
          expect(rule.meteorologyStandardNote, contains('BMKG'));
          expect(rule.heuristicThresholdNote, isNotEmpty);
          expect(rule.references, isNotEmpty);
          for (final ref in rule.references) {
            expect(ref.authors.trim(), isNotEmpty);
            expect(ref.sourceTitle.trim(), isNotEmpty);
            expect(ref.publisher.trim(), isNotEmpty);
            expect(ref.verificationNote.trim(), isNotEmpty);
            expect(ref.keyBasis.trim(), isNotEmpty);
          }
        }
      },
    );
  });
}
