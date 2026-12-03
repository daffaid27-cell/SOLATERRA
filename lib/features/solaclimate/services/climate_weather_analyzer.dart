import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Layanan analisis deterministik berbasis aturan Dart untuk menghasilkan:
/// 1) Weather Alert (Hujan Lebat/Sedang BMKG, Badai Petir WMO 95–99, Suhu Ekstrem, Kelembapan Tinggi, Angin Kencang)
/// 2) Crop Impact Analysis untuk tujuh komoditas Solanaceae.
class ClimateWeatherAnalyzer {
  const ClimateWeatherAnalyzer();

  /// Mendeteksi peringatan cuaca berisiko dari data aktual dan prakiraan 3 hari.
  ///
  /// Mengembalikan daftar kosong apabila [weather] tidak tersedia atau kedaluwarsa.
  List<WeatherAlert> analyzeAlerts(WeatherData? weather, {DateTime? now}) {
    if (weather == null || weather.isExpired(now)) {
      return const [];
    }

    final alerts = <WeatherAlert>[];
    final rainAlert = _evaluateRainfallAlert(weather);
    if (rainAlert != null) alerts.add(rainAlert);

    final stormAlert = _evaluateThunderstormAlert(weather);
    if (stormAlert != null) alerts.add(stormAlert);

    final tempAlert = _evaluateExtremeTemperatureAlert(weather);
    if (tempAlert != null) alerts.add(tempAlert);

    final humidityAlert = _evaluateHighHumidityAlert(weather);
    if (humidityAlert != null) alerts.add(humidityAlert);

    final windAlert = _evaluateStrongWindAlert(weather);
    if (windAlert != null) alerts.add(windAlert);

    alerts.sort((a, b) => b.riskLevel.weight.compareTo(a.riskLevel.weight));
    return alerts;
  }

  /// Menganalisis dampak cuaca terhadap komoditas [cropId] secara deterministik.
  ///
  /// Membedakan evaluasi kondisi aktual dan prakiraan dengan ambang simetris,
  /// serta menolak menyatakan bahwa tanaman sudah terserang penyakit dari cuaca.
  CropImpactAnalysis? analyzeCropImpact(
    WeatherData? weather,
    SpaceCropId cropId, {
    DateTime? now,
  }) {
    if (weather == null || weather.isExpired(now)) {
      return null;
    }

    final rule = ClimateAgronomyRules.ruleFor(cropId);
    final actualFactors = <CropWeatherFactor>[
      _evaluateTemperatureFactor(weather.temperatureC, rule),
      _evaluateHumidityFactor(weather.humidityPercent, rule),
      _evaluateActualRainFactor(weather, rule),
      _evaluateWindFactor(weather.windSpeedKmh, rule),
    ];

    final actualStatus = actualFactors.fold<CropImpactStatus>(
      CropImpactStatus.kondusif,
      (worst, item) => item.impactStatus.severityRank > worst.severityRank
          ? item.impactStatus
          : worst,
    );

    final forecastResult = _evaluateForecastImpact(weather, rule);
    final forecastStatus = forecastResult.status;

    final allFactors = <CropWeatherFactor>[
      ...actualFactors,
      if (forecastResult.factor != null) forecastResult.factor!,
    ];

    final overallStatus =
        actualStatus.severityRank >= forecastStatus.severityRank
        ? actualStatus
        : forecastStatus;

    final summary = _buildCropSummary(
      cropName: cropId.displayName,
      actualStatus: actualStatus,
      forecastStatus: forecastStatus,
      actualFactors: actualFactors,
      forecastTriggers: forecastResult.triggers,
      rule: rule,
    );

    return CropImpactAnalysis(
      cropId: cropId,
      cropName: cropId.displayName,
      scientificName: cropId.scientificName,
      overallStatus: overallStatus,
      actualStatus: actualStatus,
      forecastStatus: forecastStatus,
      summary: summary,
      forecastSummary: forecastResult.summary,
      precautionNote:
          'Catatan agronomi: Analisis ini menilai kesesuaian dan faktor stres lingkungan berbasis data cuaca, bukan diagnosis bahwa tanaman sedang sakit. Pastikan lewat pemeriksaan fisik atau SOLACARE bila terlihat gejala.',
      causingFactors: allFactors,
      literatureThresholdNote: rule.literatureThresholdNote,
      meteorologyStandardNote: rule.meteorologyStandardNote,
      heuristicThresholdNote: rule.heuristicThresholdNote,
      thresholdBasis: rule.thresholdBasis,
      references: rule.references,
    );
  }

