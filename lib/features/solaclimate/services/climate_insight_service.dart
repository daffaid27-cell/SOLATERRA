import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/services/climate_weather_analyzer.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Menghasilkan bundle lengkap SOLACLIMATE:
/// - Weather Alert
/// - Crop Impact Analysis (7 komoditas Solanaceae)
/// - Smart Farming Recommendation (6 kategori berprioritas)
///
/// Seluruh perhitungan bersifat deterministik berbasis aturan Dart dan hanya
/// berjalan bila data cuaca aktual tersedia dan belum kedaluwarsa.
class ClimateInsightService {
  final ClimateWeatherAnalyzer analyzer;

  const ClimateInsightService({
    this.analyzer = const ClimateWeatherAnalyzer(),
  });

  /// Menghasilkan seluruh insight pertanian dari [weather] dan [selectedCrop].
  ///
  /// Menolak membuat peringatan atau rekomendasi bila [weather] bernilai `null`
  /// atau melewati masa berlaku (`isExpired(now) == true`).
  ClimateInsightBundle generateInsights(
    WeatherData? weather, {
    SpaceCropId selectedCrop = SpaceCropId.cabaiMerahBesar,
    DateTime? now,
  }) {
    if (weather == null) {
      return ClimateInsightBundle.unavailable(
        'Data cuaca aktual belum tersedia. Muat data cuaca terlebih dahulu sebelum sistem membuat peringatan maupun rekomendasi budidaya.',
      );
    }

    final referenceTime = now ?? DateTime.now();
    if (weather.isExpired(referenceTime)) {
      return ClimateInsightBundle.unavailable(
        'Data cuaca sudah kedaluwarsa. Perbarui data cuaca terlebih dahulu agar peringatan dan rekomendasi budidaya tidak menyesatkan.',
      );
    }

    final alerts = analyzer.analyzeAlerts(weather, now: referenceTime);
    final cropImpact = analyzer.analyzeCropImpact(
      weather,
      selectedCrop,
      now: referenceTime,
    );

    if (cropImpact == null) {
      return ClimateInsightBundle.unavailable(
        'Data pendukung analisis tanaman tidak lengkap atau kedaluwarsa.',
      );
    }

    final recommendations = _buildSmartRecommendations(
      weather: weather,
      alerts: alerts,
      cropImpact: cropImpact,
      cropId: selectedCrop,
    );

    return ClimateInsightBundle.available(
      alerts: alerts,
      cropImpact: cropImpact,
      recommendations: recommendations,
    );
  }

