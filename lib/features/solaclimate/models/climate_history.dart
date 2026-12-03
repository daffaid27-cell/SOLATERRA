/// Entri riwayat cuaca harian yang benar-benar diperoleh dari API cuaca.
///
/// Tidak pernah menyimpan koordinat GPS presisi dan tidak pernah dibuat
/// dari data simulasi/tiruan.
class WeatherHistoryEntry {
  final String dateKey; // Format YYYY-MM-DD
  final DateTime date;
  final String locationLabel;
  final double temperatureC;
  final double? tempMinC;
  final double? tempMaxC;
  final int humidityPercent;
  final double? precipitationMm;
  final double? dailyPrecipitationSumMm;
  final int precipitationProbabilityPercent;
  final double windSpeedKmh;
  final int weatherCode;
  final String conditionLabel;
  final DateTime recordedAt;
  final String dataSource;

  const WeatherHistoryEntry({
    required this.dateKey,
    required this.date,
    required this.locationLabel,
    required this.temperatureC,
    this.tempMinC,
    this.tempMaxC,
    required this.humidityPercent,
    this.precipitationMm,
    this.dailyPrecipitationSumMm,
    required this.precipitationProbabilityPercent,
    required this.windSpeedKmh,
    required this.weatherCode,
    required this.conditionLabel,
    required this.recordedAt,
    required this.dataSource,
  });

  /// Kunci unik per entri riwayat (membedakan kota/input berbeda di hari yang sama).
  String get uniqueKey => '${dateKey}_${locationLabel.trim().toLowerCase()}';

  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> toJson() {
    return {
      'dateKey': dateKey,
      'dateIso': date.toIso8601String(),
      'locationLabel': locationLabel,
      'temperatureC': temperatureC,
      'tempMinC': tempMinC,
      'tempMaxC': tempMaxC,
      'humidityPercent': humidityPercent,
      'precipitationMm': precipitationMm,
      'dailyPrecipitationSumMm': dailyPrecipitationSumMm,
      'precipitationProbabilityPercent': precipitationProbabilityPercent,
      'windSpeedKmh': windSpeedKmh,
      'weatherCode': weatherCode,
      'conditionLabel': conditionLabel,
      'recordedAtIso': recordedAt.toIso8601String(),
      'dataSource': dataSource,
    };
  }

  static WeatherHistoryEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final dateKey = (raw['dateKey'] as String?)?.trim() ?? '';
    final date = DateTime.tryParse((raw['dateIso'] as String?) ?? '');
    final recordedAt = DateTime.tryParse(
      (raw['recordedAtIso'] as String?) ?? '',
    );
    final locationLabel = (raw['locationLabel'] as String?)?.trim() ?? '';
    final temp = (raw['temperatureC'] as num?)?.toDouble();
    final tempMin = (raw['tempMinC'] as num?)?.toDouble();
    final tempMax = (raw['tempMaxC'] as num?)?.toDouble();
    final humidity = (raw['humidityPercent'] as num?)?.round();
    final precipMm = (raw['precipitationMm'] as num?)?.toDouble();
    final dailyRainSumMm = (raw['dailyPrecipitationSumMm'] as num?)?.toDouble();
    final rainProb = (raw['precipitationProbabilityPercent'] as num?)?.round();
    final wind = (raw['windSpeedKmh'] as num?)?.toDouble();
    final code = (raw['weatherCode'] as num?)?.round();
    final condition = (raw['conditionLabel'] as String?)?.trim() ?? '';
    final source = (raw['dataSource'] as String?)?.trim() ?? '';

    if (dateKey.isEmpty ||
        date == null ||
        recordedAt == null ||
        locationLabel.isEmpty ||
        temp == null ||
        !temp.isFinite ||
        humidity == null ||
        rainProb == null ||
        wind == null ||
        !wind.isFinite ||
        code == null ||
        condition.isEmpty) {
      return null;
    }

    return WeatherHistoryEntry(
      dateKey: dateKey,
      date: DateTime(date.year, date.month, date.day),
      locationLabel: locationLabel,
      temperatureC: temp,
      tempMinC: tempMin,
      tempMaxC: tempMax,
      humidityPercent: humidity.clamp(0, 100),
      precipitationMm: precipMm,
      dailyPrecipitationSumMm: dailyRainSumMm,
      precipitationProbabilityPercent: rainProb.clamp(0, 100),
      windSpeedKmh: wind,
      weatherCode: code,
      conditionLabel: condition,
      recordedAt: recordedAt,
      dataSource: source.isEmpty ? 'Open-Meteo (Data Aktual)' : source,
    );
  }
}

/// Ringkasan perubahan cuaca antara entri tanggal terpilih dan entri sebelumnya.
class WeatherHistoryDelta {
  final double temperatureDeltaC;
  final int humidityDeltaPercent;
  final double? precipitationDeltaMm;
  final int rainProbabilityDeltaPercent;
  final double windSpeedDeltaKmh;
  final String previousDateKey;

  const WeatherHistoryDelta({
    required this.temperatureDeltaC,
    required this.humidityDeltaPercent,
    this.precipitationDeltaMm,
    required this.rainProbabilityDeltaPercent,
    required this.windSpeedDeltaKmh,
    required this.previousDateKey,
  });
}
