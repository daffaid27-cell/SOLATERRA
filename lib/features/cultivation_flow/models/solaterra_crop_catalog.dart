// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/data/climate_agronomy_rules.dart';
import 'package:solaterra/features/solasoil/data/soil_agronomy_rules.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Fase pertumbuhan standar untuk informasi katalog & estimasi fase budidaya.
class CropGrowthPhase {
  final String name;
  final int startDay;
  final int endDay;
  final String focus;

  const CropGrowthPhase({
    required this.name,
    required this.startDay,
    required this.endDay,
    required this.focus,
  });

  String get dayRangeLabel => 'Hari $startDay–$endDay';
}

/// Profil terpadu untuk tepat 7 komoditas standar Solanaceae SOLATERRA.
///
/// Seluruh parameter suhu dan pH tanah merujuk langsung ke [ClimateAgronomyRules]
/// dan [SoilAgronomyRules] yang sudah tervalidasi di aplikasi agar tidak ada
/// angka agronomi fiktif atau duplikasi aturan.
class SolaterraCropProfile {
  final SpaceCropId cropId;
  final String assetPath;
  final Color accentColor;
  final Color tintColor;
  final Color heroColor;
  final IconData icon;
  final String tagline;
  final String description;
  final String growthHabit;
  final int estimatedHarvestMinDays;
  final int estimatedHarvestMaxDays;
  final String harvestNote;
  final List<CropGrowthPhase> phases;
  final List<String> careGuides;
  final List<String> cultivationHighlights;

  const SolaterraCropProfile({
    required this.cropId,
    required this.assetPath,
    required this.accentColor,
    required this.tintColor,
    required this.heroColor,
    required this.icon,
    required this.tagline,
    required this.description,
    required this.growthHabit,
    required this.estimatedHarvestMinDays,
    required this.estimatedHarvestMaxDays,
    required this.harvestNote,
    required this.phases,
    required this.careGuides,
    required this.cultivationHighlights,
  });

  String get id => cropId.name;
  String get displayName => cropId.displayName;
  String get scientificName => cropId.scientificName;
  String get harvestWindowLabel =>
      '± $estimatedHarvestMinDays–$estimatedHarvestMaxDays HST';

  CropClimateRule get climateRule => ClimateAgronomyRules.ruleFor(cropId);
  CropSoilRule get soilRule => SoilAgronomyRules.ruleFor(cropId);

  /// Mengembalikan estimasi fase pertumbuhan berdasarkan umur tanaman (hari).
  CropGrowthPhase phaseForAgeDays(int ageDays) {
    final safeAge = ageDays < 0 ? 0 : ageDays;
    for (final phase in phases) {
      if (safeAge <= phase.endDay) return phase;
    }
    return phases.last;
  }

  /// Estimasi sisa hari menuju awal panen (null jika sudah melewati batas bawah).
  int? estimatedDaysToHarvest(int ageDays) {
    if (ageDays < 0) return estimatedHarvestMinDays;
    final remaining = estimatedHarvestMinDays - ageDays;
    return remaining > 0 ? remaining : 0;
  }
}

/// Sumber kebenaran tunggal untuk 7 komoditas standar SOLATERRA beserta migrasi
/// nama komoditas lama (5 komoditas) agar data pengguna sebelumnya tetap terbaca.
class SolaterraCropCatalog {
  SolaterraCropCatalog._();

  static const List<SpaceCropId> standardCropIds = SpaceCropId.values;