  List<SmartFarmingRecommendation> _buildSmartRecommendations({
    required WeatherData weather,
    required List<WeatherAlert> alerts,
    required CropImpactAnalysis cropImpact,
    required SpaceCropId cropId,
  }) {
    final locationName = weather.locationLabel;
    final cropName = cropId.displayName;
    final upcoming = weather.dailyForecasts.skip(1).take(3).toList();

    final hasHighRisk =
        cropImpact.overallStatus == CropImpactStatus.berisiko ||
        alerts.any((a) => a.riskLevel == AlertRiskLevel.tinggi);
    final hasRainNow =
        (weather.currentRainIntensityBmkg != null &&
            weather.currentRainIntensityBmkg != BmkgRainIntensity.tidakHujan) ||
        weather.weatherCode == 61 ||
        weather.weatherCode == 63 ||
        weather.weatherCode == 65 ||
        (weather.weatherCode >= 80 && weather.weatherCode <= 82) ||
        (weather.precipitationProbabilityPercent >= 75 &&
            (weather.precipitationMm == null || weather.precipitationMm! > 0.0));
    final hasUpcomingHeavyRain = upcoming.any(
      (d) =>
          d.dailyRainIntensityBmkg == BmkgRainIntensity.sedang ||
          (d.dailyRainIntensityBmkg?.isHeavyOrAbove ?? false) ||
          d.weatherCode == 63 ||
          d.weatherCode == 65 ||
          d.weatherCode == 81 ||
          d.weatherCode == 82 ||
          d.weatherCode == 96 ||
          d.weatherCode == 97 ||
          d.weatherCode == 99,
    );
    final isHot =
        weather.temperatureC >= 31.0 ||
        upcoming.any((d) => d.tempMaxC >= 33.0);
    final isHumid =
        weather.humidityPercent >= 82 ||
        upcoming.any(
          (d) => d.humidityMeanPercent != null && d.humidityMeanPercent! >= 85,
        );
    final isWindy =
        weather.windSpeedKmh >= 22.0 ||
        upcoming.any((d) => d.windSpeedMaxKmh >= 25.0);

    final recs = <SmartFarmingRecommendation>[
      // 1. Pengaturan penyiraman
      _wateringRecommendation(
        weather: weather,
        locationName: locationName,
        cropName: cropName,
        hasRainNow: hasRainNow,
        hasUpcomingHeavyRain: hasUpcomingHeavyRain,
        isHot: isHot,
      ),

      // 2. Waktu pemupukan
      _fertilizationRecommendation(
        weather: weather,
        locationName: locationName,
        cropName: cropName,
        hasRainNow: hasRainNow,
        hasUpcomingHeavyRain: hasUpcomingHeavyRain,
        isWindy: isWindy,
      ),

      // 3. Pemantauan hama & penyakit (hanya inspeksi, tidak memastikan penyakit!)
      _pestMonitoringRecommendation(
        weather: weather,
        cropName: cropName,
        isHumid: isHumid,
        isHot: isHot,
      ),

      // 4. Perlindungan tanaman dari hujan dan panas ekstrem
      _protectionRecommendation(
        weather: weather,
        cropId: cropId,
        hasRainNow: hasRainNow,
        hasUpcomingHeavyRain: hasUpcomingHeavyRain,
        isHot: isHot,
        isWindy: isWindy,
        hasHighRisk: hasHighRisk,
      ),

      // 5. Pengaturan aktivitas pemeliharaan
      _maintenanceRecommendation(
        weather: weather,
        cropId: cropId,
        isHumid: isHumid,
        isWindy: isWindy,
      ),

      // 6. Aktivitas yang sebaiknya ditunda
      _postponeRecommendation(
        weather: weather,
        cropName: cropName,
        hasRainNow: hasRainNow,
        hasUpcomingHeavyRain: hasUpcomingHeavyRain,
        isWindy: isWindy,
        isHot: isHot,
      ),
    ];

    recs.sort((a, b) => a.priority.rank.compareTo(b.priority.rank));
    return recs;
  }