  /// Evaluasi peringatan intensitas hujan berdasarkan standar BMKG (`mm/jam` & `mm/hari`)
  /// dan kode presipitasi Open-Meteo (`63, 65, 81, 82`), terpisah dari WMO `95–99`.
  WeatherAlert? _evaluateRainfallAlert(WeatherData weather) {
    final currentRain = weather.precipitationMm;
    final prob = weather.precipitationProbabilityPercent;
    final actualBmkg = currentRain != null
        ? WeatherData.classifyHourlyRainfallBmkg(currentRain)
        : null;

    final actualHeavy =
        (actualBmkg != null && actualBmkg.isHeavyOrAbove) ||
        weather.weatherCode == 65 ||
        weather.weatherCode == 82;
    final actualModerate =
        !actualHeavy &&
        (actualBmkg == BmkgRainIntensity.sedang ||
            weather.weatherCode == 63 ||
            weather.weatherCode == 81);

    final actualTriggered = actualHeavy || actualModerate;

    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    bool forecastHeavy = false;
    bool forecastModerate = false;
    double? peakDailyRainMm;
    BmkgRainIntensity? peakDailyBmkg;

    for (final day in upcoming) {
      final sumMm = day.precipitationSumMm;
      final dailyBmkg = sumMm != null
          ? WeatherData.classifyDailyRainfallBmkg(sumMm)
          : null;

      final isDayHeavy =
          (dailyBmkg != null && dailyBmkg.isHeavyOrAbove) ||
          (sumMm == null &&
              (day.weatherCode == 65 || day.weatherCode == 82));
      final isDayModerate =
          !isDayHeavy &&
          (dailyBmkg == BmkgRainIntensity.sedang ||
              (sumMm == null &&
                  (day.weatherCode == 63 || day.weatherCode == 81)));

      if (isDayHeavy) {
        forecastHeavy = true;
      } else if (isDayModerate) {
        forecastModerate = true;
      }

      if (sumMm != null &&
          (peakDailyRainMm == null || sumMm > peakDailyRainMm)) {
        peakDailyRainMm = sumMm;
        peakDailyBmkg = dailyBmkg;
      }
    }

    final forecastTriggered = forecastHeavy || forecastModerate;
    if (!actualTriggered && !forecastTriggered) {
      return null;
    }

    final isHeavyAlert = actualHeavy || forecastHeavy;
    final category = isHeavyAlert
        ? WeatherAlertCategory.hujanLebat
        : WeatherAlertCategory.hujanSedang;
    final level = isHeavyAlert ? AlertRiskLevel.tinggi : AlertRiskLevel.sedang;

    final basis = actualTriggered && forecastTriggered
        ? WeatherDataBasis.aktualDanPrakiraan
        : (actualTriggered
              ? WeatherDataBasis.aktual
              : WeatherDataBasis.prakiraan);

    final actualRainLabel = currentRain != null
        ? '${currentRain.toStringAsFixed(1)} mm/jam (BMKG: ${actualBmkg!.label}, peluang $prob%)'
        : '${weather.conditionLabel} (peluang $prob%)';
    final forecastRainLabel = peakDailyRainMm != null
        ? '${peakDailyRainMm.toStringAsFixed(1)} mm/hari (BMKG: ${peakDailyBmkg!.label})'
        : (forecastHeavy ? 'Hujan Lebat (kode cuaca)' : 'Hujan Sedang (kode cuaca)');

    final String title;
    final String reason;
    final String metricSummary;

    if (actualTriggered && !forecastTriggered) {
      title = isHeavyAlert
          ? 'Peringatan Hujan Lebat (Aktual)'
          : 'Peringatan Hujan Sedang (Aktual)';
      reason =
          'Cuaca aktual menunjukkan $actualRainLabel yang berisiko memicu genangan akar dan mempercepat pencucian hara.';
      metricSummary = currentRain != null
          ? '${currentRain.toStringAsFixed(1)} mm/jam • ${actualBmkg!.label}'
          : '${weather.conditionLabel} • Peluang $prob%';
    } else if (!actualTriggered && forecastTriggered) {
      title = isHeavyAlert
          ? 'Prakiraan Potensi Hujan Lebat'
          : 'Prakiraan Potensi Hujan Sedang';
      reason =
          'Kondisi saat ini belum menunjukkan hujan sedang/lebat ($actualRainLabel), namun prakiraan 1–3 hari mencatat hingga $forecastRainLabel yang perlu diantisipasi pada drainase lahan.';
      metricSummary = 'Prakiraan $forecastRainLabel';
    } else {
      title = isHeavyAlert
          ? 'Peringatan Potensi Hujan Lebat'
          : 'Peringatan Potensi Hujan Sedang';
      reason =
          'Cuaca aktual mencatat $actualRainLabel dan prakiraan 1–3 hari mencapai $forecastRainLabel. Pastikan saluran pembuangan air lancar.';
      metricSummary = 'Aktual ${currentRain != null ? '${currentRain.toStringAsFixed(1)} mm/jam' : weather.conditionLabel} • Prakiraan $forecastRainLabel';
    }

    return WeatherAlert(
      id: isHeavyAlert ? 'alert_heavy_rain' : 'alert_moderate_rain',
      category: category,
      riskLevel: level,
      dataBasis: basis,
      title: title,
      reason: reason,
      metricSummary: metricSummary,
    );
  }

