/// Klasifikasi intensitas curah hujan standar BMKG (mengacu Peraturan BMKG
/// Nomor 9 Tahun 2022 & publikasi intensitas curah hujan BMKG) dengan batas
/// interval setengah terbuka yang saling lepas dan tidak tumpang tindih.
enum BmkgRainIntensity {
  tidakHujan('Tanpa Hujan Berarti'),
  ringan('Hujan Ringan'),
  sedang('Hujan Sedang'),
  lebat('Hujan Lebat'),
  sangatLebat('Hujan Sangat Lebat');

  final String label;

  const BmkgRainIntensity(this.label);

  bool get isHeavyOrAbove =>
      this == BmkgRainIntensity.lebat || this == BmkgRainIntensity.sangatLebat;
}

/// Prakiraan cuaca harian dari layanan cuaca aktual (Open-Meteo).
class DailyWeatherForecast {
  final DateTime date;
  final int weatherCode;
  final String conditionLabel;
  final double tempMinC;
  final double tempMaxC;
  final int? humidityMeanPercent;
  final double? precipitationSumMm;
  final int precipitationProbabilityMax;
  final double windSpeedMaxKmh;

  const DailyWeatherForecast({
    required this.date,
    required this.weatherCode,
    required this.conditionLabel,
    required this.tempMinC,
    required this.tempMaxC,
    this.humidityMeanPercent,
    this.precipitationSumMm,
    required this.precipitationProbabilityMax,
    required this.windSpeedMaxKmh,
  });

  double get tempMeanC => (tempMinC + tempMaxC) / 2.0;

  BmkgRainIntensity? get dailyRainIntensityBmkg => precipitationSumMm == null
      ? null
      : WeatherData.classifyDailyRainfallBmkg(precipitationSumMm!);
}

/// Data cuaca aktual beserta masa berlaku untuk validasi insight agronomi.
class WeatherData {
  static const Duration defaultTtl = Duration(hours: 2);

  final String locationLabel;
  final String cityOrRegency;
  final String province;
  final double temperatureC;
  final int humidityPercent;
  final double? precipitationMm;
  final int precipitationProbabilityPercent;
  final double windSpeedKmh;
  final int weatherCode;
  final String conditionLabel;
  final DateTime observationTime;
  final DateTime fetchedAt;
  final Duration ttl;
  final String dataSource;
  final List<DailyWeatherForecast> dailyForecasts;

  const WeatherData({
    required this.locationLabel,
    required this.cityOrRegency,
    required this.province,
    required this.temperatureC,
    required this.humidityPercent,
    this.precipitationMm,
    required this.precipitationProbabilityPercent,
    required this.windSpeedKmh,
    required this.weatherCode,
    required this.conditionLabel,
    required this.observationTime,
    required this.fetchedAt,
    this.ttl = defaultTtl,
    this.dataSource = 'Open-Meteo (Data Aktual)',
    this.dailyForecasts = const [],
  });

  /// Curah hujan hari berjalan dalam mm jika tersedia dari data Open-Meteo.
  double? get todayForecastPrecipitationSumMm =>
      dailyForecasts.isNotEmpty ? dailyForecasts.first.precipitationSumMm : null;

  BmkgRainIntensity? get currentRainIntensityBmkg => precipitationMm == null
      ? null
      : classifyHourlyRainfallBmkg(precipitationMm!);

  /// Mengklasifikasikan curah hujan harian (`mm/hari`) sesuai acuan BMKG
  /// dengan batas interval setengah terbuka yang tidak tumpang tindih:
  /// - `< 0.5`              : Tanpa hujan berarti
  /// - `0.5 <= mm < 20.0`   : Hujan Ringan
  /// - `20.0 <= mm < 50.0`  : Hujan Sedang
  /// - `50.0 <= mm <= 100.0`: Hujan Lebat
  /// - `> 100.0`            : Hujan Sangat Lebat
  static BmkgRainIntensity classifyDailyRainfallBmkg(double mmPerDay) {
    if (!mmPerDay.isFinite || mmPerDay < 0.5) {
      return BmkgRainIntensity.tidakHujan;
    }
    if (mmPerDay < 20.0) {
      return BmkgRainIntensity.ringan;
    }
    if (mmPerDay < 50.0) {
      return BmkgRainIntensity.sedang;
    }
    if (mmPerDay <= 100.0) {
      return BmkgRainIntensity.lebat;
    }
    return BmkgRainIntensity.sangatLebat;
  }