  static const List<SolaterraCropProfile> all = [
    SolaterraCropProfile(
      cropId: SpaceCropId.cabaiMerahBesar,
      assetPath: 'assets/images/crops/cabai_merah_besar.jpg',
      accentColor: Color(0xFFC62828),
      tintColor: Color(0xFFFDECEC),
      heroColor: Color(0xFFEA5A52),
      icon: Icons.local_fire_department_rounded,
      tagline: 'Buah besar memanjang, sensitif genangan & kelembapan tinggi',
      description:
          'Cabai Merah Besar (Capsicum annuum L.) merupakan komoditas Solanaceae bernilai ekonomi tinggi dengan tajuk sedang dan buah berukuran besar. Membutuhkan drainase baik, cahaya penuh, serta pemantauan kelembapan agar bunga tidak mudah rontok.',
      growthHabit: 'Perdu tegak bercabang dikotomis',
      estimatedHarvestMinDays: 75,
      estimatedHarvestMaxDays: 90,
      harvestNote:
          'Estimasi umum sejak pindah tanam (HST); panen bertahap bergantung varietas dan perawatan.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi & Vegetatif Awal',
          startDay: 0,
          endDay: 25,
          focus: 'Penguatan akar, penyiraman stabil, dan penyiangan gulma.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif Aktif & Percabangan',
          startDay: 26,
          endDay: 45,
          focus: 'Pemasangan ajir, pemangkasan tunas air bawah, dan evaluasi tanah.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pembuahan',
          startDay: 46,
          endDay: 74,
          focus: 'Jaga konsistensi air, pantau thrips/antraknosa di SOLACARE.',
        ),
        CropGrowthPhase(
          name: 'Panen Bertahap',
          startDay: 75,
          endDay: 130,
          focus: 'Petik buah matang penuh dan catat bobot panen di SOLAHARVEST.',
        ),
      ],
      careGuides: [
        'Pasang ajir sejak awal fase vegetatif agar batang tidak rebah saat berbuah lebat.',
        'Siram rutin pagi/sore di area perakaran tanpa menggenangi pangkal batang.',
        'Lakukan sanitasi daun bawah untuk menjaga sirkulasi udara dan menekan jamur.',
        'Pantau gejala keriting daun dan bercak buah secara berkala melalui SOLACARE.',
      ],
      cultivationHighlights: [
        'Cocok untuk bedengan mulsa maupun polibag besar berdrainase baik.',
        'Peka terhadap genangan air dan kelembapan udara yang terlalu tinggi.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.cabaiRawit,
      assetPath: 'assets/images/crops/cabai_rawit.jpg',
      accentColor: Color(0xFFD84315),
      tintColor: Color(0xFFFFEFE7),
      heroColor: Color(0xFFF06E43),
      icon: Icons.whatshot_rounded,
      tagline: 'Tahan panen panjang dengan tajuk rimbun & produktif',
      description:
          'Cabai Rawit (Capsicum frutescens L. / C. annuum L.) dikenal adaptif di lahan pekarangan maupun kebun produktif dengan masa panen yang panjang. Tajuknya rimbun sehingga membutuhkan jarak tanam dan sirkulasi udara yang baik.',
      growthHabit: 'Perdu rimbun berumur panen panjang',
      estimatedHarvestMinDays: 80,
      estimatedHarvestMaxDays: 100,
      harvestNote:
          'Estimasi umum sejak pindah tanam (HST); dapat dipetik berulang bila kesehatan tajuk terjaga.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi & Pembentukan Akar',
          startDay: 0,
          endDay: 28,
          focus: 'Jaga kelembapan media awal dan lindungi bibit dari terik ekstrem.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif & Pembentukan Tajuk',
          startDay: 29,
          endDay: 55,
          focus: 'Penguatan cabang utama dan pengecekan pH media di SOLASOIL.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pembentukan Buah',
          startDay: 56,
          endDay: 79,
          focus: 'Stabilkan penyiraman dan waspadai kutu kebul/tungau di SOLACARE.',
        ),
        CropGrowthPhase(
          name: 'Panen Berkelanjutan',
          startDay: 80,
          endDay: 160,
          focus: 'Pemetikan bertahap saat buah mulai memerah/oranye penuh.',
        ),
      ],
      careGuides: [
        'Berikan cahaya matahari penuh agar pembungaan rapat dan tidak etiolasi.',
        'Jaga media tetap gembur dan hindari penyiraman berlebihan saat musim hujan.',
        'Buang daun tua yang menyentuh media tanam untuk mengurangi risiko busuk.',
        'Catat tinggi dan perkembangan tajuk rutin di SOLAGROW.',
      ],
      cultivationHighlights: [
        'Adaptif untuk polibag, bedengan, maupun kebun pekarangan.',
        'Masa panen relatif lebih panjang jika pemeliharaan rutin terjaga.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.tomatDeterminate,
      assetPath: 'assets/images/crops/tomat_determinate.jpg',
      accentColor: Color(0xFFE53935),
      tintColor: Color(0xFFFFEBEE),
      heroColor: Color(0xFFF27067),
      icon: Icons.eco_rounded,
      tagline: 'Tipe semak kompak, pembuahan lebih serempak & hemat ruang',
      description:
          'Tomat Determinate (Solanum lycopersicum L.) memiliki pertumbuhan batang terbatas (tipe semak kompak) sehingga lebih mudah dikelola pada pot, polibag, maupun bedengan dengan waktu panen yang lebih serempak.',
      growthHabit: 'Semak kompak (pertumbuhan terminal berhenti saat berbunga)',
      estimatedHarvestMinDays: 60,
      estimatedHarvestMaxDays: 75,
      harvestNote:
          'Estimasi umum sejak pindah tanam (HST); periode panen lebih terkonsentrasi dibanding indeterminate.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi Bibit',
          startDay: 0,
          endDay: 18,
          focus: 'Penyiraman halus dan penguatan batang muda.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif Kompak',
          startDay: 19,
          endDay: 35,
          focus: 'Pasang penyangga pendek; hindari pemangkasan pucuk utama.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pengisian Buah',
          startDay: 36,
          endDay: 59,
          focus: 'Jaga kestabilan air agar kulit buah tidak mudah pecah.',
        ),
        CropGrowthPhase(
          name: 'Panen Serempak',
          startDay: 60,
          endDay: 90,
          focus: 'Panen saat buah berwarna merah merata dan catat di SOLAHARVEST.',
        ),
      ],
      careGuides: [
        'Hindari pemangkasan tunas secara agresif karena dapat mengurangi jumlah tandan buah.',
        'Gunakan penyangga/ajir sedang agar cabang berbuah tidak menyentuh tanah.',
        'Siram langsung ke media tanam dan hindari membasahi daun di sore/malam hari.',
        'Periksa bercak daun atau busuk ujung buah melalui SOLACARE.',
      ],
      cultivationHighlights: [
        'Ideal untuk ruang terbatas seperti polibag, pot, dan rak kokoh.',
        'Siklus tanam hingga panen relatif lebih cepat.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.tomatIndeterminate,
      assetPath: 'assets/images/crops/tomat_indeterminate.jpg',
      accentColor: Color(0xFFB71C1C),
      tintColor: Color(0xFFFCE4EC),
      heroColor: Color(0xFFD94A56),
      icon: Icons.park_rounded,
      tagline: 'Tipe merambat tinggi dengan panen bertahap berkelanjutan',
      description:
          'Tomat Indeterminate (Solanum lycopersicum L.) terus tumbuh memanjang dan menghasilkan tandan bunga secara bertahap sepanjang musim. Memerlukan ajir tinggi atau tali rambat serta pemangkasan tunas air teratur.',
      growthHabit: 'Merambat/tinggi (pertumbuhan vegetatif dan generatif berkelanjutan)',
      estimatedHarvestMinDays: 70,
      estimatedHarvestMaxDays: 85,
      harvestNote:
          'Estimasi umum panen pertama (HST); tandan berikutnya dapat dipanen berkala.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi & Penegakan Batang',
          startDay: 0,
          endDay: 20,
          focus: 'Siapkan ajir tinggi/tali rambat dan ikat batang secara longgar.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif & Pemangkasan Tunas Air',
          startDay: 21,
          endDay: 42,
          focus: 'Pangkas tunas ketiak berlebih untuk menjaga aliran udara dan fokus batang utama.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pembesaran Tandan',
          startDay: 43,
          endDay: 69,
          focus: 'Pantau kelembapan di SOLACLIMATE dan kebutuhan media di SOLASOIL.',
        ),
        CropGrowthPhase(
          name: 'Panen Bertahap',
          startDay: 70,
          endDay: 130,
          focus: 'Panen tandan matang dari bawah ke atas dan catat di SOLAHARVEST.',
        ),
      ],
      careGuides: [
        'Sediakan ajir kokoh atau sistem tali rambat sejak awal karena batang terus meninggi.',
        'Lakukan pemangkasan tunas air (sucker) secara teratur agar energi terfokus pada buah.',
        'Pangkas daun bawah yang sudah tua setelah tandan terbawah mulai matang.',
        'Pantau gejala hawar daun terutama saat kelembapan udara tinggi.',
      ],
      cultivationHighlights: [
        'Sangat baik untuk bedengan berajir tinggi dan greenhouse/naungan.',
        'Menghasilkan panen berkelanjutan dalam periode lebih panjang.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.terongUngu,
      assetPath: 'assets/images/crops/terong_ungu.jpg',
      accentColor: Color(0xFF6A1B9A),
      tintColor: Color(0xFFF3E5F5),
      heroColor: Color(0xFF8364B3),
      icon: Icons.spa_rounded,
      tagline: 'Daun lebar adaptif suhu hangat dengan buah ungu mengilap',
      description:
          'Terong Ungu (Solanum melongena L.) menyukai kondisi hangat dan sinar matahari penuh. Memiliki daun lebar serta perakaran cukup dalam sehingga membutuhkan wadah/bedengan yang lapang dan pasokan air stabil.',
      growthHabit: 'Perdu berbatang kokoh dengan daun lebar',
      estimatedHarvestMinDays: 65,
      estimatedHarvestMaxDays: 80,
      harvestNote:
          'Estimasi umum panen pertama (HST); panen saat kulit buah masih mengilap dan belum terlalu tua.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi & Penguatan Akar',
          startDay: 0,
          endDay: 22,
          focus: 'Pastikan penyiraman cukup agar daun lebar tidak layu.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif & Percabangan',
          startDay: 23,
          endDay: 45,
          focus: 'Pasang ajir penguat batang dan jaga kebersihan gulma.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pembesaran Buah',
          startDay: 46,
          endDay: 64,
          focus: 'Pantau penggerek buah/daun dan kumbang pemakan daun di SOLACARE.',
        ),
        CropGrowthPhase(
          name: 'Panen Berkala',
          startDay: 65,
          endDay: 120,
          focus: 'Petik buah saat masih segar mengilap dengan gunting pangkas.',
        ),
      ],
      careGuides: [
        'Gunakan polibag besar atau bedengan dengan jarak tanam lapang untuk daun lebar.',
        'Siram teratur terutama pada siang terik agar bunga tidak gugur.',
        'Gunakan gunting atau pisau bersih saat panen agar tangkai tidak merusak cabang.',
        'Periksa bagian bawah daun secara rutin terhadap kutu dan ulat.',
      ],
      cultivationHighlights: [
        'Tumbuh optimal pada suhu hangat dengan paparan cahaya penuh.',
        'Membutuhkan ruang perakaran yang cukup dalam dan gembur.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.kentangKonsumsi,
      assetPath: 'assets/images/crops/kentang_konsumsi.jpg',
      accentColor: Color(0xFF8D6E63),
      tintColor: Color(0xFFEFEBE9),
      heroColor: Color(0xFFD69A52),
      icon: Icons.landscape_rounded,
      tagline: 'Komoditas umbi dataran sejuk yang butuh media gembur & pembumbunan',
      description:
          'Kentang Konsumsi (Solanum tuberosum L.) menghasilkan umbi di dalam tanah sehingga sangat mengutamakan tanah yang gembur, drainase sangat baik, suhu relatif sejuk, serta pembumbunan rutin agar umbi tidak menghijau.',
      growthHabit: 'Herba pembentuk umbi bawah tanah',
      estimatedHarvestMinDays: 90,
      estimatedHarvestMaxDays: 110,
      harvestNote:
          'Estimasi umum sejak tanam umbi bibit; panen saat daun menguning alami dan kulit umbi tidak mudah terkelupas.',
      phases: [
        CropGrowthPhase(
          name: 'Pertunasan & Muncul Tajuk',
          startDay: 0,
          endDay: 25,
          focus: 'Jaga media gembur, lembap sedang, dan tidak tergenang.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif & Pembumbunan',
          startDay: 26,
          endDay: 50,
          focus: 'Lakukan pembumbunan tanah di pangkal batang untuk melindungi calon umbi.',
        ),
        CropGrowthPhase(
          name: 'Inisiasi & Pembesaran Umbi',
          startDay: 51,
          endDay: 89,
          focus: 'Jaga kelembapan stabil dan pantau busuk daun (Phytophthora) di SOLACARE.',
        ),
        CropGrowthPhase(
          name: 'Pematangan & Panen Umbi',
          startDay: 90,
          endDay: 115,
          focus: 'Kurangi siraman menjelang panen agar kulit umbi kokoh.',
        ),
      ],
      careGuides: [
        'Lakukan pembumbunan berkala agar umbi selalu tertutup media dan tidak menghijau.',
        'Prioritaskan media gembur berdrainase cepat; hindari tanah padat atau becek.',
        'Perhatikan suhu lingkungan di SOLACLIMATE karena suhu panas menekan pembentukan umbi.',
        'Pantau gejala hawar daun secara intensif terutama saat cuaca lembap/berkabut.',
      ],
      cultivationHighlights: [
        'Sangat sensitif terhadap suhu tinggi dan genangan air.',
        'Bedengan gembur merupakan metode budidaya yang paling direkomendasikan.',
      ],
    ),
    SolaterraCropProfile(
      cropId: SpaceCropId.paprika,
      assetPath: 'assets/images/crops/paprika.jpg',
      accentColor: Color(0xFF2E7D32),
      tintColor: Color(0xFFE8F5E9),
      heroColor: Color(0xFF69AE6D),
      icon: Icons.local_florist_rounded,
      tagline: 'Buah berdinding tebal, optimal di naungan/greenhouse terkendali',
      description:
          'Paprika (Capsicum annuum var. grossum) menghasilkan buah besar berdinding tebal dengan kebutuhan iklim mikro yang lebih stabil. Umumnya berkinerja terbaik pada budidaya naungan atau greenhouse dengan kontrol air terukur.',
      growthHabit: 'Perdu tegak berbuah besar (memerlukan penopang cabang)',
      estimatedHarvestMinDays: 75,
      estimatedHarvestMaxDays: 95,
      harvestNote:
          'Estimasi umum sejak pindah tanam (HST); panen hijau lebih awal dibanding panen merah/kuning penuh.',
      phases: [
        CropGrowthPhase(
          name: 'Adaptasi & Penguatan Batang',
          startDay: 0,
          endDay: 24,
          focus: 'Stabilkan penyiraman media substrat dan lindungi dari hujan langsung.',
        ),
        CropGrowthPhase(
          name: 'Vegetatif & Pengaturan Cabang',
          startDay: 25,
          endDay: 48,
          focus: 'Pasang tali/ajir penopang cabang dan cek pH media di SOLASOIL.',
        ),
        CropGrowthPhase(
          name: 'Pembungaan & Pengisian Buah',
          startDay: 49,
          endDay: 74,
          focus: 'Jaga suhu dan kelembapan stabil agar buah tidak mengalami sunscald/busuk ujung.',
        ),
        CropGrowthPhase(
          name: 'Panen Terpilih',
          startDay: 75,
          endDay: 130,
          focus: 'Panen dengan gunting bersih sesuai target warna (hijau/merah).',
        ),
      ],
      careGuides: [
        'Lindungi tanaman dari hujan deras dan terik ekstrem dengan naungan/greenhouse bila memungkinkan.',
        'Topang cabang yang mulai berbuah karena bobot buah paprika relatif berat.',
        'Jaga penyiraman konsisten untuk membantu mencegah retak buah atau busuk ujung buah.',
        'Pantau suhu harian di SOLACLIMATE dan gejala bercak di SOLACARE.',
      ],
      cultivationHighlights: [
        'Optimal pada greenhouse/naungan dengan media substrat berdrainase baik.',
        'Membutuhkan penopang cabang karena ukuran buah yang besar.',
      ],
    ),
  ];

  static SolaterraCropProfile byId(SpaceCropId id) {
    for (final profile in all) {
      if (profile.cropId == id) return profile;
    }
    return all.first;
  }

  /// Memetakan string komoditas apa pun (enum `name`, `displayName` 7 standar,
  /// maupun nama lama 5 komoditas seperti `'Cabai'`, `'Tomat'`, `'Terong'`,
  /// `'Kentang'`) menjadi [SpaceCropId] yang konsisten.
  static SpaceCropId? tryResolveCropId(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    for (final crop in SpaceCropId.values) {
      if (crop.name.toLowerCase() == normalized ||
          crop.displayName.toLowerCase() == normalized) {
        return crop;
      }
    }

    if (normalized.contains('rawit')) return SpaceCropId.cabaiRawit;
    if (normalized.contains('paprika')) return SpaceCropId.paprika;
    if (normalized.contains('cabai')) return SpaceCropId.cabaiMerahBesar;
    if (normalized.contains('indeterminate')) {
      return SpaceCropId.tomatIndeterminate;
    }
    if (normalized.contains('tomat')) return SpaceCropId.tomatDeterminate;
    if (normalized.contains('terong')) return SpaceCropId.terongUngu;
    if (normalized.contains('kentang')) return SpaceCropId.kentangKonsumsi;

    return null;
  }

  static SpaceCropId resolveCropId(
    String? raw, {
    SpaceCropId fallback = SpaceCropId.cabaiMerahBesar,
  }) {
    return tryResolveCropId(raw) ?? fallback;
  }

  static SolaterraCropProfile resolveProfile(
    String? raw, {
    SpaceCropId fallback = SpaceCropId.cabaiMerahBesar,
  }) {
    return byId(resolveCropId(raw, fallback: fallback));
  }

  /// Mengembalikan nama standar 7 komoditas (tetap mempertahankan label asli
  /// bila tidak termasuk 7 komoditas, mis. 'Deteksi Otomatis').
  static String normalizeDisplayName(String raw) {
    final resolved = tryResolveCropId(raw);
    return resolved?.displayName ?? raw.trim();
  }
}