  /// Evaluasi terpisah untuk kode badai petir Open-Meteo WMO 95, 96, 97, 99.
  ///
  /// Tidak otomatis menyamakan WMO 95+ dengan hujan lebat karena curah hujannya
  /// bisa berada di kategori BMKG Ringan (misalnya 7,2 mm/hari).
  WeatherAlert? _evaluateThunderstormAlert(WeatherData weather) {
    final actualCode = weather.weatherCode;
    final actualIsStorm = _isThunderstormCode(actualCode);

    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    int? severeForecastCode;
    double? forecastStormRainMm;
    for (final day in upcoming) {
      if (_isThunderstormCode(day.weatherCode)) {
        if (severeForecastCode == null || day.weatherCode > severeForecastCode) {
          severeForecastCode = day.weatherCode;
          forecastStormRainMm = day.precipitationSumMm;
        }
      }
    }

    final forecastIsStorm = severeForecastCode != null;
    if (!actualIsStorm && !forecastIsStorm) {
      return null;
    }

    final actualSevere = actualIsStorm && actualCode >= 96;
    final forecastSevere = forecastIsStorm && severeForecastCode >= 96;
    final level = (actualSevere || forecastSevere)
        ? AlertRiskLevel.tinggi
        : AlertRiskLevel.sedang;

    final basis = actualIsStorm && forecastIsStorm
        ? WeatherDataBasis.aktualDanPrakiraan
        : (actualIsStorm
              ? WeatherDataBasis.aktual
              : WeatherDataBasis.prakiraan);

    final actualLabel = WeatherData.mapWmoCodeToIndonesian(actualCode);
    final forecastLabel = forecastIsStorm
        ? WeatherData.mapWmoCodeToIndonesian(severeForecastCode)
        : '';

    final actualRainInfo = weather.precipitationMm != null
        ? 'curah hujan saat ini ${weather.precipitationMm!.toStringAsFixed(1)} mm/jam (${weather.currentRainIntensityBmkg!.label})'
        : 'peluang hujan ${weather.precipitationProbabilityPercent}%';
    final forecastRainInfo = forecastStormRainMm != null
        ? 'dengan curah hujan harian ${forecastStormRainMm.toStringAsFixed(1)} mm/hari (BMKG: ${WeatherData.classifyDailyRainfallBmkg(forecastStormRainMm).label})'
        : '';

    final String title;
    final String reason;
    final String metricSummary;

    if (actualIsStorm && !forecastIsStorm) {
      title = 'Peringatan $actualLabel (Aktual)';
      reason =
          'Terdeteksi $actualLabel (WMO $actualCode) dengan $actualRainInfo. Hentikan pekerjaan kebun di ruang terbuka saat petir aktif.';
      metricSummary = 'WMO $actualCode • $actualLabel';
    } else if (!actualIsStorm && forecastIsStorm) {
      title = 'Prakiraan Potensi $forecastLabel';
      reason =
          'Saat ini belum terjadi badai petir (${weather.conditionLabel}, $actualRainInfo), namun prakiraan 1–3 hari mengindikasikan $forecastLabel (WMO $severeForecastCode) $forecastRainInfo. Waspadai kilat serta siapkan pengamanan ajir dan pekerja kebun.'
              .replaceAll('  ', ' ');
      metricSummary = forecastStormRainMm != null
          ? 'Prakiraan WMO $severeForecastCode • ${forecastStormRainMm.toStringAsFixed(1)} mm/hari'
          : 'Prakiraan WMO $severeForecastCode • $forecastLabel';
    } else {
      title = 'Peringatan Potensi Badai Petir';
      reason =
          'Cuaca aktual menunjukkan $actualLabel (WMO $actualCode) dan prakiraan 1–3 hari berpotensi $forecastLabel (WMO $severeForecastCode) $forecastRainInfo.'
              .replaceAll('  ', ' ');
      metricSummary = 'Aktual WMO $actualCode • Prakiraan WMO $severeForecastCode';
    }

    return WeatherAlert(
      id: 'alert_thunderstorm',
      category: WeatherAlertCategory.badaiPetir,
      riskLevel: level,
      dataBasis: basis,
      title: title,
      reason: reason,
      metricSummary: metricSummary,
    );
  }

  WeatherAlert? _evaluateExtremeTemperatureAlert(WeatherData weather) {
    final t = weather.temperatureC;
    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    final maxForecastTemp = upcoming.fold<double?>(
      null,
      (m, d) => m == null || d.tempMaxC > m ? d.tempMaxC : m,
    );
    final minForecastTemp = upcoming.fold<double?>(
      null,
      (m, d) => m == null || d.tempMinC < m ? d.tempMinC : m,
    );

    final actualHotDanger = t >= 35.0;
    final actualColdDanger = t <= 12.0;
    final actualHotCaution = !actualHotDanger && t >= 33.0;
    final actualColdCaution = !actualColdDanger && t <= 15.0;
    final actualHotMild = !actualHotDanger && !actualHotCaution && t >= 31.5;
    final actualColdMild = !actualColdDanger && !actualColdCaution && t <= 17.0;

    final forecastHotDanger = maxForecastTemp != null && maxForecastTemp >= 35.0;
    final forecastColdDanger = minForecastTemp != null && minForecastTemp <= 12.0;
    final forecastHotCaution =
        !forecastHotDanger && maxForecastTemp != null && maxForecastTemp >= 33.5;
    final forecastColdCaution =
        !forecastColdDanger && minForecastTemp != null && minForecastTemp <= 14.5;
    final forecastHotMild =
        !forecastHotDanger &&
        !forecastHotCaution &&
        maxForecastTemp != null &&
        maxForecastTemp >= 32.0;
    final forecastColdMild =
        !forecastColdDanger &&
        !forecastColdCaution &&
        minForecastTemp != null &&
        minForecastTemp <= 16.0;

    final actualHotTriggered =
        actualHotDanger || actualHotCaution || actualHotMild;
    final actualColdTriggered =
        actualColdDanger || actualColdCaution || actualColdMild;
    final forecastHotTriggered =
        forecastHotDanger || forecastHotCaution || forecastHotMild;
    final forecastColdTriggered =
        forecastColdDanger || forecastColdCaution || forecastColdMild;

    final actualTriggered = actualHotTriggered || actualColdTriggered;
    final forecastTriggered = forecastHotTriggered || forecastColdTriggered;

    if (!actualTriggered && !forecastTriggered) {
      return null;
    }

    final AlertRiskLevel level;
    if (actualHotDanger ||
        actualColdDanger ||
        forecastHotDanger ||
        forecastColdDanger) {
      level = AlertRiskLevel.tinggi;
    } else if (actualHotCaution ||
        actualColdCaution ||
        forecastHotCaution ||
        forecastColdCaution) {
      level = AlertRiskLevel.sedang;
    } else {
      level = AlertRiskLevel.rendah;
    }

    final basis = actualTriggered && forecastTriggered
        ? WeatherDataBasis.aktualDanPrakiraan
        : (actualTriggered
              ? WeatherDataBasis.aktual
              : WeatherDataBasis.prakiraan);

    final bool preferCold =
        actualColdTriggered || (!actualHotTriggered && forecastColdTriggered);

    final String title;
    final String reason;
    final String metricSummary;

    if (preferCold) {
      if (!actualTriggered && forecastTriggered) {
        title = 'Prakiraan Suhu Dingin Ekstrem';
        reason =
            'Suhu aktual saat ini masih normal (${t.toStringAsFixed(1)}°C), tetapi prakiraan 1–3 hari dapat turun hingga ${minForecastTemp!.toStringAsFixed(1)}°C yang berisiko memperlambat pertumbuhan cabai dan terong.';
        metricSummary = 'Prakiraan min ${minForecastTemp.toStringAsFixed(1)}°C';
      } else if (actualTriggered && forecastTriggered && minForecastTemp != null) {
        title = 'Peringatan Suhu Dingin Ekstrem';
        reason =
            'Suhu udara aktual rendah (${t.toStringAsFixed(1)}°C) dan prakiraan minimum mencapai ${minForecastTemp.toStringAsFixed(1)}°C yang dapat memperlambat metabolisme tanaman dataran rendah.';
        metricSummary =
            'Aktual ${t.toStringAsFixed(1)}°C • Prakiraan min ${minForecastTemp.toStringAsFixed(1)}°C';
      } else {
        title = 'Peringatan Suhu Dingin Ekstrem';
        reason =
            'Suhu udara aktual rendah (${t.toStringAsFixed(1)}°C) dapat memperlambat metabolisme tanaman dataran rendah seperti cabai dan terong.';
        metricSummary = 'Aktual ${t.toStringAsFixed(1)}°C';
      }
    } else {
      if (!actualTriggered && forecastTriggered) {
        title = 'Prakiraan Suhu Panas Ekstrem';
        reason =
            'Suhu aktual saat ini masih normal (${t.toStringAsFixed(1)}°C), tetapi prakiraan 1–3 hari mencapai ${maxForecastTemp!.toStringAsFixed(1)}°C yang meningkatkan penguapan dan berisiko memicu stres panas serta rontok bunga.';
        metricSummary = 'Prakiraan maks ${maxForecastTemp.toStringAsFixed(1)}°C';
      } else if (actualTriggered && forecastTriggered && maxForecastTemp != null) {
        title = 'Peringatan Suhu Panas Ekstrem';
        reason =
            'Suhu udara aktual tinggi (${t.toStringAsFixed(1)}°C) dan prakiraan maksimum mencapai ${maxForecastTemp.toStringAsFixed(1)}°C yang berisiko memicu stres panas serta gugur bunga.';
        metricSummary =
            'Aktual ${t.toStringAsFixed(1)}°C • Prakiraan maks ${maxForecastTemp.toStringAsFixed(1)}°C';
      } else {
        title = 'Peringatan Suhu Panas Ekstrem';
        reason =
            'Suhu udara aktual tinggi (${t.toStringAsFixed(1)}°C) mempercepat penguapan serta berisiko memicu stres panas dan gugur bunga pada Solanaceae.';
        metricSummary = 'Aktual ${t.toStringAsFixed(1)}°C';
      }
    }

    return WeatherAlert(
      id: 'alert_extreme_temp',
      category: WeatherAlertCategory.suhuEkstrem,
      riskLevel: level,
      dataBasis: basis,
      title: title,
      reason: reason,
      metricSummary: metricSummary,
    );
  }