  /// Mengklasifikasikan curah hujan per jam (`mm/jam`) sesuai acuan BMKG
  /// dengan batas interval setengah terbuka yang tidak tumpang tindih:
  /// - `< 1.0`             : Tanpa hujan berarti
  /// - `1.0 <= mm < 5.0`   : Hujan Ringan
  /// - `5.0 <= mm < 10.0`  : Hujan Sedang
  /// - `10.0 <= mm <= 20.0`: Hujan Lebat
  /// - `> 20.0`            : Hujan Sangat Lebat
  static BmkgRainIntensity classifyHourlyRainfallBmkg(double mmPerHour) {
    if (!mmPerHour.isFinite || mmPerHour < 1.0) {
      return BmkgRainIntensity.tidakHujan;
    }
    if (mmPerHour < 5.0) {
      return BmkgRainIntensity.ringan;
    }
    if (mmPerHour < 10.0) {
      return BmkgRainIntensity.sedang;
    }
    if (mmPerHour <= 20.0) {
      return BmkgRainIntensity.lebat;
    }
    return BmkgRainIntensity.sangatLebat;
  }

  /// Memastikan metrik inti cuaca bernilai numerik yang valid.
  bool get hasValidMetrics =>
      temperatureC.isFinite &&
      windSpeedKmh.isFinite &&
      humidityPercent >= 0 &&
      humidityPercent <= 100 &&
      precipitationProbabilityPercent >= 0 &&
      precipitationProbabilityPercent <= 100 &&
      (precipitationMm == null ||
          (precipitationMm!.isFinite && precipitationMm! >= 0));

  /// Mengembalikan `true` bila data cuaca sudah melewati masa berlaku [ttl]
  /// atau nilai metrik tidak valid.
  bool isExpired([DateTime? now]) {
    final current = now ?? DateTime.now();
    if (!hasValidMetrics) {
      return true;
    }
    return current.difference(fetchedAt) >= ttl;
  }

  /// Memetakan kode cuaca Open-Meteo (WMO Weather Interpretation Codes) ke bahasa Indonesia.
  static String mapWmoCodeToIndonesian(int code) {
    switch (code) {
      case 0:
        return 'Cerah';
      case 1:
        return 'Cerah Berawan';
      case 2:
        return 'Berawan Sebagian';
      case 3:
        return 'Berawan Tebal';
      case 45:
        return 'Berkabut';
      case 48:
        return 'Kabut Embun Beku';
      case 51:
        return 'Gerimis Ringan';
      case 53:
        return 'Gerimis Sedang';
      case 55:
        return 'Gerimis Lebat';
      case 56:
      case 57:
        return 'Gerimis Dingin';
      case 61:
        return 'Hujan Ringan';
      case 63:
        return 'Hujan Sedang';
      case 65:
        return 'Hujan Lebat';
      case 66:
      case 67:
        return 'Hujan Dingin';
      case 71:
      case 73:
      case 75:
      case 77:
        return 'Salju / Butiran Es';
      case 80:
        return 'Hujan Lokal Ringan';
      case 81:
        return 'Hujan Lokal Sedang–Lebat';
      case 82:
        return 'Hujan Lokal Deras';
      case 85:
      case 86:
        return 'Hujan Salju';
      case 95:
        return 'Badai Petir';
      case 96:
        return 'Badai Petir dengan Hujan Es Ringan';
      case 97:
        return 'Badai Petir Kuat';
      case 99:
        return 'Badai Petir dengan Hujan Es Lebat';
      default:
        return 'Berawan';
    }
  }
}
