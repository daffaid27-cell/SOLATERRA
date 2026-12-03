import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solaly/models/solaly_context.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';
import 'package:solaterra/features/solaly/services/solaly_topic_guard.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Mesin respons lokal deterministik untuk SOLALY saat offline atau layanan AI gagal.
///
/// Seluruh jawaban berfokus pada ekosistem SOLATERRA dan budidaya pertanian,
/// menolak secara sopan pertanyaan di luar cakupan, membaca data aktual pada
/// [SolalyContext] secara jujur tanpa mengarang angka, serta tidak pernah
/// mengklaim diagnosis hama/penyakit/tanah sebagai kepastian.
class SolalyLocalResponder {
  const SolalyLocalResponder();

  String respond(
    String question,
    SolalyContext context, {
    List<SolalyMessage> recentHistory = const [],
  }) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      return 'Silakan tuliskan pertanyaan seputar budidaya tanaman Solanaceae atau catatan kebun Anda di SOLATERRA.';
    }

    if (!SolalyTopicGuard.isInScope(trimmed, recentHistory: recentHistory)) {
      return SolalyTopicGuard.outOfScopeRefusal;
    }

    final q = trimmed.toLowerCase();

    // 0. SOLA FARM (pertanian virtual & edukasi).
    if (_containsAny(q, ['solafarm', 'sola farm', 'kuis', 'water point', 'misi harian'])) {
      return 'Di **SOLA FARM**, Anda dapat belajar budidaya melalui simulasi lahan virtual, membaca materi edukasi (status otomatis tercatat sebagai Sudah Dibaca setelah selesai dibaca), mengerjakan kuis yang dapat diulang, dan mengumpulkan XP, Water Points, serta SOLA Coins.';
    }

    // 1. SOLASEED (evaluasi visual benih & bibit).
    if (_containsAny(q, ['solaseed', 'bibit', 'benih', 'kecambah'])) {
      return _respondSeed(context);
    }

    // 2. SOLASOIL (analisis kesesuaian tanah).
    if (_containsAny(q, ['solasoil', 'tanah', 'ph', 'tekstur'])) {
      return _respondSoil(context);
    }

    // 3. SOLACARE (pemeriksaan kesehatan tanaman).
    if (_containsAny(q, [
      'solacare',
      'penyakit',
      'hama',
      'layu',
      'bercak',
      'keriting',
      'jamur',
      'daun',
    ])) {
      return _respondCare(context, q);
    }

    // 4. SOLACLIMATE (cuaca aktual).
    if (_containsAny(q, [
      'solaclimate',
      'cuaca',
      'iklim',
      'suhu',
      'hujan',
      'kelembapan',
      'angin',
    ])) {
      return _respondClimate(context);
    }

    // 5. SOLASPACE (Manual & AI Garden).
    if (_containsAny(q, [
      'solaspace',
      'smart space',
      'ai garden',
      'kebun',
      'lahan',
      'kapasitas',
      'tata letak',
      'bedengan',
      'polybag',
    ])) {
      return _respondSpace(context);
    }

    // 6. SOLAGROW, SOLAHARVEST, & SOLAINSIGHT.
    if (_containsAny(q, [
      'solagrow',
      'solaharvest',
      'solainsight',
      'panen',
      'pertumbuhan',
      'tinggi',
      'tanaman saya',
      'laporan',
      'ringkasan',
      'data saya',
    ])) {
      return _respondGrowAndHarvest(context);
    }

    // 7. Pertanyaan spesifik 7 komoditas Solanaceae.
    final matchedCrop = _matchCommodity(q);
    if (matchedCrop != null) {
      return _respondCommodity(matchedCrop, context);
    }

    // 8. Panduan umum SOLALY.
    return _respondGeneral(context);
  }

  String _respondSeed(SolalyContext context) {
    final seed = context.solaseed;
    if (!seed.hasData) {
      return 'Belum ada riwayat analisis **SOLASEED** yang tersimpan. Anda dapat membuka menu **Budidaya → SOLASEED**, memilih tipe sampel (Benih Kering atau Bibit Semai) dan komoditas, lalu mengambil foto untuk evaluasi visual awal.\n\nCatatan: Analisis foto tidak dapat memastikan daya kecambah atau viabilitas benih secara pasti.';
    }

    final lines = <String>[
      'Ringkasan evaluasi **SOLASEED** terbaru (${seed.recordCount} riwayat) untuk **${seed.latestPlantType ?? '-'}** (${seed.latestSampleTypeLabel ?? '-'}):',
      '• Status: **${seed.latestStatus ?? '-'}**',
      if (seed.latestVisualGrade != null)
        '• Mutu visual: **${seed.latestVisualGrade}**',
    ];
    if (seed.latestObservations.isNotEmpty) {
      lines.add('• Pengamatan visual: ${seed.latestObservations.join('; ')}');
    }
    if (seed.latestRecommendations.isNotEmpty) {
      lines.add('• Saran: ${seed.latestRecommendations.first}');
    }
    lines.add(
      '\nCatatan: Evaluasi SOLASEED bersifat visual awal dan tidak memastikan daya kecambah maupun viabilitas benih secara laboratoris.',
    );
    return lines.join('\n');
  }

  String _respondSoil(SolalyContext context) {
    final soil = context.solasoil;
    if (!soil.hasData) {
      return 'Belum ada catatan analisis **SOLASOIL** yang tersimpan. Silakan buka menu **Budidaya → SOLASOIL**, pilih komoditas Solanaceae, lalu masukkan hasil pengukuran pH, kelembapan, atau tekstur tanah Anda.';
    }

    final parts = <String>[
      'Catatan **SOLASOIL** terbaru (${soil.recordCount} pemeriksaan tersimpan) untuk **${soil.latestCropName ?? '-'}**:',
      '• Status kesesuaian: **${soil.latestSuitabilityLabel ?? 'Belum Dapat Dinilai'}**',
      if (soil.latestPh != null) '• pH tercatat: ${soil.latestPh!.toStringAsFixed(1)}',
      if (soil.latestMoisturePercent != null)
        '• Kelembapan tanah: ${soil.latestMoisturePercent!.toStringAsFixed(0)}%',
      if (soil.latestTextureLabel != null)
        '• Tekstur: ${soil.latestTextureLabel}',
    ];

    if (soil.latestLimitingFactors.isNotEmpty) {
      parts.add('• Faktor pembatas: ${soil.latestLimitingFactors.join('; ')}');
    }
    if (soil.latestRecommendations.isNotEmpty) {
      parts.add('• Saran perbaikan: ${soil.latestRecommendations.first}');
    }
    parts.add(
      '\nCatatan: Evaluasi SOLASOIL berasal dari data input manual Anda (bukan sensor tanah otomatis) dan bersifat acuan awal sebelum uji laboratorium.',
    );
    return parts.join('\n');
  }

  String _respondCare(SolalyContext context, String query) {
    final care = context.solacare;
    if (care.hasData &&
        _containsAny(query, ['solacare', 'hasil', 'saya', 'terbaru', 'cek'])) {
      final parts = <String>[
        'Catatan **SOLACARE** terbaru (${care.recordCount} pemeriksaan) untuk **${care.latestPlantType ?? '-'}**:',
        '• Status: **${care.latestStatus ?? '-'}**',
        if (care.latestConditionName != null)
          '• Dugaan kondisi: **${care.latestConditionName}** (${care.latestConfidenceLabel ?? ''})',
      ];
      if (care.latestTreatments.isNotEmpty) {
        parts.add(
          '• Penanganan awal:\n${care.latestTreatments.map((t) => '  - $t').join('\n')}',
        );
      }
      parts.add(
        '\nCatatan: Hasil SOLACARE merupakan indikasi awal berdasarkan foto, bukan diagnosis pasti. Periksa langsung kondisi daun, batang, dan akar di lapangan.',
      );
      return parts.join('\n');
    }

    return 'Untuk menjaga kesehatan tanaman Solanaceae, periksa bagian bawah daun secara rutin, jaga drainase media agar tidak menggenang, dan pangkas daun bergejala berat.\n\nAnda dapat mengunggah foto tanaman melalui **Budidaya → SOLACARE** untuk mendapatkan identifikasi indikatif awal (bukan diagnosis pasti).';
  }

  String _respondClimate(SolalyContext context) {
    final climate = context.solaclimate;
    if (!climate.hasData) {
      return 'Belum ada observasi cuaca aktual yang tersimpan dari **SOLACLIMATE**. Buka menu **Budidaya → SOLACLIMATE** untuk memuat data cuaca lokasi Anda beserta rekomendasi budidayanya.';
    }

    final parts = <String>[
      'Observasi cuaca terakhir **SOLACLIMATE** di **${climate.latestLocationLabel ?? 'lokasi tersimpan'}** (${climate.latestDateKey ?? '-'}):',
      if (climate.latestTemperatureC != null)
        '• Suhu: **${climate.latestTemperatureC!.toStringAsFixed(1)}°C**',
      if (climate.latestHumidityPercent != null)
        '• Kelembapan udara: **${climate.latestHumidityPercent}%**',
      if (climate.latestConditionLabel != null)
        '• Kondisi: **${climate.latestConditionLabel}**',
      if (climate.latestWindSpeedKmh != null)
        '• Kecepatan angin: ${climate.latestWindSpeedKmh!.toStringAsFixed(1)} km/j',
      if (climate.latestPrecipitationMm != null)
        '• Curah hujan: ${climate.latestPrecipitationMm!.toStringAsFixed(1)} mm/jam',
      '\nBuka **SOLACLIMATE → Analisis & Saran** untuk melihat dampak cuaca spesifik per komoditas.',
    ];
    return parts.join('\n');
  }

  String _respondSpace(SolalyContext context) {
    final focused = context.focusedSpacePlan;
    if (focused != null && focused.isNotEmpty) {
      return _respondFocusedSpacePlan(focused);
    }

    final manual = context.solaspaceManual;
    final aiGarden = context.solaspaceAiGarden;

    if (!manual.hasData && !aiGarden.hasData) {
      return 'Belum ada rencana kebun yang tersimpan di **SOLASPACE**. Anda bisa menyusun rencana kapasitas & ekonomi di **SOLASPACE Manual** atau menganalisis foto lokasi melalui **SOLASPACE AI Garden**.';
    }

    final parts = <String>['Ringkasan **SOLASPACE** Anda saat ini:'];
    parts.add(
      '• Perencanaan Manual: **${manual.activeCount}** rencana aktif (${manual.archivedCount} selesai/arsip).',
    );
    if (manual.recentActivePlans.isNotEmpty) {
      final first = manual.recentActivePlans.first;
      final cap = first.estimatedCapacity != null
          ? ', estimasi ${first.estimatedCapacity} tanaman'
          : '';
      parts.add(
        '  Terbaru: **${first.title}** (${first.cropName} • ${first.methodName}$cap).',
      );
    }

    final failSuffix = aiGarden.failedCount > 0
        ? ' (${aiGarden.failedCount} gagal analisis)'
        : '';
    parts.add(
      '• AI Garden: **${aiGarden.successfulCount}** rencana berhasil$failSuffix dari ${aiGarden.totalRecordCount} proses.',
    );
    if (aiGarden.recentSuccessfulPlans.isNotEmpty) {
      final firstAi = aiGarden.recentSuccessfulPlans.first;
      parts.add(
        '  Terbaru: **${firstAi.title}** (${firstAi.locationDisplay}${firstAi.recommendedSystemName != null ? ' • ${firstAi.recommendedSystemName}' : ''}).',
      );
    }
    return parts.join('\n');
  }

  String _respondFocusedSpacePlan(Map<String, dynamic> plan) {
    final source = plan['source']?.toString() ?? 'SOLASPACE';
    final title = plan['title']?.toString() ?? 'Rencana Kebun';
    final lines = <String>['Evaluasi ringkas **$source — $title**:'];

    if (plan['cropName'] != null) {
      lines.add(
        '• Komoditas: **${plan['cropName']}**${plan['method'] != null ? ' (${plan['method']})' : ''}',
      );
    }
    if (plan['effectiveAreaSqm'] != null &&
        plan['estimatedPlantCapacity'] != null) {
      lines.add(
        '• Luas efektif: **${plan['effectiveAreaSqm']} m²** • Kapasitas estimasi: **${plan['estimatedPlantCapacity']} tanaman**',
      );
    }
    if (plan['estimatedYieldGramRange'] != null) {
      lines.add('• Estimasi panen: ${plan['estimatedYieldGramRange']} gram');
    }
    if (plan['economics'] is Map) {
      final econ = plan['economics'] as Map;
      lines.add(
        '• Status ekonomi: ${econ['reliability']} (biaya operasional dasar Rp ${(econ['baseOperationalCostPerCycleIdr'] as num?)?.toStringAsFixed(0) ?? '-'})',
      );
    }
    if (plan['recommendedSystem'] != null) {
      lines.add(
        '• Sistem rekomendasi: **${plan['recommendedSystem']}** (${plan['locationType'] ?? '-'})',
      );
    }
    if (plan['suitablePlants'] is List &&
        (plan['suitablePlants'] as List).isNotEmpty) {
      lines.add(
        '• Tanaman yang disarankan: ${(plan['suitablePlants'] as List).join(', ')}',
      );
    }
    if (plan['rackAndContainerSummary'] != null) {
      lines.add('• Kebutuhan wadah/rak: ${plan['rackAndContainerSummary']}');
    }
    lines.add(
      '\nCatatan: Ringkasan di atas disusun oleh Asisten Lokal hanya dari data rencana yang tersedia pada perangkat.',
    );
    return lines.join('\n');
  }

  String _respondGrowAndHarvest(SolalyContext context) {
    final grow = context.solagrow;
    final harvest = context.solaharvest;

    if (!grow.hasData && !harvest.hasData) {
      return 'Belum ada catatan tanaman di **SOLAGROW** maupun hasil panen di **SOLAHARVEST**. Mulai catat tanaman dan panen melalui menu **Budidaya** agar SOLALY dan **SOLAINSIGHT** dapat merangkum perkembangan kebun Anda.';
    }

    final parts = <String>['Ringkasan budidaya & panen yang tercatat:'];
    parts.add(
      '• **SOLAGROW**: ${grow.monitoredPlantCount} tanaman dipantau (${grow.growthRecordCount} catatan pertumbuhan).',
    );
    if (grow.recentPlants.isNotEmpty) {
      final listText = grow.recentPlants
          .map((p) => '${p.name} (${p.currentHeightCm.toStringAsFixed(1)} cm)')
          .join(', ');
      parts.add('  Terbaru: $listText.');
    }

    parts.add(
      '• **SOLAHARVEST**: total **${harvest.totalHarvestKg.toStringAsFixed(2)} kg** dari ${harvest.recordCount} catatan panen.',
    );
    if (harvest.byPlant.isNotEmpty) {
      final byPlantText = harvest.byPlant
          .map((h) => '${h.plantName} (${h.totalWeightKg.toStringAsFixed(2)} kg)')
          .join(', ');
      parts.add('  Rincian: $byPlantText.');
    }

    return parts.join('\n');
  }

  String _respondCommodity(SpaceCropId crop, SolalyContext context) {
    final rule = ClimateAgronomyRules.ruleFor(crop);
    final parts = <String>[
      '**${crop.displayName}** (*${crop.scientificName}*)',
      '• Suhu optimum budidaya: **${rule.optimalTempMinC.toStringAsFixed(0)}–${rule.optimalTempMaxC.toStringAsFixed(0)}°C**',
      '• Kelembapan udara ideal: **${rule.optimalHumidityMin}–${rule.optimalHumidityMax}%**',
      '• Catatan karakter: ${rule.agronomicProfileNote}',
    ];

    if (context.solasoil.hasData &&
        context.solasoil.latestCropName == crop.displayName) {
      parts.add(
        '• Catatan SOLASOIL Anda untuk komoditas ini: **${context.solasoil.latestSuitabilityLabel}**.',
      );
    }
    parts.add(
      '\nAnda dapat melihat detail jarak tanam di **Katalog Tanaman**, menghitung kapasitas di **SOLASPACE**, atau mengecek kesesuaian lahan di **SOLASOIL**.',
    );
    return parts.join('\n');
  }

  String _respondGeneral(SolalyContext context) {
    if (context.isCompletelyEmpty) {
      return 'Halo! Saya **SOLALY** (mode Asisten Lokal), pendamping budidaya Solanaceae di SOLATERRA.\n\nSaat ini belum ada data catatan yang tersimpan pada akun Anda. Anda dapat mulai dengan:\n• Mengukur kesesuaian tanah di **SOLASOIL**\n• Merencanakan kebun di **SOLASPACE**\n• Memantau tanaman di **SOLAGROW** atau cek cuaca di **SOLACLIMATE**\n\nSilakan tanyakan topik budidaya Cabai, Tomat, Terong, Kentang, atau Paprika!';
    }

    return 'Halo! Saya **SOLALY** (mode Asisten Lokal).\n\nData Anda yang sudah terhubung: ${context.solagrow.monitoredPlantCount} tanaman (SOLAGROW), ${context.solaharvest.recordCount} panen (SOLAHARVEST), ${context.solasoil.recordCount} analisis tanah (SOLASOIL), ${context.solacare.recordCount} pemeriksaan (SOLACARE), ${context.solaspaceManual.activeCount} rencana lahan aktif & ${context.solaspaceAiGarden.successfulCount} AI Garden berhasil (SOLASPACE).\n\nTanyakan detail analisis atau panduan perawatan komoditas Solanaceae yang ingin Anda ketahui.';
  }

  static SpaceCropId? _matchCommodity(String query) {
    if (query.contains('rawit')) return SpaceCropId.cabaiRawit;
    if (query.contains('cabai')) return SpaceCropId.cabaiMerahBesar;
    if (query.contains('indeterminate')) return SpaceCropId.tomatIndeterminate;
    if (query.contains('tomat')) return SpaceCropId.tomatDeterminate;
    if (query.contains('terong')) return SpaceCropId.terongUngu;
    if (query.contains('kentang')) return SpaceCropId.kentangKonsumsi;
    if (query.contains('paprika')) return SpaceCropId.paprika;
    return null;
  }

  static bool _containsAny(String source, List<String> keywords) {
    for (final k in keywords) {
      if (source.contains(k)) return true;
    }
    return false;
  }
}