  WeatherAlert? _evaluateHighHumidityAlert(WeatherData weather) {
    final rh = weather.humidityPercent;
    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    final maxForecastRh = upcoming
        .map((d) => d.humidityMeanPercent)
        .whereType<int>()
        .fold<int?>(null, (m, v) => m == null || v > m ? v : m);

    final actualDanger = rh >= 90;
    final actualCaution = !actualDanger && rh >= 84;
    final actualMild =
        !actualDanger &&
        !actualCaution &&
        rh >= 80 &&
        weather.precipitationProbabilityPercent >= 60;

    final forecastDanger = maxForecastRh != null && maxForecastRh >= 90;
    final forecastCaution =
        !forecastDanger && maxForecastRh != null && maxForecastRh >= 85;
    final forecastMild =
        !forecastDanger &&
        !forecastCaution &&
        maxForecastRh != null &&
        maxForecastRh >= 82;

    final actualTriggered = actualDanger || actualCaution || actualMild;
    final forecastTriggered = forecastDanger || forecastCaution || forecastMild;

    if (!actualTriggered && !forecastTriggered) {
      return null;
    }

    final AlertRiskLevel level;
    if (actualDanger || forecastDanger) {
      level = AlertRiskLevel.tinggi;
    } else if (actualCaution || forecastCaution) {
      level = AlertRiskLevel.sedang;
    } else {
      level = AlertRiskLevel.rendah;
    }

    final basis = actualTriggered && forecastTriggered
        ? WeatherDataBasis.aktualDanPrakiraan
        : (actualTriggered
              ? WeatherDataBasis.aktual
              : WeatherDataBasis.prakiraan);

    final String title;
    final String reason;
    final String metricSummary;
    if (!actualTriggered && forecastTriggered) {
      title = 'Prakiraan Kelembapan Udara Tinggi';
      reason =
          'Kelembapan udara aktual saat ini $rh%, namun prakiraan rata-rata 1–3 hari meningkat hingga $maxForecastRh% yang membuat lingkungan lebih lembap dan kondusif bagi patogen daun.';
      metricSummary = 'Prakiraan RH $maxForecastRh%';
    } else if (actualTriggered && forecastTriggered) {
      title = 'Peringatan Kelembapan Udara Tinggi';
      reason =
          'Kelembapan udara aktual $rh% dan prakiraan rata-rata hingga $maxForecastRh% menciptakan lingkungan lebih kondusif bagi spora patogen daun bila tajuk rapat.';
      metricSummary = 'Aktual $rh% • Prakiraan $maxForecastRh%';
    } else {
      title = 'Peringatan Kelembapan Udara Tinggi';
      reason =
          'Kelembapan udara aktual $rh% menciptakan lingkungan yang lebih kondusif bagi perkembangan spora patogen daun bila tajuk terlalu rapat.';
      metricSummary = 'Aktual RH $rh%';
    }

    return WeatherAlert(
      id: 'alert_high_humidity',
      category: WeatherAlertCategory.kelembapanTinggi,
      riskLevel: level,
      dataBasis: basis,
      title: title,
      reason: reason,
      metricSummary: metricSummary,
    );
  }

