import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';

/// Layanan penyimpanan lokal riwayat cuaca harian SOLACLIMATE.
///
/// Hanya menyimpan observasi cuaca nyata yang berhasil diterima dari API cuaca,
/// tanpa koordinat GPS presisi dan tanpa pernah menghasilkan data historis palsu.
class ClimateHistoryService {
  static const String storageKey = 'solaclimate_weather_history_v1';
  static const int maxStoredEntries = 30;
  static Future<void>? _inFlightWrite;

  final Future<SharedPreferences> Function() _prefsProvider;

  const ClimateHistoryService({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static int _compareEntriesDesc(WeatherHistoryEntry a, WeatherHistoryEntry b) {
    final dateCompare = b.date.compareTo(a.date);
    if (dateCompare != 0) return dateCompare;
    return b.recordedAt.compareTo(a.recordedAt);
  }

  /// Memuat seluruh entri riwayat cuaca yang valid, diurutkan dari tanggal terbaru.
  Future<List<WeatherHistoryEntry>> loadHistory() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return const [];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }

      final entries = <WeatherHistoryEntry>[];
      for (final item in decoded) {
        final parsed = WeatherHistoryEntry.fromJson(item);
        if (parsed != null) {
          entries.add(parsed);
        }
      }

      entries.sort(_compareEntriesDesc);
      return entries;
    } catch (_) {
      return const [];
    }
  }

  /// Mencatat [weather] nyata ke riwayat harian jika metriknya valid.
  ///
  /// Menggabungkan entri pada tanggal dan lokasi yang sama agar pemuatan ulang
  /// hari ini memperbarui observasi hari berjalan tanpa menggandakan entri palsu.
  Future<List<WeatherHistoryEntry>> recordWeather(WeatherData weather) async {
    while (_inFlightWrite != null) {
      await _inFlightWrite;
    }
    final completer = Completer<void>();
    _inFlightWrite = completer.future;
    try {
      return await _recordWeatherSerialized(weather);
    } finally {
      if (identical(_inFlightWrite, completer.future)) {
        _inFlightWrite = null;
      }
      completer.complete();
    }
  }

  Future<List<WeatherHistoryEntry>> _recordWeatherSerialized(
    WeatherData weather,
  ) async {
    if (!weather.hasValidMetrics) {
      return loadHistory();
    }

    final existing = await loadHistory();
    final obsDate = DateTime(
      weather.observationTime.year,
      weather.observationTime.month,
      weather.observationTime.day,
    );
    final dateKey = WeatherHistoryEntry.formatDateKey(obsDate);

    DailyWeatherForecast? matchingDaily;
    for (final d in weather.dailyForecasts) {
      if (WeatherHistoryEntry.formatDateKey(d.date) == dateKey) {
        matchingDaily = d;
        break;
      }
    }

    final newEntry = WeatherHistoryEntry(
      dateKey: dateKey,
      date: obsDate,
      locationLabel: weather.locationLabel,
      temperatureC: weather.temperatureC,
      tempMinC: matchingDaily?.tempMinC,
      tempMaxC: matchingDaily?.tempMaxC,
      humidityPercent: weather.humidityPercent,
      precipitationMm: weather.precipitationMm,
      dailyPrecipitationSumMm: matchingDaily?.precipitationSumMm,
      precipitationProbabilityPercent: weather.precipitationProbabilityPercent,
      windSpeedKmh: weather.windSpeedKmh,
      weatherCode: weather.weatherCode,
      conditionLabel: weather.conditionLabel,
      recordedAt: weather.fetchedAt,
      dataSource: weather.dataSource,
    );

    final updated = existing
        .where(
          (e) =>
              !(e.dateKey == newEntry.dateKey &&
                  e.locationLabel.toLowerCase() ==
                      newEntry.locationLabel.toLowerCase()),
        )
        .toList();

    updated.add(newEntry);
    updated.sort(_compareEntriesDesc);

    final trimmed = updated.take(maxStoredEntries).toList();
    final prefs = await _prefsProvider();
    await prefs.setString(
      storageKey,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
    await CloudSyncService.instance.notifyLocalChange(localKey: storageKey);
    return trimmed;
  }

  /// Menghitung perubahan cuaca terhadap entri tanggal sebelumnya jika ada.
  static WeatherHistoryDelta? computeDeltaFromPrevious(
    List<WeatherHistoryEntry> sortedDescendingEntries,
    WeatherHistoryEntry selected,
  ) {
    final idx = sortedDescendingEntries.indexOf(selected);
    if (idx < 0 || idx + 1 >= sortedDescendingEntries.length) {
      return null;
    }
    final previous = sortedDescendingEntries[idx + 1];
    double? rainDelta;
    if (selected.precipitationMm != null && previous.precipitationMm != null) {
      rainDelta = double.parse(
        (selected.precipitationMm! - previous.precipitationMm!).toStringAsFixed(
          1,
        ),
      );
    }

    return WeatherHistoryDelta(
      temperatureDeltaC: double.parse(
        (selected.temperatureC - previous.temperatureC).toStringAsFixed(1),
      ),
      humidityDeltaPercent: selected.humidityPercent - previous.humidityPercent,
      precipitationDeltaMm: rainDelta,
      rainProbabilityDeltaPercent:
          selected.precipitationProbabilityPercent -
          previous.precipitationProbabilityPercent,
      windSpeedDeltaKmh: double.parse(
        (selected.windSpeedKmh - previous.windSpeedKmh).toStringAsFixed(1),
      ),
      previousDateKey: previous.dateKey,
    );
  }
}