  SmartFarmingRecommendation _wateringRecommendation({
    required WeatherData weather,
    required String locationName,
    required String cropName,
    required bool hasRainNow,
    required bool hasUpcomingHeavyRain,
    required bool isHot,
  }) {
    if (hasRainNow) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.penyiraman,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Kurangi atau Hentikan Penyiraman Tambahan',
        action:
            'Periksa kelembapan media tanam $cropName terlebih dahulu; hentikan penyiraman manual selama hujan atau media masih basah.',
        reason:
            'Di $locationName saat ini ${weather.conditionLabel} dengan peluang hujan ${weather.precipitationProbabilityPercent}% dan kelembapan ${weather.humidityPercent}%.',
        suggestedTiming: 'Evaluasi ulang esok pagi sebelum penyiraman berikutnya.',
      );
    }

    if (isHot || weather.humidityPercent <= 50) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.penyiraman,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Jadwalkan Penyiraman Zona Akar Pagi & Sore',
        action:
            'Siram pangkal perakaran $cropName secara terukur tanpa membasahi daun di malam hari.',
        reason:
            'Suhu ${weather.temperatureC.toStringAsFixed(1)}°C dan kelembapan ${weather.humidityPercent}% di $locationName mempercepat penguapan air media.',
        suggestedTiming: 'Pagi pukul 06.00–08.00 WIB dan sore pukul 16.30–17.30 WIB.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.penyiraman,
      priority: hasUpcomingHeavyRain
          ? RecommendationPriority.sedang
          : RecommendationPriority.rendah,
      dataBasis: hasUpcomingHeavyRain
          ? WeatherDataBasis.aktualDanPrakiraan
          : WeatherDataBasis.aktual,
      title: 'Pertahankan Penyiraman Moderat di Pagi Hari',
      action:
          'Berikan air secukupnya pada media $cropName untuk menjaga kelembapan merata tanpa menggenang.',
      reason:
          'Suhu aktual ${weather.temperatureC.toStringAsFixed(1)}°C, kelembapan ${weather.humidityPercent}%, peluang hujan ${weather.precipitationProbabilityPercent}% di $locationName.',
      suggestedTiming: 'Pagi pukul 06.30–08.30 WIB.',
    );
  }

  SmartFarmingRecommendation _fertilizationRecommendation({
    required WeatherData weather,
    required String locationName,
    required String cropName,
    required bool hasRainNow,
    required bool hasUpcomingHeavyRain,
    required bool isWindy,
  }) {
    if (hasRainNow || isWindy) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemupukan,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Tunda Pemupukan Kocor Berat & Pupuk Daun',
        action:
            'Hindari aplikasi pupuk foliar maupun pemupukan tabur terbuka pada $cropName agar hara tidak tercuci hujan atau terbawa angin.',
        reason:
            'Peluang hujan ${weather.precipitationProbabilityPercent}% (${weather.conditionLabel}) dan angin ${weather.windSpeedKmh.toStringAsFixed(1)} km/j di $locationName menurunkan efektivitas serapan pupuk.',
        suggestedTiming: 'Tunggu hingga cuaca cerah/berawan tenang (peluang hujan <50% dan angin <18 km/j).',
      );
    }

    if (hasUpcomingHeavyRain) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemupukan,
        priority: RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Gunakan Dosis Pupuk Terbagi Sebelum Hujan Mendatang',
        action:
            'Jika jadwal pemupukan $cropName jatuh hari ini, aplikasikan pupuk kocor/benam dangkal ke zona akar dan tutup tipis dengan tanah/kompos.',
        reason:
            'Saat ini di $locationName belum hujan (${weather.temperatureC.toStringAsFixed(1)}°C), tetapi prakiraan 1–3 hari menunjukkan peningkatan peluang hujan.',
        suggestedTiming: 'Pagi hari pukul 07.00–09.30 WIB sebelum potensi hujan.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.pemupukan,
      priority: RecommendationPriority.sedang,
      dataBasis: WeatherDataBasis.aktual,
      title: 'Kondisi Mendukung Pemupukan Susulan Terukur',
      action:
          'Lakukan pemupukan NPK/kalsium sesuai fase tumbuh $cropName disertai penyiraman ringan agar hara larut merata.',
      reason:
          'Cuaca aktual $locationName (${weather.temperatureC.toStringAsFixed(1)}°C, angin ${weather.windSpeedKmh.toStringAsFixed(1)} km/j, peluang hujan ${weather.precipitationProbabilityPercent}%) relatif stabil.',
      suggestedTiming: 'Pagi pukul 07.00–09.30 WIB atau sore pukul 16.00–17.30 WIB.',
    );
  }

  SmartFarmingRecommendation _pestMonitoringRecommendation({
    required WeatherData weather,
    required String cropName,
    required bool isHumid,
    required bool isHot,
  }) {
    if (isHumid) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemantauanHamaPenyakit,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Tingkatkan Inspeksi Fisik Daun Bawah & Buah',
        action:
            'Periksa bercak awal pada daun tua, pangkal batang, serta permukaan buah $cropName; gunakan SOLACARE bila menemukan gejala mencurigakan.',
        reason:
            'Kelembapan udara ${weather.humidityPercent}% mendukung kondisi lingkungan yang lebih kondusif bagi patogen, meski tidak membuktikan tanaman terserang penyakit.',
        suggestedTiming: 'Pagi hari saat embun mulai mengering (pukul 08.00–10.00 WIB).',
      );
    }

    if (isHot) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemantauanHamaPenyakit,
        priority: RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Pantau Hama Pengisap Daun di Balik Tajuk',
        action:
            'Periksa bagian bawah daun muda $cropName dari potensi thrips, kutu daun, atau tungau serta gejala daun menggulung.',
        reason:
            'Suhu hangat–tinggi (${weather.temperatureC.toStringAsFixed(1)}°C) dan udara kering cenderung mempercepat siklus reproduksi hama pengisap.',
        suggestedTiming: 'Setiap 2 hari sekali pada pagi atau sore hari.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.pemantauanHamaPenyakit,
      priority: RecommendationPriority.rendah,
      dataBasis: WeatherDataBasis.aktual,
      title: 'Lakukan Pengamatan Rutin Kesehatan Tajuk',
      action:
          'Periksa pucuk, bagian bawah daun, dan kebersihan gulma di sekitar $cropName secara berkala.',
      reason:
          'Kondisi suhu ${weather.temperatureC.toStringAsFixed(1)}°C dan kelembapan ${weather.humidityPercent}% masih relatif seimbang.',
      suggestedTiming: 'Setiap 2–3 hari sekali saat kontrol kebun pagi.',
    );
  }

  SmartFarmingRecommendation _protectionRecommendation({
    required WeatherData weather,
    required SpaceCropId cropId,
    required bool hasRainNow,
    required bool hasUpcomingHeavyRain,
    required bool isHot,
    required bool isWindy,
    required bool hasHighRisk,
  }) {
    final cropName = cropId.displayName;
    if (hasRainNow || hasUpcomingHeavyRain) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.perlindunganCuaca,
        priority: hasHighRisk
            ? RecommendationPriority.tinggi
            : RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Siapkan Drainase & Pelindung Percikan Tanah',
        action:
            'Bersihkan saluran parit, pastikan lubang pembuangan pot/polibag $cropName lancar, dan pertahankan mulsa agar percikan tanah hujan berkurang.',
        reason:
            'Peluang hujan ${weather.precipitationProbabilityPercent}% (${weather.conditionLabel}) dan potensi curah hujan harian memerlukan aliran pembuangan air yang lancar.',
        suggestedTiming: 'Segera hari ini sebelum intensitas hujan meningkat.',
      );
    }

    if (isHot || cropId == SpaceCropId.paprika || cropId == SpaceCropId.kentangKonsumsi) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.perlindunganCuaca,
        priority: isHot ? RecommendationPriority.tinggi : RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Gunakan Mulsa atau Naungan Sementara Terhadap Terik',
        action:
            'Pastikan permukaan media $cropName tertutup mulsa organik/plastik dan pertimbangkan paranet sementara bila radiasi siang terik.',
        reason:
            'Suhu aktual ${weather.temperatureC.toStringAsFixed(1)}°C untuk $cropName perlu dijaga agar zona akar tetap sejuk dan buah tidak terbakar matahari.',
        suggestedTiming: 'Pemasangan dilakukan pada pagi atau sore hari.',
      );
    }

    if (isWindy) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.perlindunganCuaca,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktualDanPrakiraan,
        title: 'Perkuat Ajir & Penahan Angin Tajuk',
        action:
            'Tambah ikatan batang utama $cropName ke ajir secara longgar berbentuk angka 8 dan lindungi pot ringan dari terpaan langsung.',
        reason:
            'Kecepatan angin mencapai ${weather.windSpeedKmh.toStringAsFixed(1)} km/j yang dapat mengoyak cabang berbuah.',
        suggestedTiming: 'Segera sebelum periode angin kencang berlanjut.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.perlindunganCuaca,
      priority: RecommendationPriority.rendah,
      dataBasis: WeatherDataBasis.aktual,
      title: 'Pertahankan Mulsa & Stabilitas Media Tanam',
      action:
          'Jaga ketebalan mulsa dan kebersihan saluran pembuangan air pada lahan/pot $cropName.',
      reason:
          'Belum terdeteksi hujan lebat, panas ekstrem, maupun angin kencang pada data cuaca terkini.',
      suggestedTiming: 'Saat inspeksi rutin mingguan.',
    );
  }

  SmartFarmingRecommendation _maintenanceRecommendation({
    required WeatherData weather,
    required SpaceCropId cropId,
    required bool isHumid,
    required bool isWindy,
  }) {
    final cropName = cropId.displayName;
    if (cropId == SpaceCropId.tomatIndeterminate ||
        cropId == SpaceCropId.cabaiMerahBesar ||
        cropId == SpaceCropId.paprika) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemeliharaan,
        priority: isWindy || isHumid
            ? RecommendationPriority.tinggi
            : RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Cek Ajir & Atur Sirkulasi Tajuk',
        action:
            'Periksa kekokohan ajir/tali rambat serta lakukan perempelan daun tua bagian bawah atau tunas air bila cuaca kering agar udara mengalir lancar.',
        reason:
            'Kelembapan ${weather.humidityPercent}% dan angin ${weather.windSpeedKmh.toStringAsFixed(1)} km/j menuntut tajuk $cropName tertopang kuat dan tidak terlalu rimbun.',
        suggestedTiming: 'Pagi cerah setelah embun kering (hindari memangkas saat hujan).',
      );
    }

    if (cropId == SpaceCropId.kentangKonsumsi) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.pemeliharaan,
        priority: RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Periksa Pembumbunan Guludan & Penutupan Umbi',
        action:
            'Pastikan pangkal batang dan stolon Kentang tertutup tanah gembur agar umbi tidak tersingkap hujan maupun terkena sinar matahari langsung.',
        reason:
            'Suhu ${weather.temperatureC.toStringAsFixed(1)}°C dan kelembapan ${weather.humidityPercent}% memerlukan struktur guludan yang gembur dan tidak tererosi.',
        suggestedTiming: 'Saat kondisi tanah lembap-remah, bukan saat becek hujan.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.pemeliharaan,
      priority: RecommendationPriority.sedang,
      dataBasis: WeatherDataBasis.aktual,
      title: 'Penyiangan Gulma & Sanitasi Area Tanam',
      action:
          'Bersihkan gulma pesaing nutrisi dan daun kering/rontok di sekitar pangkal $cropName.',
      reason:
          'Dengan suhu ${weather.temperatureC.toStringAsFixed(1)}°C dan kelembapan ${weather.humidityPercent}%, kebersihan gulma menjaga aliran udara tetap baik.',
      suggestedTiming: 'Pagi hari pukul 07.00–10.00 WIB.',
    );
  }

  SmartFarmingRecommendation _postponeRecommendation({
    required WeatherData weather,
    required String cropName,
    required bool hasRainNow,
    required bool hasUpcomingHeavyRain,
    required bool isWindy,
    required bool isHot,
  }) {
    if (hasRainNow || isWindy) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.aktivitasDitunda,
        priority: RecommendationPriority.tinggi,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Tunda Penyemprotan Daun, Pemangkasan Berat, & Transplanting',
        action:
            'Jangan melakukan penyemprotan pestisida/pupuk foliar, pemangkasan luka terbuka, maupun pindah tanam bibit baru $cropName saat ini.',
        reason:
            'Hujan (${weather.conditionLabel}, peluang ${weather.precipitationProbabilityPercent}%) dan/atau angin ${weather.windSpeedKmh.toStringAsFixed(1)} km/j membilas semprotan serta meningkatkan risiko infeksi luka pangkas.',
        suggestedTiming: 'Tunda hingga cuaca cerah/berawan tenang minimal 3–4 jam ke depan.',
      );
    }

    if (isHot) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.aktivitasDitunda,
        priority: RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.aktual,
        title: 'Tunda Pindah Tanam & Penyemprotan pada Siang Terik',
        action:
            'Hindari memindahkan bibit $cropName, mengolah akar, atau menyemprot larutan pekat saat matahari terik.',
        reason:
            'Suhu aktual ${weather.temperatureC.toStringAsFixed(1)}°C meningkatkan risiko tanaman cepat layu dan fitotoksisitas daun.',
        suggestedTiming: 'Alihkan pelaksanaan ke sore hari (setelah pukul 16.00 WIB).',
      );
    }

    if (hasUpcomingHeavyRain) {
      return SmartFarmingRecommendation(
        category: RecommendationCategory.aktivitasDitunda,
        priority: RecommendationPriority.sedang,
        dataBasis: WeatherDataBasis.prakiraan,
        title: 'Tunda Pengolahan Tanah Dalam Sebelum Hujan',
        action:
            'Hindari pembongkaran bedengan baru $cropName menjelang hari berpeluang hujan tinggi agar struktur tanah tidak tererosi.',
        reason:
            'Prakiraan 1–3 hari menunjukkan peluang hujan tinggi sehingga bedengan baru rentan rusak dan memadat.',
        suggestedTiming: 'Jadwalkan ulang setelah puncak hujan mereda.',
      );
    }

    return SmartFarmingRecommendation(
      category: RecommendationCategory.aktivitasDitunda,
      priority: RecommendationPriority.rendah,
      dataBasis: WeatherDataBasis.aktual,
      title: 'Hindari Aktivitas Penyemprotan di Tengah Hari',
      action:
          'Walaupun cuaca $cropName tergolong stabil, tetap hindari penyemprotan larutan ke daun antara pukul 11.00–14.30 WIB.',
      reason:
          'Suhu aktual ${weather.temperatureC.toStringAsFixed(1)}°C pada jam terik dapat mempercepat penguapan butiran semprot sebelum terserap daun.',
      suggestedTiming: 'Gunakan jendela waktu pagi atau sore hari.',
    );
  }
}