  WeatherAlert? _evaluateStrongWindAlert(WeatherData weather) {
    final wind = weather.windSpeedKmh;
    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    final maxForecastWind = upcoming.fold<double?>(
      null,
      (m, d) => m == null || d.windSpeedMaxKmh > m ? d.windSpeedMaxKmh : m,
    );

    final actualDanger = wind >= 38.0;
    final actualCaution = !actualDanger && wind >= 24.0;
    final actualMild = !actualDanger && !actualCaution && wind >= 18.0;

    final forecastDanger = maxForecastWind != null && maxForecastWind >= 38.0;
    final forecastCaution =
        !forecastDanger && maxForecastWind != null && maxForecastWind >= 25.0;
    final forecastMild =
        !forecastDanger &&
        !forecastCaution &&
        maxForecastWind != null &&
        maxForecastWind >= 20.0;

    final actualTriggered = actualDanger || actualCaution || actualMild;
    final forecastTriggered = forecastDanger || forecastCaution || forecastMild;

    if (!actualTriggered && !forecastTriggered) {
      return null;
    }

    final AlertRiskLevel level;
    if (actualDanger || forecastDanger) {
      level = AlertRiskLevel.tinggi;
    } else if (actualCaution || forecastCaution) {
      level = AlertRiskLevel.sedang;
    } else {
      level = AlertRiskLevel.rendah;
    }

    final basis = actualTriggered && forecastTriggered
        ? WeatherDataBasis.aktualDanPrakiraan
        : (actualTriggered
              ? WeatherDataBasis.aktual
              : WeatherDataBasis.prakiraan);

    final String title;
    final String reason;
    final String metricSummary;
    if (!actualTriggered && forecastTriggered) {
      title = 'Prakiraan Angin Kencang';
      reason =
          'Kecepatan angin aktual masih relatif tenang (${wind.toStringAsFixed(1)} km/j), namun prakiraan 1–3 hari dapat mencapai ${maxForecastWind.toStringAsFixed(1)} km/j yang berisiko menggoyangkan ajir tanaman tinggi.';
      metricSummary = 'Prakiraan ${maxForecastWind.toStringAsFixed(1)} km/j';
    } else if (actualTriggered && forecastTriggered) {
      title = 'Peringatan Angin Kencang';
      reason =
          'Kecepatan angin aktual ${wind.toStringAsFixed(1)} km/j dan prakiraan maksimum mencapai ${maxForecastWind.toStringAsFixed(1)} km/j yang berisiko merebahkan tanaman bertajuk tinggi.';
      metricSummary =
          'Aktual ${wind.toStringAsFixed(1)} km/j • Prakiraan ${maxForecastWind.toStringAsFixed(1)} km/j';
    } else {
      title = 'Peringatan Angin Kencang';
      reason =
          'Kecepatan angin aktual ${wind.toStringAsFixed(1)} km/j berisiko merebahkan tanaman bertajuk tinggi dan menggeser butiran semprotan.';
      metricSummary = 'Aktual ${wind.toStringAsFixed(1)} km/j';
    }

    return WeatherAlert(
      id: 'alert_strong_wind',
      category: WeatherAlertCategory.anginKencang,
      riskLevel: level,
      dataBasis: basis,
      title: title,
      reason: reason,
      metricSummary: metricSummary,
    );
  }

  /// Klasifikasi suhu simetris antara kondisi aktual dan prakiraan:
  /// - `[optimalTempMinC, optimalTempMaxC]` -> Kondusif
  /// - `<= dangerTempLowC` atau `>= dangerTempHighC` -> Berisiko
  /// - Di luar optimum sebelum danger -> Perlu Perhatian
  static CropImpactStatus _classifyTemperatureStatus(
    double temp,
    CropClimateRule rule,
  ) {
    if (temp >= rule.dangerTempHighC || temp <= rule.dangerTempLowC) {
      return CropImpactStatus.berisiko;
    }
    if (temp > rule.optimalTempMaxC || temp < rule.optimalTempMinC) {
      return CropImpactStatus.perluPerhatian;
    }
    return CropImpactStatus.kondusif;
  }

  /// Klasifikasi kelembapan relatif simetris antara aktual dan prakiraan:
  /// - `[optimalHumidityMin, optimalHumidityMax]` -> Kondusif
  /// - `>= highHumidityDanger` -> Berisiko
  /// - `> optimalHumidityMax` atau `< optimalHumidityMin` -> Perlu Perhatian
  static CropImpactStatus _classifyHumidityStatus(
    int rh,
    CropClimateRule rule,
  ) {
    if (rh >= rule.highHumidityDanger) {
      return CropImpactStatus.berisiko;
    }
    if (rh > rule.optimalHumidityMax ||
        rh >= rule.highHumidityCaution ||
        rh < rule.optimalHumidityMin ||
        rh <= rule.lowHumidityCaution) {
      return CropImpactStatus.perluPerhatian;
    }
    return CropImpactStatus.kondusif;
  }

