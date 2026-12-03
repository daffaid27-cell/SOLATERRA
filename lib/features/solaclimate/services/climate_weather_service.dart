import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';

/// Pengecualian terstruktur saat pengambilan data cuaca aktual gagal.
class ClimateWeatherException implements Exception {
  final String message;

  const ClimateWeatherException(this.message);

  @override
  String toString() => message;
}

/// Layanan cuaca aktual menggunakan Open-Meteo Forecast API.
///
/// Tidak pernah mengarang atau mensimulasikan angka cuaca ketika jaringan
/// gagal atau respons tidak valid.
class ClimateWeatherService {
  static const Duration defaultTimeout = Duration(seconds: 12);

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;
  final DateTime Function() _clock;

  ClimateWeatherService({
    http.Client? client,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _clock = clock ?? DateTime.now;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Mengambil data cuaca saat ini dan prakiraan beberapa hari berdasarkan [location].
  Future<WeatherData> fetchWeather(ResolvedClimateLocation location) async {
    if (!location.coordinates.isValid) {
      throw const ClimateWeatherException(
        'Koordinat lokasi tidak valid untuk mengambil data cuaca.',
      );
    }

    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': location.coordinates.latitude.toStringAsFixed(4),
      'longitude': location.coordinates.longitude.toStringAsFixed(4),
      'current':
          'temperature_2m,relative_humidity_2m,precipitation,precipitation_probability,wind_speed_10m,weather_code',
      'daily':
          'weather_code,temperature_2m_max,temperature_2m_min,relative_humidity_2m_mean,precipitation_sum,precipitation_probability_max,wind_speed_10m_max',
      'timezone': 'auto',
      'forecast_days': '7',
    });

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const ClimateWeatherException(
        'Waktu permintaan data cuaca habis. Periksa koneksi internet dan coba lagi.',
      );
    } on SocketException {
      throw const ClimateWeatherException(
        'Tidak ada koneksi internet untuk mengambil data cuaca aktual.',
      );
    } on http.ClientException {
      throw const ClimateWeatherException(
        'Gagal terhubung ke layanan cuaca. Periksa koneksi internet Anda.',
      );
    }

    if (response.statusCode != 200) {
      throw ClimateWeatherException(
        'Layanan cuaca mengembalikan status ${response.statusCode}. Coba lagi beberapa saat lagi.',
      );
    }

    return parseOpenMeteoResponse(
      rawBody: response.body,
      location: location,
      fetchedAt: _clock(),
    );
  }

  /// Memvalidasi dan memetakan respons JSON Open-Meteo ke [WeatherData].
  static WeatherData parseOpenMeteoResponse({
    required String rawBody,
    required ResolvedClimateLocation location,
    required DateTime fetchedAt,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawBody);
    } catch (_) {
      throw const ClimateWeatherException(
        'Format respons layanan cuaca tidak valid.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const ClimateWeatherException(
        'Struktur data layanan cuaca tidak sesuai.',
      );
    }

    final current = decoded['current'];
    if (current is! Map) {
      throw const ClimateWeatherException(
        'Data cuaca saat ini tidak tersedia dari layanan cuaca.',
      );
    }

    final temperature = (current['temperature_2m'] as num?)?.toDouble();
    final humidity = (current['relative_humidity_2m'] as num?)?.round();
    final precipMm = (current['precipitation'] as num?)?.toDouble();
    final precipProb = (current['precipitation_probability'] as num?)?.round();
    final windSpeed = (current['wind_speed_10m'] as num?)?.toDouble();
    final weatherCode = (current['weather_code'] as num?)?.round();

    if (temperature == null ||
        !temperature.isFinite ||
        humidity == null ||
        precipProb == null ||
        windSpeed == null ||
        !windSpeed.isFinite ||
        weatherCode == null) {
      throw const ClimateWeatherException(
        'Data cuaca aktual tidak lengkap dari server.',
      );
    }

    final observationTime =
        DateTime.tryParse((current['time'] as String?) ?? '') ?? fetchedAt;

    final forecasts = _parseDailyForecasts(decoded['daily']);

    return WeatherData(
      locationLabel: location.displayName,
      cityOrRegency: location.cityOrRegency,
      province: location.province,
      temperatureC: double.parse(temperature.toStringAsFixed(1)),
      humidityPercent: humidity.clamp(0, 100),
      precipitationMm: precipMm != null && precipMm.isFinite && precipMm >= 0
          ? double.parse(precipMm.toStringAsFixed(2))
          : null,
      precipitationProbabilityPercent: precipProb.clamp(0, 100),
      windSpeedKmh: double.parse(windSpeed.toStringAsFixed(1)),
      weatherCode: weatherCode,
      conditionLabel: WeatherData.mapWmoCodeToIndonesian(weatherCode),
      observationTime: observationTime,
      fetchedAt: fetchedAt,
      dailyForecasts: forecasts,
    );
  }

  static List<DailyWeatherForecast> _parseDailyForecasts(Object? rawDaily) {
    if (rawDaily is! Map) return const [];
    final times = rawDaily['time'];
    final codes = rawDaily['weather_code'];
    final maxTemps = rawDaily['temperature_2m_max'];
    final minTemps = rawDaily['temperature_2m_min'];
    final humidityMeans = rawDaily['relative_humidity_2m_mean'];
    final precipSums = rawDaily['precipitation_sum'];
    final precipMax = rawDaily['precipitation_probability_max'];
    final windMax = rawDaily['wind_speed_10m_max'];

    if (times is! List ||
        codes is! List ||
        maxTemps is! List ||
        minTemps is! List ||
        precipMax is! List ||
        windMax is! List) {
      return const [];
    }

    final count = [
      times.length,
      codes.length,
      maxTemps.length,
      minTemps.length,
      precipMax.length,
      windMax.length,
    ].reduce((a, b) => a < b ? a : b);

    final forecasts = <DailyWeatherForecast>[];
    for (var i = 0; i < count; i++) {
      final date = DateTime.tryParse('${times[i]}');
      final code = (codes[i] as num?)?.round();
      final tMax = (maxTemps[i] as num?)?.toDouble();
      final tMin = (minTemps[i] as num?)?.toDouble();
      final rainProb = (precipMax[i] as num?)?.round();
      final wind = (windMax[i] as num?)?.toDouble();

      if (date == null ||
          code == null ||
          tMax == null ||
          tMin == null ||
          rainProb == null ||
          wind == null) {
        continue;
      }

      int? humidityMean;
      if (humidityMeans is List && i < humidityMeans.length) {
        humidityMean = (humidityMeans[i] as num?)?.round().clamp(0, 100);
      }

      double? precipSum;
      if (precipSums is List && i < precipSums.length) {
        final rawSum = (precipSums[i] as num?)?.toDouble();
        if (rawSum != null && rawSum.isFinite && rawSum >= 0) {
          precipSum = double.parse(rawSum.toStringAsFixed(1));
        }
      }

      forecasts.add(
        DailyWeatherForecast(
          date: date,
          weatherCode: code,
          conditionLabel: WeatherData.mapWmoCodeToIndonesian(code),
          tempMinC: double.parse(tMin.toStringAsFixed(1)),
          tempMaxC: double.parse(tMax.toStringAsFixed(1)),
          humidityMeanPercent: humidityMean,
          precipitationSumMm: precipSum,
          precipitationProbabilityMax: rainProb.clamp(0, 100),
          windSpeedMaxKmh: double.parse(wind.toStringAsFixed(1)),
        ),
      );
    }
    return forecasts;
  }
}