  CropWeatherFactor _evaluateTemperatureFactor(
    double temp,
    CropClimateRule rule,
  ) {
    final optimalText =
        '${rule.optimalTempMinC.toStringAsFixed(0)}–${rule.optimalTempMaxC.toStringAsFixed(0)}°C';
    final status = _classifyTemperatureStatus(temp, rule);

    if (status == CropImpactStatus.berisiko) {
      final isHot = temp >= rule.dangerTempHighC;
      return CropWeatherFactor(
        parameterName: 'Suhu Udara',
        observedValue: '${temp.toStringAsFixed(1)}°C',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.berisiko,
        dataBasis: WeatherDataBasis.aktual,
        explanation: isHot
            ? 'Suhu aktual melebihi batas atas aman (${rule.dangerTempHighC.toStringAsFixed(0)}°C), berisiko menurunkan penyerbukan dan memicu stres panas.'
            : 'Suhu aktual di bawah ambang minimum aman (${rule.dangerTempLowC.toStringAsFixed(0)}°C) sehingga pertumbuhan tanaman melambat.',
      );
    }

    if (status == CropImpactStatus.perluPerhatian) {
      final isWarm = temp > rule.optimalTempMaxC;
      return CropWeatherFactor(
        parameterName: 'Suhu Udara',
        observedValue: '${temp.toStringAsFixed(1)}°C',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.perluPerhatian,
        dataBasis: WeatherDataBasis.aktual,
        explanation: isWarm
            ? 'Suhu aktual di atas rentang optimum $optimalText; pantau kelembapan tanah agar tidak terjadi layu siang atau kerontokan bunga.'
            : 'Suhu aktual agak sejuk di bawah rentang optimum $optimalText; pastikan tanaman memperoleh pencahayaan matahari penuh.',
      );
    }

    return CropWeatherFactor(
      parameterName: 'Suhu Udara',
      observedValue: '${temp.toStringAsFixed(1)}°C',
      optimalRange: optimalText,
      impactStatus: CropImpactStatus.kondusif,
      dataBasis: WeatherDataBasis.aktual,
      explanation:
          'Suhu aktual berada dalam rentang ideal $optimalText untuk ${rule.cropId.displayName}.',
    );
  }

  CropWeatherFactor _evaluateHumidityFactor(int rh, CropClimateRule rule) {
    final optimalText = '${rule.optimalHumidityMin}–${rule.optimalHumidityMax}%';
    final status = _classifyHumidityStatus(rh, rule);

    if (status == CropImpactStatus.berisiko) {
      return CropWeatherFactor(
        parameterName: 'Kelembapan Udara',
        observedValue: '$rh%',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.berisiko,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Kelembapan aktual sangat tinggi (≥${rule.highHumidityDanger}%) meningkatkan risiko lingkungan yang kondusif bagi pertumbuhan spora jamur bila sirkulasi tajuk buruk.',
      );
    }

    if (status == CropImpactStatus.perluPerhatian) {
      final isHumid = rh > rule.optimalHumidityMax || rh >= rule.highHumidityCaution;
      return CropWeatherFactor(
        parameterName: 'Kelembapan Udara',
        observedValue: '$rh%',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.perluPerhatian,
        dataBasis: WeatherDataBasis.aktual,
        explanation: isHumid
            ? 'Kelembapan aktual di atas batas optimum $optimalText; jaga sirkulasi udara antar tajuk dan hindari penyiraman sore pada daun.'
            : 'Udara aktual relatif kering di bawah rentang optimum $optimalText sehingga laju transpirasi meningkat.',
      );
    }

    return CropWeatherFactor(
      parameterName: 'Kelembapan Udara',
      observedValue: '$rh%',
      optimalRange: optimalText,
      impactStatus: CropImpactStatus.kondusif,
      dataBasis: WeatherDataBasis.aktual,
      explanation:
          'Kelembapan udara aktual sesuai dengan rentang ideal $optimalText.',
    );
  }

  CropWeatherFactor _evaluateActualRainFactor(
    WeatherData weather,
    CropClimateRule rule,
  ) {
    final rainMm = weather.precipitationMm;
    final rainProb = weather.precipitationProbabilityPercent;
    final bmkgHourly = rainMm != null
        ? WeatherData.classifyHourlyRainfallBmkg(rainMm)
        : null;
    final isHeavyPrecipWmo =
        weather.weatherCode == 65 || weather.weatherCode == 82;
    final isSevereHailStorm =
        weather.weatherCode == 96 ||
        weather.weatherCode == 97 ||
        weather.weatherCode == 99;
    final isModeratePrecipWmo =
        weather.weatherCode == 63 ||
        weather.weatherCode == 81 ||
        weather.weatherCode == 95;
    final isActivelyRaining =
        weather.weatherCode >= 51 || (rainMm != null && rainMm >= 0.2);

    final observed = rainMm != null
        ? '${rainMm.toStringAsFixed(1)} mm/jam (${bmkgHourly!.label}) • Peluang $rainProb%'
        : 'Peluang $rainProb% (${weather.conditionLabel})';
    final safeTarget =
        '<${rule.currentRainCautionMm.toStringAsFixed(1)} mm/jam • Peluang <${rule.rainProbabilityCaution}%';

    if (isHeavyPrecipWmo ||
        isSevereHailStorm ||
        (bmkgHourly != null && bmkgHourly.isHeavyOrAbove) ||
        (rainMm != null && rainMm >= rule.currentRainDangerMm) ||
        (rainProb >= rule.rainProbabilityDanger &&
            weather.weatherCode >= 61 &&
            weather.weatherCode < 95 &&
            (rainMm == null || rainMm >= 1.0))) {
      return CropWeatherFactor(
        parameterName: 'Curah & Peluang Hujan',
        observedValue: observed,
        optimalRange: safeTarget,
        impactStatus: CropImpactStatus.berisiko,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Curah hujan/kondisi badai aktual berisiko memicu genangan akar, rontok bunga, dan percikan tanah ke daun bawah.',
      );
    }
    if ((rainMm != null && rainMm >= rule.currentRainCautionMm) ||
        isModeratePrecipWmo ||
        (isActivelyRaining && weather.weatherCode >= 61)) {
      return CropWeatherFactor(
        parameterName: 'Curah & Peluang Hujan',
        observedValue: observed,
        optimalRange: safeTarget,
        impactStatus: CropImpactStatus.perluPerhatian,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Terpantau hujan/kondisi basah ($observed); pastikan parit drainase mengalir lancar.',
      );
    }
    if (rainProb >= rule.rainProbabilityCaution) {
      return CropWeatherFactor(
        parameterName: 'Curah & Peluang Hujan',
        observedValue: observed,
        optimalRange: safeTarget,
        impactStatus: CropImpactStatus.perluPerhatian,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Saat ini belum hujan berintensitas sedang/lebat, namun peluang hujan cukup tinggi ($rainProb%) sehingga kesiapan drainase perlu diperhatikan.',
      );
    }
    return CropWeatherFactor(
      parameterName: 'Curah & Peluang Hujan',
      observedValue: observed,
      optimalRange: safeTarget,
      impactStatus: CropImpactStatus.kondusif,
      dataBasis: WeatherDataBasis.aktual,
      explanation:
          'Curah dan peluang hujan aktual tidak menimbulkan risiko genangan.',
    );
  }

  CropWeatherFactor _evaluateWindFactor(
    double windKmh,
    CropClimateRule rule,
  ) {
    final optimalText = '<${rule.windCautionKmh.toStringAsFixed(0)} km/j';
    if (windKmh >= rule.windDangerKmh) {
      return CropWeatherFactor(
        parameterName: 'Kecepatan Angin',
        observedValue: '${windKmh.toStringAsFixed(1)} km/j',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.berisiko,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Angin aktual melewati ambang bahaya (${rule.windDangerKmh.toStringAsFixed(0)} km/j) bagi tajuk ${rule.cropId.displayName}, berisiko mematahkan cabang.',
      );
    }
    if (windKmh >= rule.windCautionKmh) {
      return CropWeatherFactor(
        parameterName: 'Kecepatan Angin',
        observedValue: '${windKmh.toStringAsFixed(1)} km/j',
        optimalRange: optimalText,
        impactStatus: CropImpactStatus.perluPerhatian,
        dataBasis: WeatherDataBasis.aktual,
        explanation:
            'Angin aktual cukup kencang (≥${rule.windCautionKmh.toStringAsFixed(0)} km/j); periksa kekencangan tali pengikat dan ajir.',
      );
    }
    return CropWeatherFactor(
      parameterName: 'Kecepatan Angin',
      observedValue: '${windKmh.toStringAsFixed(1)} km/j',
      optimalRange: optimalText,
      impactStatus: CropImpactStatus.kondusif,
      dataBasis: WeatherDataBasis.aktual,
      explanation:
          'Kecepatan angin aktual tenang–sedang dan aman bagi struktur tajuk ${rule.cropId.displayName}.',
    );
  }

  ({
    CropImpactStatus status,
    String summary,
    CropWeatherFactor? factor,
    List<String> triggers,
  })
  _evaluateForecastImpact(WeatherData weather, CropClimateRule rule) {
    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();
    if (upcoming.isEmpty) {
      return (
        status: CropImpactStatus.kondusif,
        summary:
            'Data prakiraan multi-hari belum tersedia dari respons cuaca.',
        factor: null,
        triggers: const [],
      );
    }

    var worstStatus = CropImpactStatus.kondusif;
    final dangerTriggers = <String>[];
    final cautionTriggers = <String>[];

    for (final day in upcoming) {
      // 1. Suhu prakiraan (simetris terhadap rentang optimal & danger komoditas).
      final maxTempStatus = _classifyTemperatureStatus(day.tempMaxC, rule);
      if (maxTempStatus == CropImpactStatus.berisiko) {
        worstStatus = CropImpactStatus.berisiko;
        dangerTriggers.add(
          'suhu maksimum tinggi (${day.tempMaxC.toStringAsFixed(1)}°C)',
        );
      } else if (maxTempStatus == CropImpactStatus.perluPerhatian &&
          day.tempMaxC > rule.optimalTempMaxC) {
        if (worstStatus.severityRank <
            CropImpactStatus.perluPerhatian.severityRank) {
          worstStatus = CropImpactStatus.perluPerhatian;
        }
        cautionTriggers.add(
          'suhu di atas optimum (${day.tempMaxC.toStringAsFixed(1)}°C)',
        );
      }

      final minTempStatus = _classifyTemperatureStatus(day.tempMinC, rule);
      if (minTempStatus == CropImpactStatus.berisiko) {
        worstStatus = CropImpactStatus.berisiko;
        dangerTriggers.add(
          'suhu minimum dingin (${day.tempMinC.toStringAsFixed(1)}°C)',
        );
      } else if (minTempStatus == CropImpactStatus.perluPerhatian &&
          day.tempMinC < rule.optimalTempMinC) {
        if (worstStatus.severityRank <
            CropImpactStatus.perluPerhatian.severityRank) {
          worstStatus = CropImpactStatus.perluPerhatian;
        }
        cautionTriggers.add(
          'suhu sejuk di bawah optimum (${day.tempMinC.toStringAsFixed(1)}°C)',
        );
      }

      // 2. Curah hujan harian (BMKG + ambang komoditas) dan kode WMO terpisah.
      final sumMm = day.precipitationSumMm;
      final bmkgDaily = sumMm != null
          ? WeatherData.classifyDailyRainfallBmkg(sumMm)
          : null;
      final isHeavyPrecipCode = day.weatherCode == 65 || day.weatherCode == 82;
      final isModeratePrecipCode = day.weatherCode == 63 || day.weatherCode == 81;
      final isSevereStormCode =
          day.weatherCode == 96 ||
          day.weatherCode == 97 ||
          day.weatherCode == 99;
      final isModerateStormCode = day.weatherCode == 95;

      if ((sumMm != null &&
              (sumMm >= rule.dailyRainDangerMm ||
                  bmkgDaily!.isHeavyOrAbove)) ||
          isHeavyPrecipCode ||
          isSevereStormCode) {
        worstStatus = CropImpactStatus.berisiko;
        if (sumMm != null) {
          dangerTriggers.add(
            'curah hujan harian ${sumMm.toStringAsFixed(1)} mm/hari (BMKG: ${bmkgDaily!.label})',
          );
        } else {
          dangerTriggers.add(WeatherData.mapWmoCodeToIndonesian(day.weatherCode));
        }
      } else if ((sumMm != null &&
              (sumMm >= rule.dailyRainCautionMm ||
                  bmkgDaily == BmkgRainIntensity.sedang)) ||
          isModeratePrecipCode ||
          isModerateStormCode ||
          (sumMm == null &&
              day.precipitationProbabilityMax >= rule.rainProbabilityCaution)) {
        if (worstStatus.severityRank <
            CropImpactStatus.perluPerhatian.severityRank) {
          worstStatus = CropImpactStatus.perluPerhatian;
        }
        if (isModerateStormCode) {
          cautionTriggers.add(
            sumMm != null
                ? 'badai petir (${sumMm.toStringAsFixed(1)} mm/hari, BMKG: ${bmkgDaily!.label})'
                : 'potensi badai petir (WMO 95)',
          );
        } else if (sumMm != null) {
          cautionTriggers.add(
            'hujan harian ${sumMm.toStringAsFixed(1)} mm/hari (BMKG: ${bmkgDaily!.label}, peluang ${day.precipitationProbabilityMax}%)',
          );
        } else {
          cautionTriggers.add(
            'peluang hujan harian ${day.precipitationProbabilityMax}%',
          );
        }
      }

      // 3. Kecepatan angin prakiraan.
      if (day.windSpeedMaxKmh >= rule.windDangerKmh) {
        worstStatus = CropImpactStatus.berisiko;
        dangerTriggers.add(
          'angin kencang (${day.windSpeedMaxKmh.toStringAsFixed(0)} km/j)',
        );
      } else if (day.windSpeedMaxKmh >= rule.windCautionKmh) {
        if (worstStatus.severityRank <
            CropImpactStatus.perluPerhatian.severityRank) {
          worstStatus = CropImpactStatus.perluPerhatian;
        }
        cautionTriggers.add(
          'angin agak kencang (${day.windSpeedMaxKmh.toStringAsFixed(0)} km/j)',
        );
      }

      // 4. Kelembapan harian prakiraan (simetris mencakup lembap maupun kering).
      final rhMean = day.humidityMeanPercent;
      if (rhMean != null) {
        final rhStatus = _classifyHumidityStatus(rhMean, rule);
        if (rhStatus == CropImpactStatus.berisiko) {
          worstStatus = CropImpactStatus.berisiko;
          dangerTriggers.add('kelembapan harian sangat tinggi ($rhMean%)');
        } else if (rhStatus == CropImpactStatus.perluPerhatian) {
          if (worstStatus.severityRank <
              CropImpactStatus.perluPerhatian.severityRank) {
            worstStatus = CropImpactStatus.perluPerhatian;
          }
          final isHumid =
              rhMean > rule.optimalHumidityMax ||
              rhMean >= rule.highHumidityCaution;
          cautionTriggers.add(
            isHumid
                ? 'kelembapan harian tinggi ($rhMean%)'
                : 'kelembapan harian rendah ($rhMean%)',
          );
        }
      }
    }

    // Tidak dipotong dengan .take(3) agar seluruh pemicu unik tampil lengkap & konsisten.
    final prioritizedTriggers = <String>{
      ...dangerTriggers,
      ...cautionTriggers,
    }.toList();

    final forecastSummary = prioritizedTriggers.isEmpty
        ? 'Prakiraan 1–3 hari ke depan relatif kondusif untuk ${rule.cropId.displayName}.'
        : 'Prakiraan 1–3 hari ke depan berstatus ${worstStatus.label} akibat ${prioritizedTriggers.join(', ')}.';

    final factor = CropWeatherFactor(
      parameterName: 'Prakiraan 1–3 Hari',
      observedValue: prioritizedTriggers.isEmpty
          ? 'Dalam rentang aman'
          : prioritizedTriggers.join(', '),
      optimalRange: 'Stabil sesuai ambang komoditas',
      impactStatus: worstStatus,
      dataBasis: WeatherDataBasis.prakiraan,
      explanation: forecastSummary,
    );

    return (
      status: worstStatus,
      summary: forecastSummary,
      factor: factor,
      triggers: prioritizedTriggers,
    );
  }

  String _buildCropSummary({
    required String cropName,
    required CropImpactStatus actualStatus,
    required CropImpactStatus forecastStatus,
    required List<CropWeatherFactor> actualFactors,
    required List<String> forecastTriggers,
    required CropClimateRule rule,
  }) {
    final problemFactors = actualFactors
        .where((f) => f.impactStatus != CropImpactStatus.kondusif)
        .map((f) => '${f.parameterName} (${f.observedValue})')
        .toList();

    if (actualStatus == CropImpactStatus.kondusif &&
        forecastStatus == CropImpactStatus.kondusif) {
      return 'Cuaca aktual dan prakiraan 1–3 hari saat ini kondusif bagi $cropName. ${rule.agronomicProfileNote}';
    }

    final forecastPart = forecastTriggers.isEmpty
        ? 'prakiraan 1–3 hari ${forecastStatus.label}'
        : 'prakiraan 1–3 hari ${forecastStatus.label} (${forecastTriggers.join(', ')})';

    if (problemFactors.isEmpty) {
      return 'Cuaca aktual saat ini kondusif bagi $cropName, tetapi $forecastPart. ${rule.agronomicProfileNote}';
    }

    return 'Cuaca aktual bagi $cropName berstatus ${actualStatus.label} (${problemFactors.join(', ')}), sedangkan $forecastPart. ${rule.agronomicProfileNote}';
  }

  static bool _isThunderstormCode(int code) =>
      code == 95 || code == 96 || code == 97 || code == 99;
}
